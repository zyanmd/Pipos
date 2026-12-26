import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher, PointerDeviceKind;
import 'package:flutter/cupertino.dart';
import 'core/constants/app_colors.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/player/moko_player_backend.dart';
import 'core/network/api_client.dart';
import 'core/services/app_security_shield.dart';
import 'core/services/admob_service.dart';
import 'core/services/app_bootstrap.dart';
import 'core/services/adult_content_service.dart';
import 'core/services/anime_watch_progress_service.dart';
import 'core/services/deep_link_service.dart';
import 'core/services/display_mode_service.dart';
import 'core/services/auto_rotate_service.dart';
import 'core/services/home_widget_service.dart';
import 'core/services/mal_service.dart';
import 'core/services/onesignal_service.dart';
import 'core/services/pip_service.dart';
import 'core/theme/app_theme.dart';
import 'features/anime/data/anime_repository.dart';
import 'features/notifications/services/universal_notification_service.dart';
import 'features/splash/presentation/splash_screen.dart';
import 'shared/providers/auth_provider.dart';
import 'shared/providers/theme_provider.dart';
import 'shared/widgets/app_404_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppSecurityShield.verify();

 // Tangkap error tak terduga secara global agar tidak pernah memicu Force Close di Windows/Android
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('[Moko] Unhandled error captured (preventing crash): $error');
    return true; // Menandakan error telah ditangani dan mencegah app crash
  };

  if (!kIsWeb) {
  // 10138: ExoPlayer hardware utama di Android. fvp/mdk TIDAK
  // didaftarkan di startup — library native mpv baru dimuat lazy
  // oleh moko_player_backend saat ExoPlayer gagal memutar stream.
  // Load mpv sebelum frame pertama ikut menyebabkan blank +
  // "Moko not responding" pada buka pertama sesudah update.
    mokoCaptureOfficialPlayer();
  }

 // Cache gambar di disk TIDAK dikosongkan tiap startup: emptyCache()
 // membuang seluruh poster tiap aplikasi dibuka (IO berat + unduh ulang
 // semua poster = terasa berat). flutter_cache_manager sudah membatasi
 // jumlah objek cache secara bawaan, jadi penyimpanan tetap terkendali.

 // Optimasi ImageCache Flutter untuk scrolling komik dan anime mulus tanpa evicted / reload
  final isWindowsDesktop = !kIsWeb && Platform.isWindows;
  PaintingBinding.instance.imageCache.maximumSize = isWindowsDesktop ? 1000 : 300;
 // Ringan: cache gambar 350MB di HP bikin tekanan memori/GC;
 // 150MB cukup untuk poster (disk cache tetap menyimpan sisanya).
  PaintingBinding.instance.imageCache.maximumSizeBytes = isWindowsDesktop ? (500 << 20) : (150 << 20);

 // Paksa display mode ke refresh rate tertinggi tanpa memblokir thread awal
  DisplayModeService.instance.forceHighRefreshRate().ignore();

 // Shield users from raw red screen errors in Flutter runtime
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return const Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: Center(
        child: AppNotFoundWidget(
          title: 'Terjadi Kendala Tampilan',
          subtitle: 'Komponen layar ini mengalami kendala sementara.',
        ),
      ),
    );
  };

 // Edge-to-edge display with transparent navigation bar (iOS style)
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]).ignore();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

 // Inisialisasi berjalan paralel dengan splash, TIDAK menahan frame
 // pertama. Dulu semua init + kompilasi shader glass di-await sebelum
 // runApp: buka pertama sesudah update (cache shader belum ada) layar
 // hitam kosong lama, dan satu init yang throw = hitam selamanya
 // karena runApp tidak pernah tercapai. Splash menunggu
 // AppBootstrap.ready sebelum pindah halaman.
 // Bootstrap dimulai SESUDAH frame splash pertama tampil, supaya
 // kerja sinkron init tidak menahan frame pertama.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _bootstrap().ignore();
  });
 // Tanpa liquid-glass shader wrap: bubble solid amber jauh lebih ringan
 // di frame pertama dan saat scroll.
  runApp(const MokoApp());
}


/// Inisialisasi awal di latar belakang splash. Setiap langkah dijaga
/// sendiri-sendiri: kegagalan satu service tidak menahan yang lain
/// dan tidak pernah menahan aplikasi di layar splash/hitam.
Future<void> _bootstrap() async {
  Future<void> guard(Future<void> Function() task) async {
    try {
      await task();
    } catch (e) {
      debugPrint('[Moko] Bootstrap step failed (ignored): $e');
    }
  }

  await Future.wait([
    guard(ApiClient.init),
    guard(ThemeProvider.instance.init),
    guard(AdultContentService.instance.init),
    guard(AnimeWatchProgressService.instance.init),
    guard(MalService.instance.init),
    guard(AutoRotateService.instance.init),
  ]);

 // Restore session auth dari cache lokal (butuh TokenStore dari
 // ApiClient.init, jadi sesudah Future.wait di atas).
  AuthProvider.instance.fastRestore();

  AppBootstrap.markReady();

 // Background services & validasi profil (tidak menahan splash).
 // SDK iklan/notifikasi ditunda sebentar supaya init native-nya tidak
 // berebut main thread dengan frame pertama halaman utama.
  UniversalNotificationService.instance.init();
  Future<void>.delayed(const Duration(seconds: 3), () {
    AdMobService.instance.init();
    OneSignalService.instance.init().ignore();
  }).ignore();
  AuthProvider.instance.refreshProfileInBackground().ignore();

 // Prefetch data anime home saat splash screen mulai berjalan.
  AnimeRepository.instance.prefetchHome();
}

class MokoApp extends StatefulWidget {
  const MokoApp({super.key});

  @override
  State<MokoApp> createState() => _MokoAppState();
}

class _MokoAppState extends State<MokoApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HomeWidgetService.instance.init(OneSignalService.navigatorKey);
    DeepLinkService.instance.init(OneSignalService.navigatorKey);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didHaveMemoryPressure() {
    super.didHaveMemoryPressure();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      DisplayModeService.instance.reassertOnResume();
      UniversalNotificationService.instance.refreshUnreadCounts();
      AutoRotateService.instance.checkPermission();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (!PipService.instance.isInPip.value) {
        AutoRotateService.instance.handleAppBackground();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: ThemeProvider.instance),
        ChangeNotifierProvider.value(value: AuthProvider.instance),
        ChangeNotifierProvider.value(value: AdultContentService.instance),
      ],
      child: Consumer<ThemeProvider>(
        builder: (ctx, theme, _) {
          return MaterialApp(
            navigatorKey: OneSignalService.navigatorKey,
            title: 'MOKO',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.buildLight(animationsEnabled: theme.isAnimationEnabled),
            darkTheme: AppTheme.buildDark(animationsEnabled: theme.isAnimationEnabled),
            themeMode: theme.flutterMode,
            navigatorObservers: [PipService.routeObserver],
            scrollBehavior: const MaterialScrollBehavior().copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
                PointerDeviceKind.stylus,
              },
              physics: (!kIsWeb && Platform.isWindows)
                  ? const ClampingScrollPhysics()
                  : const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              scrollbars: !kIsWeb && Platform.isWindows,
            ),
            home: const SplashScreen(),
            onGenerateRoute: (settings) {
              final name = settings.name ?? '';
       // Deep link (mis. moko://mal-callback?code=...) tidak boleh
       // berakhir di App404Screen: kembalikan ke halaman utama.
       // Deep link sendiri ditangani DeepLinkService lewat MethodChannel.
              if (name.contains('mal-callback') || name.startsWith('moko://')) {
                return CupertinoPageRoute(
                  builder: (_) => const SplashScreen(),
                  settings: settings,
                );
              }
              return null;
            },
            onUnknownRoute: (settings) => CupertinoPageRoute(
              builder: (_) => const App404Screen(),
            ),
            builder: (ctx, child) {
              return MediaQuery(
                  data: MediaQuery.of(ctx).copyWith(
          // Make text scale a bit more readable on big phones.
                    textScaler: TextScaler.linear(
                      (MediaQuery.of(ctx).textScaler.scale(1.0)).clamp(0.9, 1.15),
                    ),
                  ),
                  child: child!,
              );
            },
          );
        },
      ),
    );
  }
}

typedef AnimeVerseApp = MokoApp;
