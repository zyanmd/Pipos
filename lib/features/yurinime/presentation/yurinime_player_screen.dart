import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fvp/fvp.dart';
import 'package:video_player/video_player.dart';
import '../../../core/player/moko_player_backend.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/adult_content_service.dart';
import '../../../core/services/auto_rotate_service.dart';
import '../../../core/services/pip_service.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../anime/presentation/widgets/anime_player_custom_controls.dart';
import '../data/models/yurinime_model.dart';
import '../data/yurinime_repository.dart';
import 'widgets/yurinime_card.dart';

/// Pemutar episode Hentai.
/// Strukturnya mengikuti halaman nonton anime biasa
/// (`anime_episode_player.dart`): area video 16:9 di atas, lalu judul,
/// pill Ganti Resolusi / Ganti Server (label netral S1/S2), pill
/// Ep Sebelumnya / Ep Selanjutnya, Daftar Episode, sinopsis.
///
/// Dua jalur server (pilih manual lewat "Ganti Server"):
/// * S1 "Server Utama": native FVP (libmdk, lewat `video_player`) dari
///  proxy VPS, dengan buffer FVP eksplisit (min 3 dtk, maks 120 dtk)
///  supaya tunnel lambat tidak gampang stall.
/// * S2 "Server Cadangan": WebView yang memuat halaman embed Abyss
///  (`embed_url` episode) — mesin browser yang sama dengan browser HP,
///  tanpa pre-resolve. Kualitas diatur dari menu di dalam player.
/// TIDAK ADA pindah server otomatis (perintah 2026-12-11: "jangan
/// pindah server gitu") — server hanya berpindah bila pengguna
/// mengetuk "Ganti Server" manual. Bila init gagal di server yang
/// sedang dipakai, tampil kartu error dan pengguna yang memilih
/// langkah berikutnya. Ganti kualitas/server mempertahankan posisi
/// putar. Bila pindah kualitas gagal (mis. 2160p 404 di sumber),
/// player balik otomatis ke kualitas sebelumnya yang jalan, di
/// server yang sama, + toast — video tetap terputar.
///
/// Jalur server pemutar.
enum _Server { s1, s2 }

extension _ServerLabel on _Server {
  String get code => switch (this) {
        _Server.s1 => 'S1',
        _Server.s2 => 'S2',
      };
  String get label => switch (this) {
        _Server.s1 => 'Server Utama',
        _Server.s2 => 'Server Cadangan',
      };
}

_Server _serverFromCode(String code) {
  switch (code) {
    case 'S2':
      return _Server.s2;
    default:
      return _Server.s1;
  }
}

class YurinimePlayerScreen extends StatefulWidget {
  final String episodeSlug;
  final String episodeTitle;
  final String seriesSlug;
  final String posterUrl;

 /// Daftar episode dari series (dimuat layar detail: batch + Ep 01-08).
 /// Dipakai strip/grid/prev-next. Halaman episode sendiri HANYA
 /// menautkan 3 episode, jadi episode_list-nya JANGAN jadi sumber
 /// utama (keluhan 2026-12-11: "eps nya bug cuma 3 padahal eps ada 8").
  final List<YurinimeEpisode> seriesEpisodes;

 /// Kualitas + server awal — diteruskan saat pindah episode dari
 /// strip, supaya kualitas pilihan pengguna TIDAK direset ke 480p
 /// diam-diam (keluhan 2026-12-11: "selalu aja dialihin ke 480").
  final String initialQuality;
  final bool initialUseProxy;

 /// Kode server awal ("S1"/"S2") — diteruskan saat pindah
 /// episode dari strip, supaya server pilihan pengguna TIDAK direset
 /// ke S1 diam-diam. Bila kosong, dipakai [initialUseProxy]
 /// (dari layar detail): true = S1, false = S2.
  final String initialServerCode;

 /// Fullscreen awal — diteruskan saat pindah episode dari strip,
 /// supaya episode baru TIDAK keluar fullscreen (keluhan 2026-12-11:
 /// "pas sedang fullscreen gw next eps mlh gak fullscreen dia").
  final bool initialFullscreen;

  const YurinimePlayerScreen({
    super.key,
    required this.episodeSlug,
    this.episodeTitle = '',
    this.seriesSlug = '',
    this.posterUrl = '',
    this.seriesEpisodes = const [],
    this.initialQuality = '',
    this.initialUseProxy = true,
    this.initialServerCode = '',
    this.initialFullscreen = false,
  });

  @override
  State<YurinimePlayerScreen> createState() => _YurinimePlayerScreenState();
}

class _YurinimePlayerScreenState extends State<YurinimePlayerScreen>
    with WidgetsBindingObserver, RouteAware {
  int? _lastPlayerUiSig;
  final _repo = YurinimeRepository.instance;

  YurinimeEpisodeDetail? _detail;
  List<YurinimeStream> _streams = [];
 // Daftar episode series hasil muat di player (fallback bila layar
 // detail tidak meneruskan seriesEpisodes — mis. dibuka bukan dari
 // detail). Diambil dari endpoint series (9 item incl. batch).
  List<YurinimeEpisode> _fetchedSeriesEpisodes = [];
  VideoPlayerController? _videoPlayerController;

  bool _isLoading = true;
  bool _isPlayerInitializing = true;
  String? _errorMessage;

  bool _isFullscreen = false;
 // Sekali saja: listener status animasi rute untuk initialFullscreen.
  bool _initialFullscreenListenerAttached = false;
  Animation<double>? _initialRouteAnimation;
  bool _controlsVisible = true;
  double _playbackSpeed = 1.0;
  String _selectedQuality = '';
 // Jalur server aktif (S1/S2 — lihat doc kelas). Hanya label
 // netral yang tampil di UI; nama sumber tidak pernah ditampilkan.
  _Server _server = _Server.s1;
 // Posisi native terakhir sebelum pindah ke WebView (S2 tidak bisa
 // melaporkan posisi) — dipakai saat kembali ke S1.
  Duration? _lastNativePosition;
 // --- S2 (WebView) ---
  WebViewController? _webViewController;
  Completer<bool>? _webViewLoadCompleter;
 // TIDAK ADA fallback server otomatis (perintah 2026-12-11: "jangan
 // pindah server gitu") — server hanya berpindah lewat ketukan
 // "Ganti Server" manual. Kualitas hanya berubah bila pengguna yang
 // memilih, kecuali balik-otomatis ke kualitas sebelumnya yang jalan
 // saat pindah kualitas gagal (lihat _changeQuality).
 // Generasi stream: tiap pemutaran baru (muat episode / ganti
 // kualitas / ganti server manual) menaikkan nomor ini; percobaan
 // lama yang masih menunggu init diabaikan saat selesai, supaya
 // init yang lambat tidak menimpa stream yang lebih baru.
  int _streamSession = 0;
  final ScrollController _episodeStripController = ScrollController();

  String get _currentSlug => widget.episodeSlug;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PipService.instance.acquireKeepScreenOn(this);
  // Pindah episode dari fullscreen (10122): layout fullscreen sejak
  // frame pertama (tanpa kedip ke portrait); orientasi + immersive UI
  // ditegaskan di post-frame dan saat transisi selesai.
    _isFullscreen = widget.initialFullscreen;
    if (widget.initialFullscreen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _reassertInitialFullscreen();
      });
    }
    _loadAndPlay();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      PipService.routeObserver.subscribe(this, route);
   // Tegaskan lagi fullscreen saat transisi pushReplacement selesai:
   // layar lama di-dispose belakangan dan sempat memulihkan setelan
   // auto-rotate / isFullscreen.value — jangan sampai menimpa layar baru.
      if (widget.initialFullscreen &&
          !_initialFullscreenListenerAttached) {
        _initialFullscreenListenerAttached = true;
        _initialRouteAnimation = route.animation;
        _initialRouteAnimation?.addStatusListener(_onInitialRouteAnimation);
      }
    }
  }

  void _onInitialRouteAnimation(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _initialRouteAnimation?.removeStatusListener(_onInitialRouteAnimation);
      _initialRouteAnimation = null;
      _reassertInitialFullscreen();
    }
  }

 /// Tegaskan orientasi + immersive UI fullscreen (hanya bila layar ini
 /// dibuka dari fullscreen dan pengguna belum keluar fullscreen).
 /// `enterFullscreen` idempotent: aman dipanggil post-frame dan sekali
 /// lagi saat transisi selesai.
  void _reassertInitialFullscreen() {
    if (!mounted || !widget.initialFullscreen || !_isFullscreen) return;
    unawaited(_enterFullscreen());
  }

  @override
  void didPushNext() => _onPausePlayer();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (defaultTargetPlatform == TargetPlatform.windows) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _onPausePlayer();
    }
  }

  bool get _isPortraitVideo {
    if (_server == _Server.s2) return false;
    final c = _videoPlayerController;
    if (c == null || !c.value.isInitialized) return false;
    final size = c.value.size;
    return (size.height > size.width) ||
        (c.value.aspectRatio > 0 && c.value.aspectRatio < 0.95);
  }

  void _syncPipState() {
    final isPlaying = _videoPlayerController?.value.isPlaying ?? false;
    PipService.instance.updateVideoPlaybackState(
      isVideoScreen: true,
      isPlaying: isPlaying,
    );
  }

  void _onPausePlayer() {
    try {
      if (_server == _Server.s2) {
    // WebView tidak punya pause native: hentikan video di halaman
    // lewat JavaScript (best-effort, supaya audio tidak jalan
    // terus saat aplikasi ke latar).
        _pauseWebViewVideo();
      } else {
        _videoPlayerController?.pause();
      }
      _syncPipState();
    } catch (_) {}
  }

 /// Jeda video di dalam halaman WebView (S2). Dijalankan tanpa
 /// await — kegagalan diabaikan. CATATAN (10122): dengan wrapper
 /// iframe, video ada di dalam iframe cross-origin sehingga
 /// `querySelector('video')` di dokumen atas tidak menemukannya —
 /// pemanggilan ini best-effort saja (tidak lagi bisa pause).
 /// Audio dihentikan andal lewat `_stopWebViewPlayback` saat pindah
 /// ke jalur native, dan lewat `about:blank` saat layar ditutup.
  Future<void> _pauseWebViewVideo() async {
    try {
      await _webViewController?.runJavaScript(
        'var v=document.querySelector("video");if(v){v.pause();}',
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _streamSession++;
    _initialRouteAnimation?.removeStatusListener(_onInitialRouteAnimation);
    _initialRouteAnimation = null;
    WidgetsBinding.instance.removeObserver(this);
    _episodeStripController.dispose();
    try {
      PipService.routeObserver.unsubscribe(this);
    } catch (_) {}
    _onPausePlayer();
    PipService.instance.releaseKeepScreenOn(this);
    PipService.instance.unregisterActivePlayer(onPause: _onPausePlayer);
    PipService.instance.disablePipNow();
    AutoRotateService.instance.handlePlayerDisposed();
    mokoDisposePlayer(_videoPlayerController);
  // WebView dihentikan supaya audio tidak jalan terus setelah layar
  // ditutup.
    try {
      _webViewController?.loadRequest(Uri.parse('about:blank'));
    } catch (_) {}
    super.dispose();
  }

  Future<void> _enterFullscreen() async {
    setState(() => _isFullscreen = true);
    await PipService.instance.enterFullscreen(isPortrait: _isPortraitVideo);
  }

  Future<void> _exitFullscreen() async {
    setState(() => _isFullscreen = false);
    await PipService.instance.exitFullscreen();
  }

  void _toggleFullscreen() {
    HapticFeedback.selectionClick();
    if (_isFullscreen) {
      _exitFullscreen();
    } else {
      _enterFullscreen();
    }
  }

  Future<void> _loadAndPlay() async {
    if (!AdultContentService.instance.is18Unlocked) {
      setState(() {
        _isLoading = false;
        _isPlayerInitializing = false;
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
   // Muat episode + stream; bila daftar episode series belum
   // diteruskan layar detail, muat series sekalian (paralel) supaya
   // strip/grid menampilkan 8 episode, bukan 3 dari episode_list.
      final needSeries = widget.seriesEpisodes.isEmpty &&
          widget.seriesSlug.isNotEmpty;
      final results = await Future.wait([
        _repo.getEpisode(_currentSlug),
        _repo.getStreams(_currentSlug),
        if (needSeries) _repo.getSeries(widget.seriesSlug),
      ]);
      if (!mounted) return;
      final detail = results[0] as YurinimeEpisodeDetail?;
      final streams = results[1] as List<YurinimeStream>;
      final seriesDetail = needSeries && results.length > 2
          ? results[2] as YurinimeSeriesDetail?
          : null;
      setState(() {
        _detail = detail;
        _streams = streams;
        if (seriesDetail != null) {
          _fetchedSeriesEpisodes = seriesDetail.episodes;
        }
        _isLoading = false;
      });
      if (detail == null && streams.isEmpty) {
        setState(() {
          _isPlayerInitializing = false;
          _errorMessage = 'Gagal memuat episode.';
        });
        return;
      }
   // Kualitas default: TERENDAH yang tersedia (biasanya 480p) —
   // HANYA untuk pemutaran pertama. Bila pindah episode dari strip
   // (initialQuality diteruskan), pakai kualitas pilihan pengguna
   // yang masih tersedia; JANGAN pernah reset diam-diam ke 480p.
   // Alasan default terendah: tunnel sumber lambat (~70-190 KB/s
   // di HP); 720p butuh ~172 KB/s terus-menerus (file ~68 MB /
   // durasi ~393 dtk) sehingga buffering tanpa henti, sedangkan
   // 480p cuma ~87 KB/s (~34 MB) dan masih muat di tunnel.
   // Kualitas lebih tinggi tetap bisa dipilih manual satu ketukan,
   // posisi putar dipertahankan.
      final labels = streams.map((s) => s.displayQuality).toList()
        ..sort((a, b) => _resolutionNumber(a).compareTo(_resolutionNumber(b)));
      final preferred = widget.initialQuality;
      final def = (preferred.isNotEmpty && labels.contains(preferred))
          ? preferred
          : (labels.isNotEmpty ? labels.first : '');
   // 10137: seleksi kemampuan decoder di awal; manual _changeQuality
   // tidak lewat sini dan tetap dihormati penuh.
      var effectiveDef = def;
      final defHeight = _resolutionNumber(def);
      if (def.isNotEmpty && defHeight > 0) {
        final caps = await mokoDecoderCaps();
        if (!mounted) return;
        final pick = mokoPickPlayableQuality(
          availableHeights: labels.map(_resolutionNumber).where((h) => h > 0).toList(),
          preferredHeight: defHeight,
          caps: caps,
        );
        if (pick.toast != null && pick.height != defHeight) {
          final capped = labels.firstWhere(
            (l) => _resolutionNumber(l) == pick.height,
            orElse: () => def,
          );
          if (capped != def) {
            effectiveDef = capped;
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(pick.toast!),
                  duration: const Duration(seconds: 3),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
        }
      }
      _selectedQuality = effectiveDef;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollStripToActive(),
      );
      if (effectiveDef.isNotEmpty) {
    // Server awal: initialServerCode (dari _playEpisode) diutamakan;
    // kalau kosong, petakan initialUseProxy (dari layar detail).
        final initialServer = widget.initialServerCode.isNotEmpty
            ? _serverFromCode(widget.initialServerCode)
            : (widget.initialUseProxy ? _Server.s1 : _Server.s2);
        await _startStream(effectiveDef, server: initialServer);
      } else {
        if (!mounted) return;
        setState(() {
          _isPlayerInitializing = false;
          _errorMessage = 'Stream video tidak tersedia untuk episode ini.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isPlayerInitializing = false;
        _errorMessage = 'Terjadi kesalahan. Coba lagi.';
      });
    }
  }

 /// Daftar episode untuk strip/grid/prev-next/nomor episode:
 /// 1) seriesEpisodes dari layar detail (batch + Ep 01-08),
 /// 2) hasil muat series di player (fallback),
 /// 3) episode_list halaman episode (HANYA 3 item — halaman episode
 ///  memang cuma menautkan 3 episode — terakhir, jangan andalkan).
  List<YurinimeEpisode> get _episodeList {
    if (widget.seriesEpisodes.isNotEmpty) return widget.seriesEpisodes;
    if (_fetchedSeriesEpisodes.isNotEmpty) return _fetchedSeriesEpisodes;
    return _detail?.episodeList ?? [];
  }

 /// Geser strip episode ke episode yang sedang diputar.
  void _scrollStripToActive() {
    final list = _episodeList;
    final idx = list.indexWhere((e) => e.episodeKey == _currentSlug);
    if (idx <= 0 || !_episodeStripController.hasClients) return;
  // Lebar chip diperkirakan 48px (nomor) / 72px (chip "Batch" lebih
  // lebar) + separator 8px antar chip.
    double target = 0;
    for (var i = 0; i < idx; i++) {
      target += list[i].isBatch ? 72.0 : 48.0;
      target += 8.0;
    }
    final clamped = target.clamp(
      0.0,
      _episodeStripController.position.maxScrollExtent,
    );
    _episodeStripController.jumpTo(clamped);
  }

 /// Nomor episode yang sedang diputar, untuk judul + strip.
 /// Diambil dari daftar episode bila sudah dimuat, kalau belum dari
 /// judul/slug ("Episode (01)" / "episode-01"). Batch mengembalikan
 /// 'Batch' (bukan "0", bukan "1" dari regex "Episode 01" di judul
 /// batch "…Batch (Episode 01 – 08)…").
  String get _displayEpisodeNumber {
    final list = _episodeList;
    final idx = list.indexWhere((e) => e.episodeKey == _currentSlug);
    if (idx >= 0) {
      if (list[idx].isBatch) return 'Batch';
      if (list[idx].number > 0) return '${list[idx].number}';
    }
  // Judul batch mengandung "Batch" — cek dulu sebelum regex, kalau
  // tidak regex menangkap "01" dari "(Episode 01 – 08)".
    final titleSrc = '${_detail?.title ?? ''} ${widget.episodeTitle}';
    if (titleSrc.toLowerCase().contains('batch')) return 'Batch';
    final src = '$titleSrc $_currentSlug';
    final m = RegExp(r'[Ee]pisode[^0-9]*(\d{1,3})').firstMatch(src);
    if (m != null) return '${int.parse(m.group(1)!)}';
    return '';
  }

  YurinimeStream? _streamFor(String quality) {
    for (final s in _streams) {
      if (s.displayQuality == quality) return s;
    }
    return _streams.isNotEmpty ? _streams.first : null;
  }

 /// Memulai stream [quality] di jalur [server], mempertahankan
 /// [seekToPos] dan keadaan putar [autoPlay] bila ada.
 ///
 /// ATURAN SERVER (perintah 2026-12-11: "jangan pindah server gitu"):
 /// TIDAK ADA fallback server otomatis. Server hanya berpindah bila
 /// pengguna mengetuk "Ganti Server" manual. Gagal init di server ini
 /// = kartu error (atau balik-otomatis kualitas/server sebelumnya di
 /// tangan pemanggil manual, lihat _changeQuality / _changeServer).
 /// Kualitas hanya berubah bila pengguna yang memilih (kecuali
 /// balik-otomatis itu).
 ///
 /// Mengembalikan true bila video mulai diputar, false bila gagal
 /// (init gagal / halaman WebView gagal dimuat /
 /// percobaan basi) — pemanggil manual memakai hasil ini untuk balik
 /// ke kualitas/server sebelumnya yang jalan.
 ///
 /// GANTI KUALITAS MANUAL (kriteria 2026-12-11 14:50: "pas ganti
 /// resolusi lancar"): stream di sini MP4 progresif, jadi ganti
 /// kualitas mau tidak mau re-init controller dari nol (tidak ada
 /// jalur HLS adaptif) — yang dijaga mulus: posisi putar
 /// dipertahankan (seek sebelum play), keadaan putar dipertahankan
 /// (pause tetap pause, tidak dipaksa play), dan server TIDAK
 /// dipaksa kembali ke S1 (pemanggil meneruskan jalur aktif).
 /// Ditambah penjaga generasi: ketukan cepat beruntun hanya
 /// memberlakukan percobaan terakhir, init lama yang tertinggal
 /// diabaikan supaya tidak menimpa stream baru.
  Future<bool> _startStream(
    String quality, {
    required _Server server,
    Duration? seekToPos,
    bool autoPlay = true,
  }) async {
    final stream = _streamFor(quality);
    if (stream == null) return false;
  // Tiap pemutaran baru = generasi baru; percobaan lama yang masih
  // menunggu init diabaikan saat selesai, supaya init yang lambat
  // tidak menimpa stream yang lebih baru.
    _streamSession++;
    final session = _streamSession;
    PipService.instance.acquireKeepScreenOn(this);
    setState(() {
      _isPlayerInitializing = true;
      _errorMessage = null;
      _selectedQuality = quality;
   // Pill Ganti Server selalu mencerminkan jalur yang benar-benar
   // dipakai — jalur hanya berubah lewat ketukan manual pengguna
   // (tidak ada pindah server otomatis).
      _server = server;
    });
    if (server == _Server.s2) {
      return _startWebView(session: session);
    }
    return _startNative(
      quality,
      server: server,
      session: session,
      seekToPos: seekToPos,
      autoPlay: autoPlay,
    );
  }

 /// Posisi putar native saat ini (atau posisi terakhir yang tersimpan
 /// bila sedang di S2/WebView — WebView tidak bisa melaporkan posisi).
  Duration? _currentNativePosition() {
    if (_server == _Server.s2) return _lastNativePosition;
    final pos = _videoPlayerController?.value.position;
    if (pos != null && pos > Duration.zero) {
      _lastNativePosition = pos;
      return pos;
    }
    return _lastNativePosition;
  }

 /// Apakah video sedang diputar (untuk mempertahankan keadaan
 /// play/pause saat ganti kualitas/server). Di S2 diasumsikan sedang
 /// putar — WebView tidak bisa melaporkan keadaannya.
  bool _wasPlaying() {
    if (_server == _Server.s2) return true;
    final c = _videoPlayerController;
    return c == null || !c.value.isInitialized || c.value.isPlaying;
  }

 /// Buang controller native saja.
  Future<void> _disposeNativeController() async {
    final old = _videoPlayerController;
    _videoPlayerController = null;
    try {
      await mokoDisposePlayer(old);
    } catch (_) {}
  }

 /// Hentikan semua pemutaran native (controller).
  Future<void> _stopNativePlayback() async {
    await _disposeNativeController();
  }

 /// Hentikan pemutaran WebView S2 (buang iframe player) — dipakai
 /// saat pindah ke jalur native (S1) supaya audio dari dalam
 /// iframe tidak jalan terus di latar. Dengan wrapper iframe,
 /// `querySelector('video')` di dokumen atas tidak lagi mencapai
 /// video (cross-origin), jadi satu-satunya cara andal adalah
 /// membuang halaman WebView-nya.
  void _stopWebViewPlayback() {
    try {
      _webViewController?.loadRequest(Uri.parse('about:blank'));
    } catch (_) {}
  }

 /// Jalur native (S1 proxy VPS).
  Future<bool> _startNative(
    String quality, {
    required _Server server,
    required int session,
    Duration? seekToPos,
    bool autoPlay = true,
  }) async {
    final stream = _streamFor(quality);
    if (stream == null) return false;
  // Pindah dari S2: buang iframe WebView supaya audionya berhenti
  // (video di dalam iframe tidak bisa di-pause lewat JS top-level).
    _stopWebViewPlayback();
  // S1: proxy VPS (jalur 10119, tidak berubah kecuali tuning buffer
  // FVP eksplisit setelah init — lihat _initNativeController).
    final url = _repo.proxyAbsoluteUrl(stream);
    if (url.isEmpty) return false;
    await _stopNativePlayback();
    if (!mounted || session != _streamSession) return false;
    VideoPlayerController? controller;
    try {
      final headers = <String, String>{
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36 Moko/1.0',
        'Accept': '*/*',
      };
      controller = await mokoCreatePlayer(
        url: Uri.parse(url),
        httpHeaders: headers,
        options: VideoPlayerOptions(mixWithOthers: false),
        initTimeout: const Duration(seconds: 30),
      );
    } catch (_) {
      if (!mounted || session != _streamSession) return false;
      setState(() {
        _isPlayerInitializing = false;
        _errorMessage =
            'Gagal memutar video. Coba kualitas lebih rendah atau ganti server.';
      });
      return false;
    }
    final ok = await _initNativeController(
      controller,
      session: session,
      seekToPos: seekToPos,
      autoPlay: autoPlay,
    );
    if (!ok) {
      if (!mounted || session != _streamSession) return false;
      setState(() {
        _isPlayerInitializing = false;
        _errorMessage =
            'Gagal memutar video. Coba kualitas lebih rendah atau ganti server.';
      });
      return false;
    }
    return true;
  }

 /// Init controller native (S1 network): batas 30
 /// dtk, tuning buffer FVP, seek + play, daftar ke PiP. Mengembalikan
 /// true bila video mulai diputar. TIDAK menampilkan kartu error
 /// sendiri saat gagal — pemanggil yang memutuskan.
 /// Controller yang gagal selalu dibuang di sini.
  Future<bool> _initNativeController(
    VideoPlayerController controller, {
    required int session,
    Duration? seekToPos,
    bool autoPlay = true,
  }) async {
    try {
   // Batas waktu init: tunnel yang mati tidak boleh menggantung
   // selamanya di "Memuat video…"; habis 30 dtk dianggap gagal dan
   // masuk jalur error di bawah.
   // Controller sudah ter-initialize oleh mokoCreatePlayer (batas 30 dtk).
      if (!mounted || session != _streamSession) {
        await mokoDisposePlayer(controller);
        return false;
      }
      controller.setLooping(false);
      controller.setPlaybackSpeed(_playbackSpeed);
   // FVP (libmdk, 10120): buffer eksplisit per player. main.dart
   // memasang properti global 'buffer.range': '30000' yang menurut
   // dok MDK hanya mengisi min (maks tetap default 4 dtk) — di sini
   // dikunci eksplisit: tahan 3 dtk sebelum lanjut setelah stall
   // (jangan 30 dtk), bank sampai 60 dtk (1080p ~28 MB, masih di
   // bawah batas demuxer 32 MB), jangan buang frame.
      try {
        controller.setBufferRange(min: 3000, max: 120000, drop: false);
      } catch (_) {}
      if (seekToPos != null) {
        try {
          await controller.seekTo(seekToPos);
        } catch (_) {}
      }
      if (!mounted || session != _streamSession) {
        await mokoDisposePlayer(controller);
        return false;
      }
   // Pertahankan keadaan putar: ganti kualitas/server saat pause
   // tidak boleh tiba-tiba memutar video.
      if (autoPlay) await controller.play();
      if (!mounted || session != _streamSession) {
        mokoDisposePlayer(controller);
        return false;
      }
   // Bila layar dibuka dari fullscreen (pindah episode), tegaskan lagi
   // orientasi setelah ukuran video diketahui (_isPortraitVideo kini
   // akurat — saat post-frame tadi controller belum init) — tanpa
   // mengubah _isFullscreen.
      if (widget.initialFullscreen && _isFullscreen) {
        unawaited(
          PipService.instance.enterFullscreen(isPortrait: _isPortraitVideo),
        );
      }
      PipService.instance.registerActivePlayer(onPause: _onPausePlayer);
      final started = controller;
      setState(() {
        _videoPlayerController = started;
        _isPlayerInitializing = false;
      });
      _lastPlayerUiSig = null;
      started.addListener(() {
        if (!mounted) return;
    // Ringan: jangan rebuild seluruh layar tiap tick posisi.
    // Kontrol punya listener sendiri yang sudah ter-throttle;
    // layar hanya perlu rebuild saat status putar/buffering/
    // inisialisasi berubah.
        final v = started.value;
        final sig = Object.hash(v.isPlaying, v.isBuffering, v.isInitialized,
            v.hasError, v.size.width, v.size.height,);
        if (sig == _lastPlayerUiSig) return;
        _lastPlayerUiSig = sig;
        _syncPipState();
        setState(() {});
      });
      _syncPipState();
      return true;
    } catch (_) {
   // Percobaan basi (pengguna sudah ganti kualitas/server/episode
   // selagi init ini berjalan): diamkan, jangan menimpa stream baru.
      if (!mounted || session != _streamSession) {
        try {
          await mokoDisposePlayer(controller);
        } catch (_) {}
        return false;
      }
      try {
        await mokoDisposePlayer(controller);
      } catch (_) {}
      return false;
    }
  }

 /// S2 (WebView): muat halaman embed Abyss (`embed_url` episode).
 /// Mengembalikan true bila halaman selesai dimuat; false bila gagal
 /// (URL kosong / error halaman utama / timeout 30 dtk). WebView
 /// mengikuti redirect/cookie/TLS sendiri seperti browser — tanpa
 /// pre-resolve. Pemutaran native dihentikan dulu supaya tidak ada
 /// dua suara.
 ///
 /// PENTING (10122): halaman embed punya frame-buster — dimuat
 /// top-level langsung ia melempar ke `https://abyss.to` dan player
 /// tidak pernah init (layar hitam, 10120). Karena itu embed TIDAK
 /// dimuat langsung, melainkan di dalam `<iframe>` pada halaman
 /// wrapper lokal (persis seperti situs yang me-embed-nya): di dalam
 /// frame, `top.location != self.location` sehingga frame-buster
 /// tidak menembak dan player init seperti di browser.
  Future<bool> _startWebView({required int session}) async {
    final embedUrl = _detail?.embedUrl ?? '';
    final fallbackUrl = embedUrl.isEmpty
        ? _detail?.servers
                .where((s) => s.embedUrl.isNotEmpty)
                .map((s) => s.embedUrl)
                .firstOrNull ??
            ''
        : embedUrl;
    if (fallbackUrl.isEmpty) {
      if (!mounted || session != _streamSession) return false;
      setState(() {
        _isPlayerInitializing = false;
        _errorMessage =
            'Server Cadangan tidak bisa dijangkau. Coba lagi atau ganti server.';
      });
      return false;
    }
    await _stopNativePlayback();
    if (!mounted || session != _streamSession) return false;
    final controller = _ensureWebViewController();
    final completer = Completer<bool>();
    _webViewLoadCompleter = completer;
    try {
      await controller.loadHtmlString(_buildWebViewWrapper(fallbackUrl));
    } catch (_) {
      if (!mounted || session != _streamSession) return false;
      setState(() {
        _isPlayerInitializing = false;
        _errorMessage =
            'Server Cadangan tidak bisa dijangkau. Coba lagi atau ganti server.';
      });
      return false;
    }
  // onPageFinished kini hanya menandakan wrapper lokal selesai —
  // BUKAN player di iframe sudah jalan. Tunggu sinyal load iframe
  // (poll `window.__pmLoaded`) sampai 30 dtk; error halaman utama
  // menyelesaikan completer lebih cepat (lihat NavigationDelegate).
    final ok = await _waitForWebViewPlayer(session: session);
    if (!mounted || session != _streamSession) return false;
    if (!ok) {
      setState(() {
        _isPlayerInitializing = false;
        _errorMessage =
            'Server Cadangan tidak bisa dijangkau. Coba lagi atau ganti server.';
      });
      return false;
    }
    setState(() => _isPlayerInitializing = false);
    return true;
  }

 /// Halaman wrapper lokal untuk S2: embed dimuat di dalam `<iframe>`
 /// (bukan top-level) supaya frame-buster halaman embed tidak
 /// menembak. Iframe `load` menandai `window.__pmLoaded` untuk
 /// dideteksi polling `_waitForWebViewPlayer`. URL embed di-escape
 /// untuk atribut HTML; jangan pernah hardcode slug di sini.
  String _buildWebViewWrapper(String embedUrl) {
    final src =
        embedUrl.replaceAll('&', '&amp;').replaceAll('"', '&quot;');
    return '<!doctype html><html><head><meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no"><style>html,body{margin:0;padding:0;background:#000;height:100%;overflow:hidden}iframe{border:0;width:100%;height:100%;display:block}</style></head><body><iframe src="$src" allowfullscreen allow="autoplay; fullscreen; encrypted-media; picture-in-picture"></iframe><script>window.__pmLoaded=false;var f=document.querySelector("iframe");if(f){f.addEventListener("load",function(){window.__pmLoaded=true;});}</script></body></html>';
  }

 /// Tunggu sinyal load iframe player S2 (`window.__pmLoaded`, diset
 /// `iframe.onload` di halaman wrapper) dengan polling tiap 500 ms
 /// sampai 30 dtk. Mengembalikan true bila flag muncul, false bila
 /// timeout / sesi sudah basi / halaman error (completer
 /// diselesaikan `onWebResourceError` lebih dulu).
  Future<bool> _waitForWebViewPlayer({required int session}) async {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(deadline)) {
      if (!mounted || session != _streamSession) return false;
      final completer = _webViewLoadCompleter;
      if (completer != null && completer.isCompleted) {
        return await completer.future;
      }
      try {
        final loaded = await _webViewController
            ?.runJavaScriptReturningResult('window.__pmLoaded === true');
        if (loaded == true || loaded.toString() == 'true') {
          if (completer != null && !completer.isCompleted) {
            completer.complete(true);
          }
          return true;
        }
      } catch (_) {
    // Wrapper belum siap dievaluasi — coba lagi di jeda berikut.
      }
      await Future.delayed(const Duration(milliseconds: 500));
    }
    return false;
  }

 /// Controller WebView S2 (dibuat sekali, dipakai ulang tiap pindah
 /// ke S2). JavaScript + DOM storage aktif (player butuh),
 /// pemutaran media tanpa gestur (tombol play di dalam player tetap
 /// jalan), navigasi hanya diizinkan ke domain player + host
 /// video/CDN — sisanya diblokir (iklan/popup).
  WebViewController _ensureWebViewController() {
    final existing = _webViewController;
    if (existing != null) return existing;
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
      // Sengaja TIDAK menyelesaikan completer: yang selesai di
      // sini hanya wrapper lokal (loadHtmlString), BUKAN player
      // di dalam iframe. Sinyal sukses datang dari polling
      // `window.__pmLoaded` (lihat _waitForWebViewPlayer).
          },
          onWebResourceError: (error) {
      // Gagal muat: error halaman utama (wrapper) SELALU
      // menggagalkan; error sub-frame HANYA bila dari host
      // player (iframe embed gagal dimuat) — error sub-resource
      // lain (mis. iklan yang diblokir) diabaikan.
            final errorHost =
                Uri.tryParse(error.url ?? '')?.host ?? '';
            final isPlayerFrame = errorHost ==
                    'player.abyssplayer.com' ||
                errorHost.endsWith('.abyssplayer.com');
            if (error.isForMainFrame != true && !isPlayerFrame) return;
            final completer = _webViewLoadCompleter;
            if (completer != null && !completer.isCompleted) {
              completer.complete(false);
            }
            if (mounted && _server == _Server.s2) {
              setState(() {
                _isPlayerInitializing = false;
                _errorMessage =
                    'Server Cadangan tidak bisa dijangkau. Coba lagi atau ganti server.';
              });
            }
          },
          onNavigationRequest: (request) {
            final host = Uri.tryParse(request.url)?.host ?? '';
            if (_isAllowedWebViewHost(host)) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      );
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final androidController =
            controller.platform as AndroidWebViewController;
        androidController.setMediaPlaybackRequiresUserGesture(false);
      } catch (_) {}
    }
    _webViewController = controller;
    return controller;
  }

 /// Host yang boleh dinavigasi WebView S2: domain player Abyss +
 /// host video/CDN tempat file video berada (tunnel Cloudflare +
 /// domain sora, terlihat di URL stream episode). Pengambilan video
 /// oleh `<video>` bukan navigasi, jadi tidak terpengaruh allowlist
 /// ini; yang diblokir hanya pindah halaman / jendela baru
 /// (iklan/popup).
  bool _isAllowedWebViewHost(String host) {
    if (host.isEmpty) return false;
    if (host == 'player.abyssplayer.com' ||
        host.endsWith('.abyssplayer.com')) {
      return true;
    }
    if (host.endsWith('.trycloudflare.com')) return true;
    if (host.endsWith('.sssrr.org')) return true;
    return false;
  }

 /// Ganti kualitas manual: posisi putar + keadaan putar (play/pause)
 /// + server aktif dipertahankan — tidak mulai dari awal, tidak
 /// dipaksa play, tidak loncat kembali ke S1, TIDAK pindah server.
 /// Bila kualitas baru gagal diputar (mis. 2160p 404 di sumber),
 /// balik OTOMATIS ke kualitas sebelumnya yang sedang jalan, di
 /// server yang sama, + toast — video tetap terputar, tanpa kartu
 /// error. Hanya bila balik itu pun gagal, kartu error yang tampil.
 /// Satu kali balik per aksi ganti kualitas: tidak ada putaran retry
 /// tanpa akhir. Tidak berlaku di S2 (pill resolusi disembunyikan —
 /// kualitas diatur dari menu di dalam player).
  Future<void> _changeQuality(String quality) async {
    if (quality == _selectedQuality) return;
    if (_server == _Server.s2) return;
    HapticFeedback.selectionClick();
    final prevQuality = _selectedQuality;
    final prevServer = _server;
    final pos = _currentNativePosition();
  // Putar setelah pindah kecuali pengguna memang sedang pause video
  // yang sudah jalan (belum ada controller / belum init = muat awal,
  // tetap autoplay).
    final wasPlaying = _wasPlaying();
    final ok = await _startStream(
      quality,
      server: _server,
      seekToPos: pos,
      autoPlay: wasPlaying,
    );
  // Gagal pindah resolusi dan pengguna belum sempat pindah
  // kualitas/server lagi: kembali ke kualitas yang tadi jalan,
  // server yang sama persis.
    if (!ok &&
        mounted &&
        prevQuality.isNotEmpty &&
        _selectedQuality == quality &&
        _server == prevServer) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$quality tidak tersedia saat ini, kembali ke $prevQuality',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
      await _startStream(
        prevQuality,
        server: prevServer,
        seekToPos: pos,
        autoPlay: wasPlaying,
      );
    }
  }

 /// Ganti jalur stream secara manual (S1/S2),
 /// mempertahankan posisi putar + keadaan putar. Server HANYA
 /// berpindah lewat ketukan ini — tidak ada pindah server otomatis
 /// di tempat lain. Bila server baru gagal diputar, balik OTOMATIS
 /// ke server sebelumnya yang sedang jalan (kualitas sama) + toast.
 /// Hanya bila balik itu pun gagal, kartu error yang tampil.
  Future<void> _changeServer(_Server server) async {
    if (server == _server) return;
    if (_streams.isEmpty || _selectedQuality.isEmpty) return;
    HapticFeedback.selectionClick();
    final prevServer = _server;
    final quality = _selectedQuality;
    final pos = _currentNativePosition();
    final wasPlaying = _wasPlaying();
    final ok = await _startStream(
      quality,
      server: server,
      seekToPos: pos,
      autoPlay: wasPlaying,
    );
  // Gagal pindah server dan pengguna belum sempat pindah
  // kualitas/server lagi: kembali ke server yang tadi jalan.
    if (!ok &&
        mounted &&
        _server == server &&
        _selectedQuality == quality) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${server.label} tidak bisa dijangkau, kembali ke ${prevServer.label}',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
      await _startStream(
        quality,
        server: prevServer,
        seekToPos: pos,
        autoPlay: wasPlaying,
      );
    }
  }

  void _playEpisode(String episodeSlug, String title) {
    HapticFeedback.mediumImpact();
    _onPausePlayer();
    Navigator.pushReplacement(
      context,
      CupertinoPageRoute(
        builder: (_) => YurinimePlayerScreen(
          episodeSlug: episodeSlug,
          episodeTitle: title,
          seriesSlug: widget.seriesSlug,
          posterUrl: widget.posterUrl,
     // Teruskan daftar episode + kualitas/server pilihan supaya
     // pindah episode TIDAK me-reset kualitas ke 480p / server
     // ke S1 (keluhan 2026-12-11: "selalu aja dialihin ke 480").
          seriesEpisodes: _episodeList,
          initialQuality: _selectedQuality,
          initialUseProxy: _server == _Server.s1,
          initialServerCode: _server.code,
     // Teruskan fullscreen: episode baru tetap fullscreen.
          initialFullscreen: _isFullscreen,
        ),
      ),
    );
  }

 /// Sheet pilih resolusi ala pemutar anime biasa
 /// (`_showQualityPickerModal` di anime_episode_player.dart).
  void _showQualityPickerSheet(BuildContext context) {
    if (_streams.isEmpty) return;
    HapticFeedback.selectionClick();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hairlineColor = isDark
        ? AppColors.hairlineDark
        : AppColors.hairlineLight;
    final qualities = _streams.map((s) => s.displayQuality).toList()
      ..sort((a, b) => _resolutionNumber(b).compareTo(_resolutionNumber(a)));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppMetrics.sheetRadius)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black26,
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(CupertinoIcons.slider_horizontal_3, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Pilih Resolusi Video',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 0.5, color: hairlineColor),
                ...qualities.map((q) {
                  final active = q == _selectedQuality;
                  return ListTile(
                    leading: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? (isDark ? Colors.white : Colors.black)
                            : (isDark
                                  ? Colors.white10
                                  : Colors.black.withValues(alpha: 0.06)),
                        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                      ),
                      child: Text(
                        q,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? (isDark ? Colors.black : Colors.white)
                              : (isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ),
                    title: Text(
                      _qualitySubtitle(q),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: active
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    trailing: active
                        ? const Icon(CupertinoIcons.checkmark_alt, size: 18)
                        : null,
                    onTap: () {
                      Navigator.pop(ctx);
                      _changeQuality(q);
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  int _resolutionNumber(String q) {
    return int.tryParse(q.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  }

  String _qualitySubtitle(String q) {
    switch (q) {
      case '2160p':
        return '4K (2160p)';
      case '1440p':
        return 'QHD (1440p)';
      case '1080p':
        return 'Full HD (1080p)';
      case '720p':
        return 'HD (720p)';
      case '480p':
        return 'Standar (480p - Rekomendasi)';
      case '360p':
        return 'Hemat Kuota (360p)';
      default:
        return q;
    }
  }

 /// Sheet pilih server ala pemutar anime biasa
 /// (`_showServerPickerModalSheet` di anime_episode_player.dart).
 /// Hanya label netral S1/S2 — nama sumber tidak pernah ditampilkan.
  void _showServerPickerSheet(BuildContext context) {
    if (_streams.isEmpty) return;
    HapticFeedback.selectionClick();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hairlineColor = isDark
        ? AppColors.hairlineDark
        : AppColors.hairlineLight;
    final servers = <({String code, String label, _Server server})>[
      (code: 'S1', label: 'Server Utama', server: _Server.s1),
      (code: 'S2', label: 'Server Cadangan', server: _Server.s2),
    ];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppMetrics.sheetRadius)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black26,
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(CupertinoIcons.tv, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Pilih Server Video',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 0.5, color: hairlineColor),
                ...servers.map((s) {
                  final active = s.server == _server;
                  return ListTile(
                    leading: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? (isDark ? Colors.white : Colors.black)
                            : (isDark
                                  ? Colors.white10
                                  : Colors.black.withValues(alpha: 0.06)),
                        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                      ),
                      child: Text(
                        s.code,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? (isDark ? Colors.black : Colors.white)
                              : (isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ),
                    title: Text(
                      s.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: active
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    trailing: active
                        ? const Icon(CupertinoIcons.checkmark_alt, size: 18)
                        : null,
                    onTap: () {
                      Navigator.pop(ctx);
                      _changeServer(s.server);
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

 /// Sheet pilih episode ala pemutar anime biasa: grid 5 kolom bubble-chip.
  void _showEpisodePickerSheet(
    BuildContext context,
    List<YurinimeEpisode> episodes,
    bool isDark,
  ) {
    if (episodes.isEmpty) return;
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppMetrics.sheetRadius)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (sheetCtx, scrollCtrl) {
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 36,
                  height: 5,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black26,
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            CupertinoIcons.square_stack_3d_up_fill,
                            size: 16,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Pilih Episode (${episodes.length})',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(
                          CupertinoIcons.xmark_circle_fill,
                          size: 22,
                        ),
                        color: isDark ? Colors.white38 : Colors.black38,
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, thickness: 0.5),
                Expanded(
                  child: GridView.builder(
                    controller: scrollCtrl,
                    padding: EdgeInsets.fromLTRB(
                      16,
                      16,
                      16,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    physics: const BouncingScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      mainAxisExtent: AppMetrics.compactHeight + 6,
                    ),
                    itemCount: episodes.length,
                    itemBuilder: (context, idx) {
                      final ep = episodes[idx];
                      final active = ep.episodeKey == _currentSlug;
                      return Center(
                        child: BubbleActionPill(
                          label: ep.numberLabel,
                          isActive: active,
                          height: AppMetrics.compactHeight,
                          onTap: () {
                            Navigator.pop(ctx);
                            if (!active) {
                              _playEpisode(ep.episodeKey, ep.title);
                            }
                          },
                        ),
                      );
                    },
cacheExtent: 400,
),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurfaceRaised : AppColors.lightBackground;
    final textPrimary = isDark ? Colors.white : AppColors.darkCard;
    final textMuted = isDark ? Colors.white60 : AppColors.lightTextMuted;

    if (!AdultContentService.instance.is18Unlocked) {
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(context).pop(),
            child: Icon(CupertinoIcons.back, color: textPrimary),
          ),
        ),
        body: const YurinimeLockedView(),
      );
    }

    final c = _videoPlayerController;
    final initialized = c != null && c.value.isInitialized;

  // Struktur halaman mengikuti pemutar anime biasa (mobile):
  // area video 16:9 (dibatasi maks 38% tinggi layar) di atas, lalu
  // ListView isi halaman di bawahnya. Isi halaman dirender SEGERA
  // (judul dari argumen navigasi, pill dengan keadaan loading sendiri)
  // — tidak pernah disembunyikan di balik satu spinner halaman penuh,
  // supaya saat video masih buffering halamannya tetap terlihat lengkap
  // dan berguna, seperti di screenshot acuan pemutar anime.
    return PopScope(
      canPop: !_isFullscreen,
      onPopInvokedWithResult: (didPop, _) {
    // Tombol back saat fullscreen: keluar fullscreen dulu,
    // bukan keluar halaman.
        if (!didPop && _isFullscreen) _exitFullscreen();
      },
      child: Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        top: !_isFullscreen,
        bottom: !_isFullscreen,
        child: _isFullscreen
            ? _buildPlayerArea(initialized, textPrimary)
            : Column(
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight:
                          MediaQuery.of(context).size.height * 0.38,
                    ),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: _buildPlayerArea(initialized, textPrimary),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      color: bg,
                      child: _buildInfo(textPrimary, textMuted, isDark),
                    ),
                  ),
                ],
              ),
      ),
      ),
    );
  }

  Widget _buildPlayerArea(bool initialized, Color textPrimary) {
    final c = _videoPlayerController;
    if (_errorMessage != null && !_isPlayerInitializing) {
      return _buildPlaceholderBox(child: _buildErrorCard());
    }

  // S2 (WebView): area video diisi halaman embed Abyss. Kontrol
  // native (play/pause/seek/kecepatan/PiP) tidak ada di sini —
  // semuanya dari dalam player Abyss; yang tersisa hanya tombol
  // back (saat fullscreen) + tombol fullscreen Flutter.
    if (_server == _Server.s2) {
      if (_isPlayerInitializing || _webViewController == null) {
        return _buildPlaceholderBox(child: _buildLoadingColumn());
      }
      return Container(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            WebViewWidget(controller: _webViewController!),
            if (_isFullscreen)
              Positioned(
                top: 12,
                left: 12,
                child: _buildPlayerBackButton(),
              ),
            Positioned(
              right: 12,
              bottom: 12,
              child: _buildPlayerFullscreenButton(),
            ),
          ],
        ),
      );
    }

    if (initialized && !_isPlayerInitializing && c != null) {
      final qualities = _streams.map((s) => s.displayQuality).toList();
      return Container(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: c.value.aspectRatio > 0
                    ? c.value.aspectRatio
                    : 16 / 9,
                child: VideoPlayer(c),
              ),
            ),
      // Indikator buffering ala pemutar anime biasa
      // (_buildVideoPlayerBox + _buildBufferingIndicator di
      // anime_episode_player.dart): tampil independen dari kontrol,
      // jadi saat kontrol otomatis sembunyi setelah 3,5 dtk layar
      // tidak jadi hitam polos tanpa penjelasan. Listener controller
      // yang sudah ada memanggil setState tiap update, jadi ini murni
      // tampilan, tanpa mengubah logika playback apa pun. Syarat
      // isPlaying mengikuti deteksi cerdas anime (isBuffering &&
      // isPlaying): saat pause, widget kontrol bersama sudah
      // menampilkan spinnernya sendiri, jadi pembatasan ini mencegah
      // dua spinner menumpuk di tengah. Saat kontrol terlihat,
      // indikator digeser ke atas (Alignment 0, -0.42, sama seperti
      // anime) supaya tidak menutupi tombol play/pause putih 54px di
      // tengah kontrol.
            if (c.value.isBuffering && c.value.isPlaying)
              IgnorePointer(
                child: Align(
                  alignment: _controlsVisible
                      ? const Alignment(0, -0.42)
                      : Alignment.center,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 42,
                        height: 42,
                        child: CircularProgressIndicator(
                          strokeWidth: 3.5,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Memuat video…',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (!PipService.instance.isInPip.value)
              AnimePlayerCustomControls(
                player: c,
                title: _detail?.title ?? widget.episodeTitle,
                episodeLabel: _selectedQuality.isNotEmpty
                    ? _selectedQuality
                    : 'Hentai',
                qualities: qualities,
                selectedQuality: _selectedQuality,
                onSelectQuality: _changeQuality,
                playbackSpeed: _playbackSpeed,
                onSpeedChange: (speed) {
                  setState(() => _playbackSpeed = speed);
                  _videoPlayerController?.setPlaybackSpeed(speed);
                },
                onControlsVisibilityChanged: (visible) {
                  if (mounted && _controlsVisible != visible) {
                    setState(() => _controlsVisible = visible);
                  }
                },
                onPip: () => PipService.instance.enterPip(),
                onBack: () {
                  if (_isFullscreen) {
                    _exitFullscreen();
                  } else {
                    Navigator.of(context).pop();
                  }
                },
                isFullScreen: _isFullscreen,
                onToggleFullScreen: _toggleFullscreen,
        // Hentai: double-tap SELALU skip (kiri −10 dtk, kanan
        // +10 dtk) — zona tengah TIDAK toggle fullscreen
        // (keluhan 2026-12-11: skip malah keluar fullscreen).
        // Fullscreen hanya lewat tombol fullscreen / back.
                enableDoubleTapCenterFullscreen: false,
                onPreviousEpisode: _prevEpisodeKey() != null
                    ? () {
                        final k = _prevEpisodeKey()!;
                        _playEpisode(k, _titleFor(k));
                      }
                    : null,
                onNextEpisode: _nextEpisodeKey() != null
                    ? () {
                        final k = _nextEpisodeKey()!;
                        _playEpisode(k, _titleFor(k));
                      }
                    : null,
                hasPreviousEpisode: _prevEpisodeKey() != null,
                hasNextEpisode: _nextEpisodeKey() != null,
              ),
          ],
        ),
      );
    }

  // Loading: kotak placeholder ala anime (_buildPlaceholderVideoBox di
  // anime_episode_player.dart) — poster episode/series yang diredupkan
  // sebagai latar + spinner + tombol back, bukan layar hitam polos.
  // Spinner 42px + teks "Memuat video…" sama seperti indikator
  // buffering di atas, supaya transisi loading → buffering pertama
  // tidak terasa patah.
    return _buildPlaceholderBox(child: _buildLoadingColumn());
  }

 /// Kolom loading placeholder (spinner 42px + teks status).
  Widget _buildLoadingColumn() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 42,
          height: 42,
          child: CircularProgressIndicator(
            strokeWidth: 3.5,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Memuat video…',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

 /// Tombol fullscreen bulat di atas area video (mode S2), sama gaya
 /// dengan tombol back placeholder.
  Widget _buildPlayerFullscreenButton() {
    return BouncyTap(
      onTap: _toggleFullscreen,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.darkSurfaceRaised80,
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.20),
          ),
        ),
        child: Center(
          child: Icon(
            _isFullscreen
                ? CupertinoIcons.fullscreen_exit
                : CupertinoIcons.fullscreen,
            color: Colors.white,
            size: 20,
          ),
        ),
      ),
    );
  }

 /// Kotak placeholder video ala anime (_buildPlaceholderVideoBox):
 /// poster diredupkan sebagai latar + konten di tengah + tombol back
 /// kiri atas. Dipakai bersama oleh keadaan loading dan error supaya
 /// keduanya tidak pernah jadi layar hitam polos. Rasio 16:9 + batas
 /// tinggi diatur pemanggil (build), mengikuti pemutar anime biasa.
  Widget _buildPlaceholderBox({required Widget child}) {
    final poster = _detail?.poster ?? widget.posterUrl;
    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (poster.isNotEmpty)
            CachedNetworkImage(
              imageUrl: poster,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => const SizedBox.shrink(),
            ),
          Container(color: Colors.black.withValues(alpha: 0.55)),
          Center(child: child),
          Positioned(
            top: 12,
            left: 12,
            child: _buildPlayerBackButton(),
          ),
        ],
      ),
    );
  }

 /// Coba lagi dari kartu error: ulangi stream yang SAMA — kualitas +
 /// server + posisi dipertahankan. JANGAN muat ulang penuh: _loadAndPlay
 /// me-reset kualitas ke terendah (480p) + server ke S1, dan itu
 /// penyebab keluhan "selalu aja dialihin ke 480" (audit 2026-12-11:
 /// satu-satunya jalur reset kualitas adalah _loadAndPlay — dipanggil
 /// tombol Coba Lagi dan saat layar episode baru dibuat; _changeQuality
 /// / _changeServer sudah mempertahankan kualitas). Hanya bila stream
 /// belum pernah dimuat sama sekali (detail/stream kosong) muat ulang
 /// penuh.
  void _retryCurrent() {
    if (_streams.isNotEmpty && _selectedQuality.isNotEmpty) {
      final pos = _currentNativePosition();
      _startStream(
        _selectedQuality,
        server: _server,
        seekToPos: (pos != null && pos > Duration.zero) ? pos : null,
        autoPlay: true,
      );
    } else {
      _loadAndPlay();
    }
  }

 /// Kartu error ala placeholder anime: kartu gelap radius 20 + ikon
 /// peringatan merah + pesan + tombol coba lagi. Tombol memakai
 /// _retryCurrent (ulang stream yang sama, kualitas + server
 /// dipertahankan); bukan _loadAndPlay (me-reset ke 480p + S1).
  Widget _buildErrorCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.darkSurfaceRaised98,
        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.6),
            blurRadius: 8,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            CupertinoIcons.exclamationmark_triangle_fill,
            color: AppColors.error,
            size: 28,
          ),
          const SizedBox(height: 8),
          Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          BubbleActionPill(
            label: 'Coba Lagi',
            expanded: false,
            height: AppMetrics.compactHeight,
            background: AppColors.error,
            foreground: Colors.white,
            onTap: () {
              _retryCurrent();
            },
          ),
        ],
      ),
    );
  }

 /// Tombol back bulat di atas kotak placeholder (loading/error),
 /// sama seperti tombol back di placeholder anime. Saat fullscreen,
 /// keluar dari fullscreen dulu seperti onBack di kontrol.
  Widget _buildPlayerBackButton() {
    return BouncyTap(
      onTap: () {
        if (_isFullscreen) {
          _exitFullscreen();
        } else {
          Navigator.of(context).pop();
        }
      },
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.darkSurfaceRaised80,
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.20),
          ),
        ),
        child: const Center(
          child: Icon(
            CupertinoIcons.back,
            color: Colors.white,
            size: 20,
          ),
        ),
      ),
    );
  }

  String? _prevEpisodeKey() {
    final list = _episodeList;
    final idx = list.indexWhere((e) => e.episodeKey == _currentSlug);
    if (idx > 0) return list[idx - 1].episodeKey;
    return null;
  }

  String? _nextEpisodeKey() {
    final list = _episodeList;
    final idx = list.indexWhere((e) => e.episodeKey == _currentSlug);
    if (idx >= 0 && idx < list.length - 1) return list[idx + 1].episodeKey;
    return null;
  }

  String _titleFor(String key) {
    final list = _episodeList;
    final ep = list.where((e) => e.episodeKey == key).toList();
    return ep.isNotEmpty ? ep.first.title : '';
  }

 /// Judul hero ala pemutar anime biasa (_buildHeroTitleSection):
 /// nama series besar + "Episode N" di bawahnya. Judul memakai
 /// seriesTitle bila sudah dimuat, kalau belum judul episode dari
 /// argumen navigasi — jadi judul tampil sejak halaman dibuka, tidak
 /// menunggu stream selesai di-resolve.
  Widget _buildHeroTitleSection(Color textPrimary, Color textMuted) {
    final d = _detail;
    final title = (d != null && d.seriesTitle.isNotEmpty)
        ? d.seriesTitle
        : (d != null && d.title.isNotEmpty
              ? d.title
              : widget.episodeTitle);
    final epNum = _displayEpisodeNumber;
    final subtitle = epNum.isNotEmpty
        ? (epNum == 'Batch' ? 'Batch' : 'Episode $epNum')
        : [
            if (d != null && d.type.isNotEmpty) d.type,
            if (d != null && d.sub.isNotEmpty) d.sub,
            if (d != null && d.releasedDate.isNotEmpty) d.releasedDate,
          ].join(' • ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.isNotEmpty ? title : 'Episode',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              height: 1.3,
              color: textPrimary,
            ),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.2,
                color: textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

 /// Bar aksi atas ala pemutar anime biasa (_buildTopActionBar):
 /// Row 1 pill Ganti Resolusi (badge = kualitas aktif, disembunyikan
 /// saat S2 karena kualitas diatur di dalam player) + pill Ganti
 /// Server (badge = S1/S2 netral); Row 2 pill Ep Sebelumnya /
 /// Ep Selanjutnya; header "Daftar Episode" + strip chip episode.
 /// Strip menampilkan spinner sendiri saat daftar belum dimuat — sama
 /// seperti screenshot acuan (spinner di bawah header Daftar Episode).
  Widget _buildTopActionBar(
    Color textPrimary,
    Color textMuted,
    bool isDark,
  ) {
    final episodes = _episodeList;
    final hasStreams = _streams.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
     // Row 1: [ 720p Ganti Resolusi ]  [ S1 Ganti Server ]
     // Pill resolusi DISEMBUNYIKAN saat S2 (WebView): kualitas
     // diatur dari menu di dalam player Abyss.
          Row(
            children: [
              if (_server != _Server.s2) ...[
                Expanded(
                  child: BubbleActionPill(
                    badge: _selectedQuality.isNotEmpty
                        ? _selectedQuality
                        : null,
                    label: 'Ganti Resolusi',
                    enabled: hasStreams,
                    onTap: hasStreams
                        ? () => _showQualityPickerSheet(context)
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: BubbleActionPill(
                  badge: _server.code,
                  label: 'Ganti Server',
                  enabled: hasStreams,
                  onTap: hasStreams
                      ? () => _showServerPickerSheet(context)
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
     // Row 2: Ep Sebelumnya / Ep Selanjutnya
          Row(
            children: [
              Expanded(
                child: BubbleActionPill(
                  icon: CupertinoIcons.backward_end_fill,
                  label: 'Ep Sebelumnya',
                  enabled: _prevEpisodeKey() != null,
                  onTap: () {
                    final k = _prevEpisodeKey();
                    if (k != null) _playEpisode(k, _titleFor(k));
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BubbleActionPill(
                  label: 'Ep Selanjutnya',
                  trailingIcon: CupertinoIcons.forward_end_fill,
                  enabled: _nextEpisodeKey() != null,
                  onTap: () {
                    final k = _nextEpisodeKey();
                    if (k != null) _playEpisode(k, _titleFor(k));
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
     // Header "Daftar Episode"
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    CupertinoIcons.square_stack_3d_up_fill,
                    size: 16,
                    color: textPrimary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Daftar Episode',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  if (episodes.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Text(
                      '(${episodes.length})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: textMuted,
                      ),
                    ),
                  ],
                ],
              ),
              if (episodes.isNotEmpty)
                BubbleActionPill(
                  label: 'Lihat Semua',
                  trailingIcon: CupertinoIcons.chevron_down,
                  expanded: false,
                  height: AppMetrics.compactHeight - 4,
                  onTap: () => _showEpisodePickerSheet(
                    context,
                    episodes,
                    isDark,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
     // Strip episode horizontal (ala anime) — spinner sendiri saat
     // daftar belum dimuat; satu chip aktif bila daftar kosong.
          SizedBox(
            height: AppMetrics.compactHeight,
            child: _isLoading && episodes.isEmpty
                ? const Center(
                    child: CupertinoActivityIndicator(radius: 10),
                  )
                : episodes.isEmpty
                    ? ListView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        children: [
                          if (_displayEpisodeNumber.isNotEmpty)
                            BubbleActionPill(
                              label: _displayEpisodeNumber,
                              expanded: false,
                              height: AppMetrics.compactHeight,
                              isActive: true,
                              onTap: null,
                            ),
                        ],
                      )
                    : ListView.separated(
                        controller: _episodeStripController,
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: episodes.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final ep = episodes[i];
                          final active = ep.episodeKey == _currentSlug;
                          return BubbleActionPill(
                            label: ep.numberLabel,
                            expanded: false,
                            height: AppMetrics.compactHeight,
                            isActive: active,
                            onTap: active
                                ? null
                                : () => _playEpisode(ep.episodeKey, ep.title),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

 /// Isi halaman di bawah video. Dirender segera sejak halaman dibuka —
 /// TIDAK pernah disembunyikan di balik satu spinner halaman penuh.
 /// Tiap seksi punya keadaan loadingnya sendiri (judul dari argumen,
 /// pill resolusi/server nonaktif sampai stream ada, strip episode
 /// dengan spinner sendiri, genre/sinopsis muncul saat detail tiba).
 /// Seksi Komentar sengaja TIDAK ada: backend tidak punya endpoint
 /// komentar untuk Hentai (`/api/yurinime/comments` 404; komentar anime
 /// memakai endpoint ylnime `ylnimeEpisodeComments` yang terikat kunci
 /// episode ylnime dan tidak bisa dipakai untuk episode Hentai).
 /// Membangun backend komentar baru butuh perintah Raihan.
  Widget _buildInfo(Color textPrimary, Color textMuted, bool isDark) {
    final d = _detail;
  // Scroll halus saat S2 aktif (10122): anak ListView biasa TIDAK
  // dibungkus RepaintBoundary otomatis (tidak seperti builder) —
  // tanpa boundary, SELURUH isi daftar di-raster ulang tiap frame
  // scroll, dan itu terasa saat CPU sudah sibuk oleh WebView (video +
  // JS/iklan Abyss). Tiap seksi dibungkus boundary supaya saat scroll
  // Flutter hanya menggeser hasil raster yang tersimpan.
    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 40),
      children: [
        RepaintBoundary(child: _buildHeroTitleSection(textPrimary, textMuted)),
        RepaintBoundary(child: _buildTopActionBar(textPrimary, textMuted, isDark)),
        if (d != null && d.genres.isNotEmpty) ...[
          RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: d.genres
                    .map(
                      (g) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                        ),
                        child: Text(
                          g.name,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        ],
        if (d?.adultWarning.isNotEmpty ?? false) ...[
          RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                ),
                child: Text(
                  d!.adultWarning,
                  style: TextStyle(fontSize: 12, height: 1.5, color: textMuted),
                ),
              ),
            ),
          ),
        ],
        if (d?.synopsis.isNotEmpty ?? false) ...[
          RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: Text(
                'Sinopsis',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: textPrimary,
                ),
              ),
            ),
          ),
          RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                d!.synopsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.8)
                      : AppColors.darkDivider,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
