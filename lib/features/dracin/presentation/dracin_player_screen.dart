import 'dart:async';
import '../../../core/theme/app_metrics.dart';
import '../../../core/constants/app_colors.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../../../core/player/moko_player_backend.dart';
import '../../../core/player/moko_player_buttons.dart';
import '../../../core/services/pip_service.dart';
import '../data/dracin_history_service.dart';
import '../data/dracin_repository.dart';
import '../data/models/dracin_model.dart';

/// Player Drama gaya feed vertikal seperti TikTok.
/// Satu episode satu layar penuh: geser ke atas episode berikutnya,
/// geser ke bawah episode sebelumnya. Episode selesai otomatis
/// menggeser sendiri ke episode berikutnya dengan animasi yang sama.
/// Hanya episode yang sedang tampil yang memutar dan bersuara,
/// episode tetangga dimuat awal dalam keadaan jeda.
class DracinPlayerScreen extends StatefulWidget {
  final String slug;
  final String provider;
  final String bookId;
  final int initialEpisode;
  final int resumeSeconds;
  final String title;
  final String poster;
  final int totalEpisodes;
  final List<DracinEpisodeRefModel> episodes;

  const DracinPlayerScreen({
    super.key,
    required this.slug,
    this.provider = '',
    this.bookId = '',
    required this.initialEpisode,
    this.resumeSeconds = 0,
    this.title = '',
    this.poster = '',
    this.totalEpisodes = 0,
    this.episodes = const [],
  });

  @override
  State<DracinPlayerScreen> createState() => _DracinPlayerScreenState();
}

class _DracinPlayerScreenState extends State<DracinPlayerScreen> {
  late final List<int> _episodeNumbers;
  late final PageController _pageController;
  late int _currentIndex;
  bool _animating = false;

  @override
  void initState() {
    super.initState();
  // Layar jangan mati sendiri saat menonton Drama (dikira idle).
    PipService.instance.acquireKeepScreenOn(this);
    if (widget.episodes.isNotEmpty) {
      _episodeNumbers = widget.episodes.map((e) => e.episode).toList();
    } else if (widget.totalEpisodes > 0) {
      _episodeNumbers =
          List.generate(widget.totalEpisodes, (i) => i + 1);
    } else {
      _episodeNumbers = [widget.initialEpisode];
    }
    final found = _episodeNumbers.indexOf(widget.initialEpisode);
    _currentIndex = found >= 0 ? found : 0;
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    PipService.instance.releaseKeepScreenOn(this);
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _animateTo(int index) async {
    if (index < 0 || index >= _episodeNumbers.length || _animating) return;
    if (index == _currentIndex) return;
    _animating = true;
    try {
      await _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    } finally {
      _animating = false;
    }
  }

  void _onEpisodeCompleted(int index) {
  // Episode selesai: geser sendiri ke berikutnya. Episode terakhir
  // berhenti rapi di tempat, tidak error.
    if (index == _currentIndex && index < _episodeNumbers.length - 1) {
      _animateTo(index + 1);
    }
  }

  void _openEpisodePicker() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkSurfaceAlt : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppMetrics.cardRadius)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pilih Episode',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: GridView.builder(
                    shrinkWrap: true,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.4,
                    ),
                    itemCount: _episodeNumbers.length,
                    itemBuilder: (context, index) {
                      final ep = _episodeNumbers[index];
                      final active = index == _currentIndex;
                      return GestureDetector(
                        onTap: () {
                          Navigator.pop(sheetContext);
             // Lompat jauh tanpa animasi geser panjang.
                          _pageController.jumpToPage(index);
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.primary
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : AppColors.ink.withValues(alpha: 0.05)),
                            borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                          ),
                          child: Center(
                            child: Text(
                              '$ep',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: active
                                    ? Colors.white
                                    : (isDark
                                        ? Colors.white70
                                        : AppColors.ink87),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
cacheExtent: 400,
),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: PageView.builder(
        controller: _pageController,
        scrollDirection: Axis.vertical,
    // Tetangga atas-bawah ikut dibangun supaya geser tidak menunggu,
    // tapi halaman jauh tidak dibangun sekaligus.
        allowImplicitScrolling: true,
        itemCount: _episodeNumbers.length,
        onPageChanged: (index) {
     // Tegaskan ulang wakelock tiap pindah episode.
          PipService.instance.acquireKeepScreenOn(this);
          HapticFeedback.selectionClick();
          setState(() => _currentIndex = index);
        },
        itemBuilder: (context, index) {
          final episode = _episodeNumbers[index];
          return _EpisodePage(
            key: ValueKey('dracin-ep-$episode'),
            slug: widget.slug,
            provider: widget.provider,
            bookId: widget.bookId,
            title: widget.title,
            poster: widget.poster,
            episode: episode,
            totalEpisodes: _episodeNumbers.length,
            active: index == _currentIndex,
            resumeSeconds:
                episode == widget.initialEpisode ? widget.resumeSeconds : 0,
            hasPrev: index > 0,
            hasNext: index < _episodeNumbers.length - 1,
            onCompleted: () => _onEpisodeCompleted(index),
            onPrev: () => _animateTo(index - 1),
            onNext: () => _animateTo(index + 1),
            onPickEpisode: _openEpisodePicker,
          );
        },
      ),
    );
  }
}

class _EpisodePage extends StatefulWidget {
  final String slug;
  final String provider;
  final String bookId;
  final String title;
  final String poster;
  final int episode;
  final int totalEpisodes;
  final bool active;
  final int resumeSeconds;
  final bool hasPrev;
  final bool hasNext;
  final VoidCallback onCompleted;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onPickEpisode;

  const _EpisodePage({
    super.key,
    required this.slug,
    required this.provider,
    required this.bookId,
    required this.title,
    required this.poster,
    required this.episode,
    required this.totalEpisodes,
    required this.active,
    required this.resumeSeconds,
    required this.hasPrev,
    required this.hasNext,
    required this.onCompleted,
    required this.onPrev,
    required this.onNext,
    required this.onPickEpisode,
  });

  @override
  State<_EpisodePage> createState() => _EpisodePageState();
}

class _EpisodePageState extends State<_EpisodePage> {
  final _repo = DracinRepository.instance;

  VideoPlayerController? _controller;
  bool _loading = true;
  String? _error;
  bool _controlsVisible = true;
  Timer? _hideTimer;
  Timer? _saveTimer;
  bool _completedHandled = false;
  bool _userPaused = false;
  bool _isHolding2x = false;
  double _speedBefore2x = 1.0;
  int _lastUiSecond = -1;
  bool? _lastUiPlaying;
  bool? _lastUiBuffering;
  List<_SubtitleCue> _cues = const [];
  int _cueIndex = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_EpisodePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active && !widget.active) {
      _stop2xSpeed();
   // Keluar layar: jeda dan simpan posisi. Tidak boleh ada dua
   // episode bersuara bersamaan.
      _controller?.pause();
      _saveProgress();
      _hideTimer?.cancel();
    } else if (!oldWidget.active && widget.active) {
      _completedHandled = false;
      _userPaused = false;
      if (!_controlsVisible) setState(() => _controlsVisible = true);
      _playIfReady();
    }
  }

  @override
  void dispose() {
    _stop2xSpeed();
    _saveProgress();
    _hideTimer?.cancel();
    _saveTimer?.cancel();
    _controller?.removeListener(_onPlayerUpdate);
    mokoDisposePlayer(_controller);
    super.dispose();
  }

  void _saveProgress() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final duration = c.value.duration.inSeconds;
    if (duration <= 0) return;
  // Halaman tetangga yang baru dimuat awal dan belum ditonton
  // jangan menimpa riwayat episode yang sedang ditonton.
    if (!widget.active && c.value.position.inSeconds == 0) return;
    DracinHistoryService.instance.save(
      DracinHistoryModel(
        slug: widget.slug,
        provider: widget.provider,
        bookId: widget.bookId,
        title: widget.title,
        poster: widget.poster,
        episode: widget.episode,
        positionSeconds: c.value.position.inSeconds,
        durationSeconds: duration,
        totalEpisodes: widget.totalEpisodes,
        updatedAtMillis: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  void _startSaveTimer() {
    _saveTimer?.cancel();
    _saveTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (widget.active && (_controller?.value.isPlaying ?? false)) {
        _saveProgress();
      }
    });
  }

  Future<void> _load() async {
    try {
      final data = await _repo.getEpisode(
        widget.slug,
        widget.episode,
        provider: widget.provider,
        bookId: widget.bookId,
        title: widget.title,
      );
      if (!mounted) return;
      if (data.streamUrl.isEmpty) {
        setState(() {
          _error = 'Stream episode ${widget.episode} tidak tersedia.';
          _loading = false;
        });
        return;
      }
      final VideoPlayerController controller;
      try {
        controller = await mokoCreatePlayer(
          url: Uri.parse(data.streamUrl),
          options: VideoPlayerOptions(mixWithOthers: false),
          initTimeout: const Duration(seconds: 15),
        );
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _error = 'Gagal memutar episode ${widget.episode}: $e';
          _loading = false;
        });
        return;
      }
      controller.addListener(_onPlayerUpdate);
      if (!mounted) {
        controller.removeListener(_onPlayerUpdate);
        await mokoDisposePlayer(controller);
        return;
      }
      if (widget.resumeSeconds > 0 &&
          widget.resumeSeconds < controller.value.duration.inSeconds - 5) {
        await controller.seekTo(Duration(seconds: widget.resumeSeconds));
      }
      if (!mounted) {
        controller.removeListener(_onPlayerUpdate);
        await mokoDisposePlayer(controller);
        return;
      }
      setState(() {
        _controller = controller;
        _loading = false;
      });
      _startSaveTimer();
      if (data.subtitleUrl.isNotEmpty) {
        _loadSubtitles(data.subtitleUrl);
      } else if (data.subtitles.isNotEmpty &&
          data.subtitles.first.url.isNotEmpty) {
        _loadSubtitles(data.subtitles.first.url);
      }
      _playIfReady();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat episode ${widget.episode}: $e';
        _loading = false;
      });
    }
  }

  void _playIfReady() {
    final c = _controller;
    if (!widget.active || c == null || !c.value.isInitialized) return;
    if (_userPaused) return;
  // Episode yang sudah selesai dan digeser balik mulai dari awal.
    if (c.value.duration.inMilliseconds > 0 &&
        c.value.position >=
            c.value.duration - const Duration(milliseconds: 500)) {
      c.seekTo(Duration.zero);
    }
    c.play();
    _saveProgress();
    _scheduleHide();
  }

  void _onPlayerUpdate() {
    final c = _controller;
    if (c == null || !mounted) return;
    final value = c.value;
    if (value.hasError) {
      if (_error == null && widget.active) {
        setState(() => _error = 'Terjadi kesalahan saat memutar video.');
      }
      return;
    }
    if (!widget.active) return;
    final duration = value.duration;
    final atEnd = duration.inMilliseconds > 0 &&
        (value.isCompleted ||
            (value.position >= duration - const Duration(milliseconds: 500) &&
                !value.isPlaying) ||
            value.position >= duration - const Duration(milliseconds: 200));
    if (!_completedHandled && atEnd && !_userPaused) {
      _completedHandled = true;
      _saveProgress();
      if (widget.hasNext) {
        widget.onCompleted();
        return;
      }
   // Episode terakhir: berhenti rapi, kontrol tampil, tidak error.
      _hideTimer?.cancel();
      if (!_controlsVisible) setState(() => _controlsVisible = true);
    }
  // Rebuild hanya bila detik tampil, status putar, atau buffering
  // berubah, dan hanya halaman aktif yang mendengarkan.
    final second = value.position.inSeconds;
    if (second != _lastUiSecond ||
        value.isPlaying != _lastUiPlaying ||
        value.isBuffering != _lastUiBuffering) {
      _lastUiSecond = second;
      _lastUiPlaying = value.isPlaying;
      _lastUiBuffering = value.isBuffering;
      setState(() {});
    }
  }

  Future<void> _loadSubtitles(String url) async {
    HttpClient? client;
    try {
      final uri = Uri.tryParse(url);
      if (uri == null) return;
      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10);
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 10));
      final response =
          await request.close().timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return;
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 15));
      final cues = _parseSubtitles(text);
      if (mounted && cues.isNotEmpty) setState(() => _cues = cues);
    } catch (_) {
    } finally {
      client?.close(force: true);
    }
  }

  String get _currentSubtitle {
    final c = _controller;
    if (c == null || _cues.isEmpty) return '';
    final pos = c.value.position;
    if (_cueIndex >= _cues.length || pos < _cues[_cueIndex].start) {
      _cueIndex = 0;
    }
    while (_cueIndex < _cues.length && pos > _cues[_cueIndex].end) {
      _cueIndex++;
    }
    if (_cueIndex < _cues.length &&
        pos >= _cues[_cueIndex].start &&
        pos <= _cues[_cueIndex].end) {
      return _cues[_cueIndex].text;
    }
    return '';
  }

  void _toggleControls() {
  // Selama/sesudah tahan 2x, tap tidak boleh ikut toggle kontrol.
    if (_isHolding2x) return;
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleHide();
  }

 /// Tahan layar: kecepatan 2x selama ditahan (pola player anime).
  void _start2xSpeed() {
    final c = _controller;
    if (_isHolding2x || !widget.active || c == null) return;
    if (!c.value.isInitialized || !c.value.isPlaying) return;
    _speedBefore2x = c.value.playbackSpeed;
    _isHolding2x = true;
    _hideTimer?.cancel();
    try {
      c.setPlaybackSpeed(2.0);
    } catch (_) {}
    HapticFeedback.mediumImpact();
    if (mounted) setState(() {});
  }

 /// Lepas tahan 2x: restore speed semula terverifikasi baca balik
 /// value.playbackSpeed + retry sekali (pola _restoreSpeedAfterHold anime).
  Future<void> _stop2xSpeed() async {
    if (!_isHolding2x) return;
    _isHolding2x = false;
    final c = _controller;
    final target = _speedBefore2x;
    if (c != null) {
      var restored = false;
      for (var attempt = 0; attempt < 2 && !restored; attempt++) {
        try {
          await c.setPlaybackSpeed(target);
        } catch (_) {}
        try {
          restored = (c.value.playbackSpeed - target).abs() < 0.01;
        } catch (_) {}
        if (!restored && attempt == 0) {
          await Future.delayed(const Duration(milliseconds: 250));
        }
      }
      if (!restored) {
        debugPrint('[2x] WARNING: restore speed Drama ke ${target}x GAGAL');
      }
    }
    HapticFeedback.selectionClick();
    if (mounted) {
      setState(() {});
      if (_controlsVisible) _scheduleHide();
    }
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && widget.active && (_controller?.value.isPlaying ?? false)) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  Future<void> _togglePlay() async {
    final c = _controller;
    if (c == null) return;
    HapticFeedback.selectionClick();
    if (c.value.isPlaying) {
      _userPaused = true;
      await c.pause();
      _saveProgress();
      _hideTimer?.cancel();
      if (mounted) setState(() => _controlsVisible = true);
    } else {
      _userPaused = false;
      _completedHandled = false;
      await c.play();
      if (mounted) _scheduleHide();
    }
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final value = c?.value;
    final position = value?.position ?? Duration.zero;
    final duration = value?.duration ?? Duration.zero;
    final progress = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return GestureDetector(
      onTap: _toggleControls,
      onLongPressStart: (_) => _start2xSpeed(),
      onLongPressEnd: (_) => _stop2xSpeed(),
      onLongPressCancel: () => _stop2xSpeed(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: AppColors.darkBackground),
          if (c != null && value != null && value.isInitialized)
            Center(
              child: AspectRatio(
                aspectRatio:
                    value.aspectRatio == 0 ? 9 / 16 : value.aspectRatio,
                child: VideoPlayer(c),
              ),
            )
          else if (_loading)
            const Center(
              child:
                  CupertinoActivityIndicator(radius: 18, color: Colors.white),
            )
          else if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      CupertinoIcons.exclamationmark_triangle,
                      color: Colors.white70,
                      size: 40,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    CupertinoButton(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                      onPressed: () {
                        setState(() {
                          _loading = true;
                          _error = null;
                        });
                        _load();
                      },
                      child: const Text(
                        'Coba Lagi',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
     // Ikon jeda besar di tengah saat pengguna menjeda.
          if (_userPaused && !(value?.isPlaying ?? false))
            const Center(
              child: IgnorePointer(
                child: MokoPlayPauseButton(isPlaying: false, size: 76),
              ),
            ),
     // Kapsul indikator tahan-layar 2x.
          if (_isHolding2x)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 64,
              left: 0,
              right: 0,
              child: const Center(child: MokoPlayerSpeedCapsule()),
            ),
     // Top bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              opacity: _controlsVisible ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !_controlsVisible,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xB8000000),
                        Color(0x66000000),
                        Colors.transparent,
                      ],
                      stops: [0.0, 0.55, 1.0],
                    ),
                  ),
                  padding: EdgeInsets.only(
                    top: MediaQuery.paddingOf(context).top + 8,
                    left: 12,
                    right: 16,
                    bottom: 24,
                  ),
                  child: Row(
                    children: [
                      MokoPlayerCircleButton(
                        icon: CupertinoIcons.back,
                        tooltip: 'Kembali',
                        onTap: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title.isNotEmpty ? widget.title : 'Drama',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                shadows: [
                                  Shadow(color: AppColors.ink54, blurRadius: 8),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.totalEpisodes > 0
                                  ? 'Episode ${widget.episode} dari ${widget.totalEpisodes}'
                                  : 'Episode ${widget.episode}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ink.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Text(
                          'EP ${widget.episode}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_currentSubtitle.isNotEmpty)
            Positioned(
              left: 24,
              right: 24,
              bottom: MediaQuery.paddingOf(context).bottom + 150,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    ),
                    child: Text(
                      _currentSubtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
              ),
            ),
     // Bottom controls
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              opacity: _controlsVisible ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !_controlsVisible,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Color(0xE6000000),
                        Color(0x99000000),
                        Colors.transparent,
                      ],
                      stops: [0.0, 0.55, 1.0],
                    ),
                  ),
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    bottom: MediaQuery.paddingOf(context).bottom + 16,
                    top: 40,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (details) {
                          if (duration.inMilliseconds == 0) return;
                          final w = MediaQuery.sizeOf(context).width - 40;
                          if (w <= 0) return;
                          final ratio =
                              (details.localPosition.dx / w).clamp(0.0, 1.0);
                          _completedHandled = false;
                          c?.seekTo(Duration(
                            milliseconds:
                                (duration.inMilliseconds * ratio).round(),
                          ));
                        },
                        onHorizontalDragUpdate: (details) {
                          if (duration.inMilliseconds == 0) return;
                          final w = MediaQuery.sizeOf(context).width - 40;
                          if (w <= 0) return;
                          final ratio =
                              (details.localPosition.dx / w).clamp(0.0, 1.0);
                          _completedHandled = false;
                          c?.seekTo(Duration(
                            milliseconds:
                                (duration.inMilliseconds * ratio).round(),
                          ));
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final w = constraints.maxWidth;
                              var buffered = 0.0;
                              if (value != null &&
                                  duration.inMilliseconds > 0) {
                                for (final r in value.buffered) {
                                  final ratio = r.end.inMilliseconds /
                                      duration.inMilliseconds;
                                  if (ratio > buffered) buffered = ratio;
                                }
                              }
                              buffered = buffered.clamp(0.0, 1.0);
                              return Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: Colors.white24,
                                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                                    ),
                                  ),
                                  Container(
                                    height: 5,
                                    width: w * buffered,
                                    decoration: BoxDecoration(
                                      color: Colors.white38,
                                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                                    ),
                                  ),
                                  Container(
                                    height: 5,
                                    width: w * progress,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          AppColors.primary,
                                          AppColors.coral,
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                                    ),
                                  ),
                                  Positioned(
                                    left: (w * progress - 7).clamp(0.0, w - 14),
                                    top: -4.5,
                                    child: Container(
                                      width: 14,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white,
                                        border: Border.all(
                                          color: AppColors.primary,
                                          width: 3,
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: AppColors.ink45,
                                            blurRadius: 6,
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _fmt(position),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            '-${_fmt(duration - position)}  /  ${_fmt(duration)}',
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          MokoPlayerCircleButton(
                            icon: CupertinoIcons.square_list,
                            size: 48,
                            iconSize: 23,
                            tooltip: 'Daftar Episode',
                            onTap: widget.onPickEpisode,
                          ),
                          const Spacer(),
                          MokoPlayerCircleButton(
                            icon: CupertinoIcons.backward_end_fill,
                            size: 48,
                            iconSize: 24,
                            tooltip: 'Episode Sebelumnya',
                            enabled: widget.hasPrev,
                            onTap: widget.onPrev,
                          ),
                          const SizedBox(width: 16),
                          MokoPlayPauseButton(
                            isPlaying: value?.isPlaying ?? false,
                            playIcon: CupertinoIcons.play_fill,
                            pauseIcon: CupertinoIcons.pause_fill,
                            onTap: _togglePlay,
                          ),
                          const SizedBox(width: 16),
                          MokoPlayerCircleButton(
                            icon: CupertinoIcons.forward_end_fill,
                            size: 48,
                            iconSize: 24,
                            tooltip: 'Episode Berikutnya',
                            enabled: widget.hasNext,
                            onTap: widget.onNext,
                          ),
                          const Spacer(),
                          const SizedBox(width: 48),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubtitleCue {
  final Duration start;
  final Duration end;
  final String text;
  const _SubtitleCue(this.start, this.end, this.text);
}

Duration? _parseCueTime(String raw) {
  final parts = raw.trim().replaceAll(',', '.').split(':');
  if (parts.length < 2) return null;
  try {
    final seconds = double.parse(parts.last);
    final minutes = int.parse(parts[parts.length - 2]);
    final hours = parts.length > 2 ? int.parse(parts[parts.length - 3]) : 0;
    return Duration(
      hours: hours,
      minutes: minutes,
      milliseconds: (seconds * 1000).round(),
    );
  } catch (_) {
    return null;
  }
}

List<_SubtitleCue> _parseSubtitles(String text) {
  final cues = <_SubtitleCue>[];
  final blocks = text.replaceAll('\r\n', '\n').split(RegExp(r'\n\s*\n'));
  for (final block in blocks) {
    final lines = block.trim().split('\n');
    final timeIndex = lines.indexWhere((l) => l.contains('-->'));
    if (timeIndex < 0) continue;
    final times = lines[timeIndex].split('-->');
    if (times.length != 2) continue;
    final start = _parseCueTime(times[0]);
    final end = _parseCueTime(times[1].trim().split(' ').first);
    if (start == null || end == null) continue;
    final body = lines
        .sublist(timeIndex + 1)
        .join(' ')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .trim();
    if (body.isNotEmpty) cues.add(_SubtitleCue(start, end, body));
  }
  return cues;
}
