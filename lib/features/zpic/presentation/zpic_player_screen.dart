import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../../../core/player/moko_player_backend.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/auto_rotate_service.dart';
import '../../../core/services/pip_service.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../../shared/widgets/cinematic_fullscreen_hud.dart';
import '../../anime/presentation/widgets/anime_player_custom_controls.dart';
import '../data/models/zpic_model.dart';
import '../data/zpic_repository.dart';

class ZpicPlayerScreen extends StatefulWidget {
  final ZpicVideoModel video;

  const ZpicPlayerScreen({
    super.key,
    required this.video,
  });

  @override
  State<ZpicPlayerScreen> createState() => _ZpicPlayerScreenState();
}

class _ZpicPlayerScreenState extends State<ZpicPlayerScreen>
    with WidgetsBindingObserver, RouteAware {
  int? _lastPlayerUiSig;
  final _repo = ZpicRepository.instance;

  late ZpicVideoModel _currentVideo;
  VideoPlayerController? _videoPlayerController;

  bool _loadingDetail = false;
  bool _playerInitializing = true;
  String? _errorMessage;
  List<ZpicVideoModel> _recommendations = [];

  bool _isFullscreen = false;
  double _playbackSpeed = 1.0;
  String _selectedQuality = 'Auto';
 // Generasi player: init lama yang kalah race dibuang, tidak bersuara.
  int _playerSession = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentVideo = widget.video;
    PipService.instance.acquireKeepScreenOn(this);
    _initVideo();
    _loadRecommendations();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      PipService.routeObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
  // Tidak perlu mem-pause video hanya karena modal/sheet dibuka di atas player
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (defaultTargetPlatform == TargetPlatform.windows) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _onPausePlayer();
    }
  }

  bool get _isPortraitVideo {
    final c = _videoPlayerController;
    if (c == null || !c.value.isInitialized) return false;
    final size = c.value.size;
    return (size.height > size.width) || (c.value.aspectRatio > 0 && c.value.aspectRatio < 0.95);
  }

 /// Rasio bingkai mengikuti video asli supaya tidak ada letterbox/pillarbox di
 /// dalam frame (fallback 16:9 landscape, 9:16 potret sebelum video siap).
  double get _playerAspectRatio {
    final c = _videoPlayerController;
    if (c != null && c.value.isInitialized) {
      final ratio = c.value.aspectRatio;
      if (ratio.isFinite && ratio > 0) {
        return ratio.clamp(0.5, 2.4).toDouble();
      }
    }
    return _isPortraitVideo ? 9 / 16 : 16 / 9;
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
      _videoPlayerController?.pause();
      _syncPipState();
    } catch (_) {}
  }

  @override
  void dispose() {
    _playerSession++;
    WidgetsBinding.instance.removeObserver(this);
    try {
      PipService.routeObserver.unsubscribe(this);
    } catch (_) {}
    _onPausePlayer();
    PipService.instance.releaseKeepScreenOn(this);
    PipService.instance.unregisterActivePlayer(onPause: _onPausePlayer);
    PipService.instance.disablePipNow();
    AutoRotateService.instance.handlePlayerDisposed();
    mokoDisposePlayer(_videoPlayerController);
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

  void _toggleFullScreen() {
    if (_isFullscreen) {
      _exitFullscreen();
    } else {
      _enterFullscreen();
    }
  }

  void _enterPip() {
    PipService.instance.enterPip();
  }

  Future<void> _loadRecommendations() async {
    try {
      final list = await _repo.getHome(page: 1);
      if (mounted) {
        setState(() {
          _recommendations = list
              .where((v) => v.url != _currentVideo.url && v.videoId != _currentVideo.videoId)
              .take(10)
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _initVideo({
    String? overrideUrl,
    Duration? seekToPos,
    bool forceRefresh = false,
  }) async {
    if (!mounted) return;
    final session = ++_playerSession;
    bool isStale() => !mounted || session != _playerSession;
    PipService.instance.acquireKeepScreenOn(this);
    setState(() {
      _playerInitializing = true;
      _errorMessage = null;
    });

  // Link CDN zPic bisa kadaluarsa / ditolak (403), jadi "Coba Lagi" harus
  // memaksa ambil ulang detail dari backend, bukan memakai URL lama.
    String? streamUrl = overrideUrl ??
        (forceRefresh ? null : _currentVideo.resolvedStreamUrl);

    if (streamUrl == null || streamUrl.isEmpty) {
      setState(() => _loadingDetail = true);
      try {
        final detail = await _repo.getDetailOrThrow(_currentVideo.videoId);
        if (isStale()) return;
        _currentVideo = detail;
        streamUrl = detail.resolvedStreamUrl;
      } catch (e) {
        if (!isStale()) {
          setState(() {
            _playerInitializing = false;
            _errorMessage =
                'Gagal memuat video dari backend zPic.\n${_describeError(e)}';
          });
        }
        return;
      } finally {
        if (!isStale()) setState(() => _loadingDetail = false);
      }
    }

    if (streamUrl == null || streamUrl.isEmpty) {
      if (!isStale()) {
        setState(() {
          _playerInitializing = false;
          _errorMessage = 'URL video stream tidak ditemukan dari backend zPic.';
        });
      }
      return;
    }

    try {
      final oldVp = _videoPlayerController;
      _videoPlayerController = null;
      await mokoDisposePlayer(oldVp);
      if (isStale()) return;

      final controller = await mokoCreatePlayer(
        url: Uri.parse(streamUrl),
        httpHeaders: const {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          'Accept': '*/*',
          'Connection': 'keep-alive',
        },
        options: VideoPlayerOptions(mixWithOthers: false),
        initTimeout: const Duration(seconds: 12),
      );

      if (isStale()) {
        await mokoDisposePlayer(controller);
        return;
      }

      if (_playbackSpeed != 1.0) {
        try {
          await controller.setPlaybackSpeed(_playbackSpeed);
        } catch (_) {}
      }

      if (seekToPos != null && seekToPos > Duration.zero) {
        try {
          await controller.seekTo(seekToPos);
        } catch (_) {}
      }
      if (isStale()) {
        await mokoDisposePlayer(controller);
        return;
      }

      PipService.instance.registerActivePlayer(onPause: _onPausePlayer);

      await controller.play();

      if (isStale()) {
        await mokoDisposePlayer(controller);
        return;
      }

      _lastPlayerUiSig = null;
      controller.addListener(() {
        if (!mounted || session != _playerSession) return;
    // Ringan: jangan rebuild seluruh layar tiap tick posisi.
    // Kontrol punya listener sendiri yang sudah ter-throttle;
    // layar hanya perlu rebuild saat status putar/buffering/
    // inisialisasi berubah.
        final v = controller.value;
        final sig = Object.hash(v.isPlaying, v.isBuffering, v.isInitialized,
            v.hasError, v.size.width, v.size.height,);
        if (sig == _lastPlayerUiSig) return;
        _lastPlayerUiSig = sig;
        _syncPipState();
        setState(() {});
      });
      _syncPipState();

      setState(() {
        _videoPlayerController = controller;
        _playerInitializing = false;
      });
    } catch (e) {
      if (!isStale()) {
        setState(() {
          _playerInitializing = false;
          _errorMessage =
              'Gagal memutar video dari CDN zPic.\n${_describeError(e)}';
        });
      }
    }
  }

 /// Terjemahkan error teknis jadi pesan yang bisa ditindaklanjuti pengguna.
  String _describeError(Object error) {
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    final lower = raw.toLowerCase();
    if (lower.contains('403') || lower.contains('forbidden')) {
      return 'Link video ditolak server sumber (403 Forbidden).';
    }
    if (lower.contains('404')) {
      return 'Video tidak tersedia di server sumber (404).';
    }
    if (lower.contains('timeout') || lower.contains('timed out')) {
      return 'Koneksi ke server video timeout, coba lagi.';
    }
    if (lower.contains('socket') || lower.contains('connection')) {
      return 'Tidak bisa terhubung ke server video.';
    }
    if (lower.contains('format') || lower.contains('codec')) {
      return 'Format video tidak didukung pemutar.';
    }
    return raw.isEmpty ? 'Terjadi kesalahan tidak diketahui.' : raw;
  }

  Future<void> _playRandomVideo() async {
    HapticFeedback.mediumImpact();
    setState(() => _loadingDetail = true);
    try {
      final video = await _repo.getRandom();
      if (video != null && mounted) {
        setState(() {
          _currentVideo = video;
          _loadingDetail = false;
        });
        _initVideo();
        _loadRecommendations();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Gagal mendapatkan video acak.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  double _lastVolume = 1.0;

  void _togglePlayPause() {
    final c = _videoPlayerController;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      c.pause();
    } else {
      c.play();
    }
    _syncPipState();
  }

  void _seekRelative(int seconds) {
    final c = _videoPlayerController;
    if (c == null || !c.value.isInitialized) return;
    final current = c.value.position;
    final total = c.value.duration;
    var target = current + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (total > Duration.zero && target > total) target = total;
    c.seekTo(target);
  }

  void _changeVolume(double delta) {
    final c = _videoPlayerController;
    if (c == null || !c.value.isInitialized) return;
    final current = c.value.volume;
    final next = (current + delta).clamp(0.0, 1.0);
    c.setVolume(next);
    if (next > 0) _lastVolume = next;
  }

  void _toggleMute() {
    final c = _videoPlayerController;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.volume > 0.0) {
      _lastVolume = c.value.volume;
      c.setVolume(0.0);
    } else {
      c.setVolume(_lastVolume > 0 ? _lastVolume : 1.0);
    }
  }

  void _selectVideo(ZpicVideoModel video) {
    HapticFeedback.selectionClick();
    setState(() {
      _currentVideo = video;
      _playerInitializing = true;
      _errorMessage = null;
    });
    _initVideo();
    _loadRecommendations();
  }

  Widget _buildIosActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
    required bool isDark,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
              border: Border.all(
                color: isDark ? AppColors.iosHairlineDark : AppColors.iosHairlineLight,
                width: 1.0,
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: isDark ? AppColors.iosTextPrimaryDark : AppColors.iosTextPrimaryLight,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: PipService.instance.isInPip,
      builder: (context, inPip, child) {
        if (inPip) {
          return Scaffold(
            backgroundColor: AppColors.darkBackground,
            body: Center(
              child: _videoPlayerController != null && _videoPlayerController!.value.isInitialized
                  ? AspectRatio(
                      aspectRatio: _videoPlayerController!.value.aspectRatio > 0
                          ? _videoPlayerController!.value.aspectRatio
                          : 16 / 9,
                      child: VideoPlayer(_videoPlayerController!),
                    )
                  : const SizedBox.shrink(),
            ),
          );
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
        final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
        final textMuted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

        final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;
        final isFullscreenActive = isLandscape || _isFullscreen;

        final Widget bodyWidget = isFullscreenActive
            ? Scaffold(
                backgroundColor: AppColors.darkBackground,
                body: PopScope(
                  canPop: false,
                  onPopInvokedWithResult: (didPop, result) async {
                    if (didPop) return;
                    await _exitFullscreen();
                  },
                  child: _buildPlayerContent(isDark),
                ),
              )
            : Scaffold(
                backgroundColor: bg,
                appBar: AppBar(
                  toolbarHeight: 62,
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  surfaceTintColor: Colors.transparent,
                  leadingWidth: 58,
                  leading: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Center(
                      child: _buildIosActionButton(
                        icon: CupertinoIcons.back,
                        onTap: () => Navigator.of(context).pop(),
                        tooltip: 'Kembali',
                        isDark: isDark,
                      ),
                    ),
                  ),
                  titleSpacing: 4,
                  title: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : AppColors.ink.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    child: Text(
                      _currentVideo.title.isNotEmpty
                          ? _currentVideo.title
                          : 'Tonton Video',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  actions: [
                    _buildIosActionButton(
                      icon: CupertinoIcons.shuffle,
                      onTap: () {
                        if (!_loadingDetail) _playRandomVideo();
                      },
                      tooltip: 'Video Acak',
                      isDark: isDark,
                    ),
                    const SizedBox(width: 10),
                  ],
                ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.isDesktop(context) ? 1200 : double.infinity,
                ),
                child: Column(
                  children: [
          // Video Player Container (rasio mengikuti video asli)
                    AspectRatio(
                      aspectRatio: _playerAspectRatio,
                      child: _buildPlayerContent(isDark),
                    ),

          // Video Details & Controls
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
         // Title & Meta
                  Text(
                    _currentVideo.title.isNotEmpty ? _currentVideo.title : 'Untitled Video',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10),

         // Tags / Meta chips (Uniform Pills)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (_currentVideo.views.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                            borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : AppColors.ink.withValues(alpha: 0.08),
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.eye, size: 12, color: textMuted),
                              const SizedBox(width: 5),
                              Text(
                                _currentVideo.views,
                                style: TextStyle(fontSize: 12, color: textMuted, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : AppColors.ink.withValues(alpha: 0.08),
                            width: 1.0,
                          ),
                        ),
                        child: Text(
                          'HD',
                          style: TextStyle(fontSize: 12, color: textMuted, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

         // Action Buttons Bubble Row (Large Pill Buttons)
                  Row(
                    children: [
                      Expanded(
                        child: BubbleButton(
                          label: 'Video Acak',
                          icon: CupertinoIcons.shuffle,
                          variant: BubbleButtonVariant.secondary,
                          expanded: true,
                          onPressed: _loadingDetail ? null : _playRandomVideo,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: BubbleButton(
                          label: 'Muat Ulang',
                          icon: CupertinoIcons.arrow_clockwise,
                          variant: BubbleButtonVariant.primary,
                          expanded: true,
                          onPressed: () => _initVideo(forceRefresh: true),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

         // Recommendations Section Header
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Video Rekomendasi',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: textPrimary,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      if (_recommendations.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                            borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : AppColors.ink.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Text(
                            '${_recommendations.length} video',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

         // Recommendations List
                  if (_recommendations.isNotEmpty)
                    SizedBox(
                      height: 204,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _recommendations.length,
                        itemBuilder: (context, index) {
                          final item = _recommendations[index];
                          return Container(
                            width: 142,
                            margin: const EdgeInsets.only(right: 12),
                            child: _buildSmallVideoCard(item, isDark),
                          );
                        },
cacheExtent: 400,
),
                    )
                  else
                    BubbleCard(
                      child: Center(
                        child: Text(
                          'Memuat rekomendasi video...',
                          style: TextStyle(fontSize: 13, color: textMuted),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () {
              if (_isFullscreen) _exitFullscreen();
            },
            const SingleActivator(LogicalKeyboardKey.keyF): () {
              _toggleFullScreen();
            },
            const SingleActivator(LogicalKeyboardKey.space): () {
              _togglePlayPause();
            },
            const SingleActivator(LogicalKeyboardKey.keyK): () {
              _togglePlayPause();
            },
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
              _seekRelative(-10);
            },
            const SingleActivator(LogicalKeyboardKey.keyJ): () {
              _seekRelative(-10);
            },
            const SingleActivator(LogicalKeyboardKey.arrowRight): () {
              _seekRelative(10);
            },
            const SingleActivator(LogicalKeyboardKey.keyL): () {
              _seekRelative(10);
            },
            const SingleActivator(LogicalKeyboardKey.arrowUp): () {
              _changeVolume(0.1);
            },
            const SingleActivator(LogicalKeyboardKey.arrowDown): () {
              _changeVolume(-0.1);
            },
            const SingleActivator(LogicalKeyboardKey.keyM): () {
              _toggleMute();
            },
          },
          child: Focus(
            autofocus: true,
            child: bodyWidget,
          ),
        );
      },
    );
  }

  Widget _buildSmallVideoCard(ZpicVideoModel item, bool isDark) {
    return GestureDetector(
      onTap: () => _selectVideo(item),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : AppColors.ink.withValues(alpha: 0.08),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: isDark ? 0.3 : 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CachedNetworkImage(
                imageUrl: item.thumbnail,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  color: isDark ? Colors.white10 : AppColors.ink12,
                  child: const Center(
                    child: CupertinoActivityIndicator(radius: 8),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurfaceAlt,
                  child: const Icon(CupertinoIcons.play_rectangle, color: AppColors.lightTextMuted, size: 24),
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0x33000000),
                      Color(0xDD000000),
                    ],
                    stops: [0.4, 0.7, 1.0],
                  ),
                ),
              ),
              if (item.views.isNotEmpty)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    ),
                    child: Text(
                      item.views,
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerContent(bool isDark) {
    return CinematicFullscreenWrapper(
      isFullscreen: _isFullscreen,
      onToggleFullscreen: _toggleFullScreen,
      child: _buildPlayerContentInner(isDark),
    );
  }

  Widget _buildPlayerContentInner(bool isDark) {
    if (_playerInitializing || _loadingDetail) {
      return Container(
        color: AppColors.ink,
        child: const Center(
          child: CircularProgressIndicator(strokeWidth: 3.5, color: Colors.white),
        ),
      );
    }

    if (_errorMessage != null) {
      return Container(
        color: AppColors.ink,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(CupertinoIcons.exclamationmark_circle, color: AppColors.error, size: 36),
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 14),
                BubbleButton(
                  label: 'Coba Lagi',
                  icon: CupertinoIcons.arrow_clockwise,
                  onPressed: () => _initVideo(forceRefresh: true),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
   // Pill hanya bila ada sumber nyata; tanpa videoSources pill
   // disembunyikan (qualities kosong), bukan label palsu.
      final List<String> qualities = [
        for (int i = 0; i < _currentVideo.videoSources.length; i++)
          'Server ${i + 1}',
      ];
      if (qualities.isEmpty) {
        _selectedQuality = '';
      } else if (!qualities.contains(_selectedQuality)) {
        _selectedQuality = qualities.first;
      }

      return Container(
        key: ValueKey('zpic_player_'),
        color: AppColors.ink,
        child: Stack(
          fit: StackFit.expand,
          children: [
      // Video mengisi frame sesuai rasio aslinya (tanpa crop / letterbox).
            SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: _videoPlayerController!.value.size.width > 0
                      ? _videoPlayerController!.value.size.width
                      : 16,
                  height: _videoPlayerController!.value.size.height > 0
                      ? _videoPlayerController!.value.size.height
                      : 9,
                  child: VideoPlayer(_videoPlayerController!),
                ),
              ),
            ),
            if (!PipService.instance.isInPip.value)
              AnimePlayerCustomControls(
                player: _videoPlayerController!,
                title: _currentVideo.title.isNotEmpty ? _currentVideo.title : 'zPic Video',
                episodeLabel: _selectedQuality,
                qualities: qualities,
                selectedQuality: _selectedQuality,
                onSelectQuality: (q) {
                  final idx = qualities.indexOf(q);
                  if (idx >= 0 && idx < _currentVideo.videoSources.length) {
                    setState(() => _selectedQuality = q);
                    final pos = _videoPlayerController?.value.position;
                    _initVideo(
                      overrideUrl: _currentVideo.videoSources[idx].url,
                      seekToPos: pos,
                    );
                  }
                },
                playbackSpeed: _playbackSpeed,
                onSpeedChange: (speed) {
                  setState(() => _playbackSpeed = speed);
                  _videoPlayerController?.setPlaybackSpeed(speed);
                },
                onPip: _enterPip,
                onBack: () {
                  if (_isFullscreen) {
                    _exitFullscreen();
                  } else {
                    Navigator.maybePop(context);
                  }
                },
                isFullScreen: _isFullscreen,
                onToggleFullScreen: _toggleFullScreen,
              ),
          ],
        ),
      );
    }

    return Container(
      color: AppColors.ink,
      child: const Center(
        child: CircularProgressIndicator(strokeWidth: 3.5, color: Colors.white),
      ),
    );
  }
}
