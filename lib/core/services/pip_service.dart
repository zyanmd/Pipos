import 'dart:async' show Timer, unawaited;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'auto_rotate_service.dart';

/// Service terpusat untuk mengontrol Picture-in-Picture (PiP) dan Fullscreen khusus pemutar video.
/// Mendukung Android (Native OS PiP) dan Windows (Floating Always-on-Top PiP).
/// Menjamin bahwa layar selain pemutar video (komik, home, profil, dll.) TIDAK AKAN PERNAH masuk ke mode PiP.
class PipService {
  PipService._privateConstructor() {
    _channel.setMethodCallHandler(_handleMethodCall);
  }
  static final PipService instance = PipService._privateConstructor();

  /// Global route observer untuk mendeteksi perpindahan screen.
  /// Player subscribe ke observer ini. Observer ini hanya terpasang di
  /// navigator root (MaterialApp); navigator bersarang per tab memakai
  /// observer penerus dari [createTabRouteObserver] karena satu instance
  /// NavigatorObserver tidak boleh terpasang di beberapa Navigator
  /// sekaligus (assert `observer.navigator == null` di debug).
  static final RouteObserver<ModalRoute<dynamic>> routeObserver = RouteObserver<ModalRoute<dynamic>>();

  /// Buat observer baru untuk satu navigator tab. Setiap panggilan
  /// mengembalikan instance berbeda (satu per Navigator), tetapi semua
  /// event route diteruskan ke [routeObserver] sehingga callback
  /// RouteAware player (didPushNext/didPopNext/didPop) tetap terpicu
  /// saat layar lain dibuka di atas player dalam stack tab yang sama.
  static NavigatorObserver createTabRouteObserver() =>
      _PipRouteForwardingObserver();

  final List<VoidCallback> _pauseCallbacks = [];

  /// Daftarkan callback jeda (pause) dari pemutar video aktif
  void registerActivePlayer({required VoidCallback onPause}) {
    if (!_pauseCallbacks.contains(onPause)) {
      _pauseCallbacks.add(onPause);
    }
  }

  /// Hapus callback pemutar video
  void unregisterActivePlayer({required VoidCallback onPause}) {
    _pauseCallbacks.remove(onPause);
  }

  /// Menjeda secara instan semua pemutar video yang sedang aktif di aplikasi
  void pauseAllPlayers() {
    for (final cb in List<VoidCallback>.from(_pauseCallbacks)) {
      try {
        cb();
      } catch (e) {
        debugPrint('[PipService] pauseAllPlayers error: $e');
      }
    }
  }

  final MethodChannel _channel = const MethodChannel('com.moko.app/pip');
  final ValueNotifier<bool> isInPip = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isFullscreen = ValueNotifier<bool>(false);

  bool isAutoPipEnabled = false;
  bool _isVideoScreenActive = false;
  bool _isVideoPlaying = false;

  bool get isVideoScreenActive => _isVideoScreenActive;
  bool get isVideoPlaying => _isVideoPlaying;

  // ── Keep-screen-on terpusat (reference-counted per pemilik) ──────────────
  // Setiap player mendaftar sebagai pemilik selama layarnya terbuka. Layar
  // hanya boleh mati setelah SEMUA pemilik melepasnya, jadi satu screen /
  // service tidak bisa lagi mematikan wakelock milik player lain yang masih
  // memutar video (penyebab lama layar mati di tengah menonton).
  final Set<Object> _keepScreenOnOwners = <Object>{};
  static const Object _pipKeepScreenOnOwner = Object();
  Timer? _keepScreenOnReassertTimer;

  // Penanda generasi + antrean serial untuk _applyKeepScreenOn: acquire
  // yang langsung diikuti release (atau sebaliknya) tidak boleh berakhir
  // dengan flag native/wakelock menyala tanpa pemilik hanya karena
  // operasi async yang lebih lama selesai belakangan.
  int _keepScreenOnGeneration = 0;
  Future<void> _keepScreenOnApplyQueue = Future<void>.value();

  // Generasi fullscreen: enter yang disusul exit cepat (atau sebaliknya)
  // tidak boleh menimpa isFullscreen dengan hasil operasi yang basi.
  int _fullscreenGeneration = 0;

  /// Daftarkan [owner] (biasanya `this` dari State player) sebagai penahan
  /// layar menyala. Idempoten: panggilan berulang dari owner sama aman dan
  /// SELALU menerapkan ulang flag, supaya wakelock yang gagal menyala di
  /// awal atau ter-clear di tengah menonton (layar mati dikira idle)
  /// pulih pada acquire berikutnya. Selama masih ada pemilik, flag juga
  /// ditegaskan ulang berkala tiap 30 detik.
  void acquireKeepScreenOn(Object owner) {
    _keepScreenOnOwners.add(owner);
    _applyKeepScreenOn(true);
    _keepScreenOnReassertTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (_keepScreenOnOwners.isEmpty) {
          _stopKeepScreenOnReassert();
          return;
        }
        _applyKeepScreenOn(true);
      },
    );
  }

  /// Lepas tahan layar milik [owner]. Wakelock & flag native baru dimatikan
  /// bila tidak ada pemilik lain yang tersisa.
  void releaseKeepScreenOn(Object owner) {
    if (_keepScreenOnOwners.remove(owner) && _keepScreenOnOwners.isEmpty) {
      _stopKeepScreenOnReassert();
      _applyKeepScreenOn(false);
    }
  }

  void _stopKeepScreenOnReassert() {
    _keepScreenOnReassertTimer?.cancel();
    _keepScreenOnReassertTimer = null;
  }

  bool get hasKeepScreenOnOwners => _keepScreenOnOwners.isNotEmpty;

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onPipChanged') {
      final bool inPip = call.arguments as bool;
      if (isInPip.value == inPip) {
        return;
      }
      isInPip.value = inPip;
      if (!inPip) {
        // Saat keluar dari PiP, sinkronkan kembali status pemutaran
        if (!_isVideoScreenActive || !_isVideoPlaying) {
          setAutoPip(false);
        }
      }
    } else if (call.method == 'onFullscreenChanged') {
      final bool fs = call.arguments as bool;
      if (isFullscreen.value != fs) {
        isFullscreen.value = fs;
      }
    }
  }

  Future<bool> get isPipSupported async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
         defaultTargetPlatform == TargetPlatform.windows)) {
      try {
        final result = await _channel.invokeMethod<bool>('isPipSupported');
        return result ?? false;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  /// Memperbarui state pemutaran video secara presisi.
  /// Auto-PiP & Keep-Screen-On HANYA aktif jika:
  /// 1. Sedang berada di layar video ([isVideoScreen] == true)
  /// 2. Video benar-benar sedang diputar ([isPlaying] == true)
  void updateVideoPlaybackState({required bool isVideoScreen, required bool isPlaying}) {
    _isVideoScreenActive = isVideoScreen;
    _isVideoPlaying = isPlaying;
    final bool shouldEnablePip = isVideoScreen && isPlaying;
    setAutoPip(shouldEnablePip);
    // Jaga layar tetap menyala selama berada di layar video (termasuk saat buffering atau sedang fullscreen).
    // Lewat owner internal PiP agar tidak mematikan wakelock player lain.
    if (isVideoScreen) {
      acquireKeepScreenOn(_pipKeepScreenOnOwner);
    } else {
      releaseKeepScreenOn(_pipKeepScreenOnOwner);
    }
  }

  /// Terapkan status keep-screen-on ke WakelockPlus + flag native Android.
  /// Operasi diserialisasi lewat antrean dan diberi penanda generasi:
  /// permintaan yang sudah digantikan permintaan lebih baru dilewati,
  /// jadi keadaan akhir selalu mengikuti acquire/release terakhir
  /// (bukan operasi async yang kebetulan selesai paling akhir).
  Future<void> _applyKeepScreenOn(bool enabled) {
    final generation = ++_keepScreenOnGeneration;
    final task = _keepScreenOnApplyQueue.then((_) async {
      if (generation != _keepScreenOnGeneration) return;
      try {
        if (enabled) {
          await WakelockPlus.enable();
        } else {
          await WakelockPlus.disable();
        }
      } catch (_) {}

      // Permintaan lebih baru sudah mengantre dan akan menerapkan
      // keadaan akhir; jangan terapkan flag native yang basi ini.
      if (generation != _keepScreenOnGeneration) return;

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          await _channel.invokeMethod('setKeepScreenOn', {'enabled': enabled});
        } catch (e) {
          debugPrint('[PipService] setKeepScreenOn error: $e');
        }
      }
    });
    _keepScreenOnApplyQueue = task.catchError((_) {});
    return task;
  }

  /// Memaksa matikan PiP seketika (dipanggil saat buka komik, navigasi keluar video, dll.)
  void disablePipNow() {
    if (isInPip.value && !kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      exitPip();
    }
    if (isFullscreen.value) {
      // Pulihkan orientasi + system UI di SEMUA platform, bukan cuma
      // Windows: tanpa ini keluar dari player saat fullscreen membuat
      // aplikasi nyangkut landscape dan status/navigation bar hilang.
      exitFullscreen();
    }
    _isVideoScreenActive = false;
    _isVideoPlaying = false;
    isInPip.value = false;
    setAutoPip(false);
    // Hanya lepas tahan layar milik PiP sendiri; player lain yang masih
    // terbuka (masih memutar) tetap menahan layar menyala.
    releaseKeepScreenOn(_pipKeepScreenOnOwner);
    setBrightness(-1.0);
    unawaited(AutoRotateService.instance.handleAppBackground());
  }

  /// Masuk mode fullscreen (True OS Fullscreen di Windows, Immersive di Mobile)
  /// Jika [isPortrait] == true, layar tidak akan diputar ke landscape melainkan tetap portrait
  Future<bool> enterFullscreen({bool isPortrait = false}) async {
    final generation = ++_fullscreenGeneration;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      try {
        final result = await _channel.invokeMethod<bool>('setFullScreen', {'fullscreen': true});
        final ok = result ?? true;
        // isFullscreen hanya diubah sesudah operasi berhasil dan belum
        // digantikan enter/exit yang lebih baru.
        if (ok && generation == _fullscreenGeneration) {
          isFullscreen.value = true;
        }
        return ok;
      } catch (e) {
        debugPrint('[PipService] enterFullscreen error: $e');
        return false;
      }
    } else {
      try {
        if (!kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.android ||
             defaultTargetPlatform == TargetPlatform.iOS)) {
          // Orientasi + sembunyikan system UI bersamaan supaya transisi
          // satu gerakan, bukan layout melompat dua kali.
          await Future.wait([
            SystemChrome.setPreferredOrientations(
              isPortrait
                  ? [DeviceOrientation.portraitUp]
                  : [
                      DeviceOrientation.landscapeLeft,
                      DeviceOrientation.landscapeRight,
                    ],
            ),
            SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
          ]);
          try {
            await _channel.invokeMethod<bool>('enterFullscreen', {'isPortrait': isPortrait});
          } catch (e) {
            debugPrint('[PipService] enterFullscreen native error: $e');
          }
          unawaited(AutoRotateService.instance.handleFullscreenEnter());
        }
        if (generation == _fullscreenGeneration) {
          isFullscreen.value = true;
        }
        return true;
      } catch (e) {
        debugPrint('[PipService] enterFullscreen mobile error: $e');
        return false;
      }
    }
  }

  /// Keluar dari mode fullscreen dan kembalikan window/orientasi normal
  Future<bool> exitFullscreen() async {
    final generation = ++_fullscreenGeneration;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      try {
        final result = await _channel.invokeMethod<bool>('setFullScreen', {'fullscreen': false});
        final ok = result ?? true;
        if (ok && generation == _fullscreenGeneration) {
          isFullscreen.value = false;
        }
        return ok;
      } catch (e) {
        debugPrint('[PipService] exitFullscreen error: $e');
        // Operasi gagal: pulihkan state UI supaya nav bawah tidak
        // nyangkut tersembunyi; toggle berikutnya bisa mencoba lagi.
        if (generation == _fullscreenGeneration) {
          isFullscreen.value = false;
        }
        return false;
      }
    } else {
      try {
        SystemChrome.setSystemUIOverlayStyle(
          const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
        );
        if (!kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.android ||
             defaultTargetPlatform == TargetPlatform.iOS)) {
          try {
            await _channel.invokeMethod<bool>('exitFullscreen');
          } catch (e) {
            debugPrint('[PipService] exitFullscreen native error: $e');
          }
          // Kembali ke portrait + system UI bersamaan (satu transisi),
          // orientasi sama persis dengan default aplikasi di main.dart.
          await Future.wait([
            SystemChrome.setPreferredOrientations([
              DeviceOrientation.portraitUp,
            ]),
            SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge),
          ]);
          unawaited(AutoRotateService.instance.handleFullscreenExit());
          setBrightness(-1.0);
        }
        if (generation == _fullscreenGeneration) {
          isFullscreen.value = false;
        }
        return true;
      } catch (e) {
        debugPrint('[PipService] exitFullscreen mobile error: $e');
        if (generation == _fullscreenGeneration) {
          isFullscreen.value = false;
        }
        return false;
      }
    }
  }

  /// Mengatur kecerahan layar perangkat (0.01 - 1.0, atau -1.0 untuk mengembalikan ke sistem)
  Future<void> setBrightness(double brightness) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod('setBrightness', {'brightness': brightness});
      } catch (_) {}
    }
  }

  /// Masuk mode PiP secara manual (hanya jika sedang di layar video yang aktif)
  Future<bool> enterPip() async {
    if (!_isVideoScreenActive) {
      debugPrint('[PipService] Denied enterPip: not in an active video screen');
      return false;
    }

    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
         defaultTargetPlatform == TargetPlatform.windows)) {
      isInPip.value = true;
      try {
        final result = await _channel.invokeMethod<bool>('enterPip');
        if (result != true) {
          isInPip.value = false;
        }
        return result ?? false;
      } catch (e) {
        isInPip.value = false;
        debugPrint('[PipService] enterPip error: $e');
        return false;
      }
    }
    return false;
  }

  /// Keluar dari mode PiP secara manual (terutama di Windows untuk merestorasi window)
  Future<bool> exitPip() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      try {
        final result = await _channel.invokeMethod<bool>('exitPip');
        if (result == true) {
          isInPip.value = false;
        }
        return result ?? false;
      } catch (e) {
        debugPrint('[PipService] exitPip error: $e');
        isInPip.value = false;
        return false;
      }
    }
    isInPip.value = false;
    return true;
  }

  /// Memulai drag window di desktop (Windows) saat dalam mode PiP
  Future<void> startDragging() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      try {
        await _channel.invokeMethod('startDragging');
      } catch (_) {}
    }
  }

  Future<void> setAutoPip(bool enabled) async {
    isAutoPipEnabled = enabled;
    // Pengaman: Jangan biarkan Auto-PiP aktif jika layar video tidak aktif
    final bool effectiveEnabled = enabled && _isVideoScreenActive;
    isAutoPipEnabled = effectiveEnabled;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod('setAutoPip', {'enabled': effectiveEnabled});
      } catch (e) {
        debugPrint('[PipService] setAutoPip error: $e');
      }
    }
  }
}

/// Observer penerus untuk navigator bersarang per tab.
///
/// RouteObserver bersama ([PipService.routeObserver]) tidak bisa
/// dipasang langsung ke semua navigator tab: satu NavigatorObserver
/// hanya boleh terikat ke satu Navigator. Instance penerus ini dibuat
/// per tab (lihat [PipService.createTabRouteObserver]) dan meneruskan
/// setiap event route ke observer bersama, tempat player berlangganan
/// RouteAware. Route di stack tab dengan begitu memicu
/// didPushNext/didPopNext/didPop sama seperti route di navigator root,
/// tanpa notifikasi ganda karena tiap route hanya hidup di satu stack.
class _PipRouteForwardingObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    PipService.routeObserver.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    PipService.routeObserver.didPop(route, previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    PipService.routeObserver.didRemove(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    PipService.routeObserver.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}
