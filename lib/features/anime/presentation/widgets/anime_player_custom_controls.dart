import 'dart:async';
import '../../../../core/theme/app_metrics.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import '../../../../shared/widgets/cinematic_fullscreen_hud.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/player/moko_player_buttons.dart';

class AnimePlayerCustomControls extends StatefulWidget {
  final VideoPlayerController controller;
  VideoPlayerController get player => controller;
  final void Function(bool visibility)? onControlsVisibilityChanged;
  final String title;
  final String episodeLabel;
  final List<String> qualities;
  final String selectedQuality;
  final ValueChanged<String> onSelectQuality;
  final double playbackSpeed;
  final ValueChanged<double> onSpeedChange;
  final VoidCallback? onPip;
  final VoidCallback? onBack;
  final bool isFullScreen;
  final VoidCallback? onToggleFullScreen;
  /// Bila true (default), double-tap di zona tengah layar (35-65%
  /// lebar) men-toggle fullscreen; bila false, double-tap SELALU
  /// skip (kiri -10 dtk, kanan +10 dtk, belah di 50%) dan fullscreen
  /// hanya lewat tombol. Player Hentai memakai false (keluhan
  /// 2026-12-11: double-tap niatnya skip malah keluar fullscreen);
  /// player anime memakai default true (perilaku tidak berubah).
  final bool enableDoubleTapCenterFullscreen;
  final VoidCallback? onPreviousEpisode;
  final VoidCallback? onNextEpisode;
  final bool hasPreviousEpisode;
  final bool hasNextEpisode;

  AnimePlayerCustomControls({
    super.key,
    VideoPlayerController? player,
    VideoPlayerController? controller,
    this.onControlsVisibilityChanged,
    required this.title,
    required this.episodeLabel,
    required this.qualities,
    required this.selectedQuality,
    required this.onSelectQuality,
    required this.playbackSpeed,
    required this.onSpeedChange,
    this.onPip,
    this.onBack,
    this.isFullScreen = false,
    this.onToggleFullScreen,
    this.enableDoubleTapCenterFullscreen = true,
    this.onPreviousEpisode,
    this.onNextEpisode,
    this.hasPreviousEpisode = false,
    this.hasNextEpisode = false,
  }) : controller = controller ?? player!;

  @override
  State<AnimePlayerCustomControls> createState() => _AnimePlayerCustomControlsState();
}

class _AnimePlayerCustomControlsState extends State<AnimePlayerCustomControls> {
  bool _isVisible = true;
  Timer? _hideTimer;

  // Double tap skip feedback state
  bool _showLeftSkip = false;
  bool _showRightSkip = false;
  Timer? _leftSkipTimer;
  Timer? _rightSkipTimer;

  // Long press 2x state
  bool _isHolding2x = false;
  double _speedBefore2x = 1.0;
  // Refill buffer setelah lepas 2x (10122): tahan putaran sampai buffer cukup
  bool _isRefillingBuffer = false;
  // Generasi refill: dinaikkan saat refill dibatalkan (pengguna menekan
  // play/pause selama refill, player berganti, atau widget unmount)
  // supaya loop refill lama tidak memutar lagi video yang sudah
  // sengaja di-pause pengguna.
  int _refillGeneration = 0;

  // Dragging slider state
  bool _isDragging = false;
  double _dragValue = 0.0;

  late String _currentSelectedQuality;
  late double _currentPlaybackSpeed;

  @override
  void initState() {
    super.initState();
    _currentSelectedQuality = widget.selectedQuality;
    _currentPlaybackSpeed = widget.playbackSpeed;

    widget.player.addListener(_onPlayerUpdate);
    _resetHideTimer();
  }

  int _lastUiPositionMs = -1;
  bool? _lastUiPlaying;
  bool? _lastUiBuffering;
  bool? _lastUiInitialized;

  void _onPlayerUpdate() {
    if (!mounted) return;
    // Video diputar lagi dari luar kontrol ini selagi refill menahan
    // putaran (mis. tap tengah di layar player): refill dianggap
    // dibatalkan pengguna, jadi loop refill tidak boleh memutar lagi
    // sesudah pengguna kemudian menekan pause.
    if (_isRefillingBuffer && widget.player.value.isPlaying) {
      _refillGeneration++;
      _isRefillingBuffer = false;
    }
    if (_isDragging) return;
    // Jangan rebuild seluruh kontrol tiap update posisi player (bisa
    // belasan kali per detik dan terasa berat/kaku): cukup saat status
    // berubah, atau posisi maju >=250ms selagi kontrol terlihat.
    final val = widget.player.value;
    final posMs = val.position.inMilliseconds;
    final stateChanged = val.isPlaying != _lastUiPlaying ||
        val.isBuffering != _lastUiBuffering ||
        val.isInitialized != _lastUiInitialized;
    final posChanged =
        _isVisible && (posMs - _lastUiPositionMs).abs() >= 250;
    if (!stateChanged && !posChanged) return;
    _lastUiPlaying = val.isPlaying;
    _lastUiBuffering = val.isBuffering;
    _lastUiInitialized = val.isInitialized;
    _lastUiPositionMs = posMs;
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant AnimePlayerCustomControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.player != oldWidget.player) {
      oldWidget.player.removeListener(_onPlayerUpdate);
      widget.player.addListener(_onPlayerUpdate);
      // Player lama tidak boleh tertinggal di kecepatan 2x atau
      // tertahan pause refill hanya karena kontrol pindah controller.
      if (_isHolding2x) {
        _isHolding2x = false;
        try {
          unawaited(oldWidget.player.setPlaybackSpeed(_speedBefore2x));
        } catch (_) {}
      }
      if (_isRefillingBuffer) {
        _refillGeneration++;
        _isRefillingBuffer = false;
      }
    }
    if (widget.selectedQuality != oldWidget.selectedQuality) {
      _currentSelectedQuality = widget.selectedQuality;
    }
    if (widget.playbackSpeed != oldWidget.playbackSpeed) {
      _currentPlaybackSpeed = widget.playbackSpeed;
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _leftSkipTimer?.cancel();
    _rightSkipTimer?.cancel();
    widget.player.removeListener(_onPlayerUpdate);
    // Unmount selagi tahan 2x: kembalikan kecepatan player, jangan
    // tinggalkan video berjalan 2x tanpa kontrol yang melepasnya.
    if (_isHolding2x) {
      _isHolding2x = false;
      try {
        unawaited(widget.player.setPlaybackSpeed(_speedBefore2x));
      } catch (_) {}
    }
    // Unmount di tengah refill: refill yang menahan pause dibatalkan,
    // lalu putaran dilanjutkan sebisa mungkin supaya video tidak
    // nyangkut pause bila player masih hidup sesudah kontrol ini
    // dilepas (mis. ganti layout/fullscreen). Penundaan singkat memberi
    // pemilik player kesempatan pause/dispose lebih dulu bila layar
    // memang ditutup atau episode diganti; play() pada controller yang
    // sudah di-dispose tidak menghidupkan apa pun. Bila pengguna sudah
    // membatalkan refill (pause sendiri), _isRefillingBuffer sudah
    // false dan tidak ada resume paksa.
    if (_isRefillingBuffer) {
      _refillGeneration++;
      _isRefillingBuffer = false;
      final player = widget.player;
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 400), () async {
          try {
            final v = player.value;
            if (v.isInitialized && !v.isPlaying && v.position < v.duration) {
              await player.play();
            }
          } catch (_) {}
        }),
      );
    }
    super.dispose();
  }

  /// Batalkan refill buffer yang sedang berjalan atas kehendak
  /// pengguna (menekan play/pause): loop refill berhenti dan tidak
  /// memutar lagi video sesudahnya.
  void _cancelRefillBuffer() {
    if (!_isRefillingBuffer) return;
    _refillGeneration++;
    _isRefillingBuffer = false;
    if (mounted) setState(() {});
  }

  void _resetHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted && _isVisible && !_isDragging && !_isHolding2x) {
        setState(() {
          _isVisible = false;
        });
        widget.onControlsVisibilityChanged?.call(false);
      }
    });
  }

  void _toggleControls() {
    setState(() {
      _isVisible = !_isVisible;
    });
    widget.onControlsVisibilityChanged?.call(_isVisible);
    if (_isVisible) {
      _resetHideTimer();
    } else {
      _hideTimer?.cancel();
    }
  }

  void _triggerSkip({required bool isForward}) {
    HapticFeedback.lightImpact();
    final current = widget.player.value.position;
    final duration = widget.player.value.duration;

    if (isForward) {
      final target = current + const Duration(seconds: 10);
      widget.player.seekTo(target > duration ? duration : target);
      setState(() {
        _showRightSkip = true;
      });
      _rightSkipTimer?.cancel();
      _rightSkipTimer = Timer(const Duration(milliseconds: 650), () {
        if (mounted) setState(() => _showRightSkip = false);
      });
    } else {
      final target = current - const Duration(seconds: 10);
      widget.player.seekTo(target < Duration.zero ? Duration.zero : target);
      setState(() {
        _showLeftSkip = true;
      });
      _leftSkipTimer?.cancel();
      _leftSkipTimer = Timer(const Duration(milliseconds: 650), () {
        if (mounted) setState(() => _showLeftSkip = false);
      });
    }

    _resetHideTimer();
  }

  void _start2xSpeed() {
    // Tahan 2x lagi selagi refill: refill lama dibatalkan, putaran
    // dikendalikan gestur tahan yang baru.
    _cancelRefillBuffer();
    _speedBefore2x = _currentPlaybackSpeed;
    _isHolding2x = true;
    try {
      widget.player.setPlaybackSpeed(2.0);
    } catch (_) {}
    HapticFeedback.mediumImpact();
    if (mounted) setState(() {});
  }

  /// Lepas tahan-2x dengan RESTORE TERVERIFIKASI + pulihkan buffer (10122).
  /// `setPlaybackSpeed` lama dipanggil fire-and-forget + try/catch yang
  /// menelan error diam-diam: bila restore gagal, player DIAM-DIAM tetap
  /// 2x (butuh data 2x lipat di koneksi lambat -> patah-patah terus)
  /// sementara `_currentPlaybackSpeed` tetap 1.0 sehingga UI berbohong.
  /// Di sini: await, baca balik `player.value.playbackSpeed`, coba lagi
  /// sekali bila masih salah, lalu pulihkan buffer (lihat di bawah).
  Future<void> _stop2xSpeed() async {
    if (!_isHolding2x) return;
    _isHolding2x = false;
    final player = widget.player;
    final wasPlaying = player.value.isPlaying;
    final target = _speedBefore2x;
    var restored = false;
    for (var attempt = 0; attempt < 2 && !restored; attempt++) {
      try {
        await player.setPlaybackSpeed(target);
      } catch (_) {}
      try {
        restored = (player.value.playbackSpeed - target).abs() < 0.01;
      } catch (_) {}
      if (!restored && attempt == 0) {
        await Future.delayed(const Duration(milliseconds: 250));
      }
    }
    if (!restored) {
      debugPrint('[2x] WARNING: restore speed ke ${target}x GAGAL - player mungkin tetap 2x (patah-patah di koneksi lambat)');
    }
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() {});
    _resetHideTimer();
    // Pulihkan buffer: selama tahan 2x, buffer terkuras 2x lebih cepat.
    // Bila sisa buffer < 3 dtk, tahan putaran sampai >= 4 dtk terkumpul
    // (maks 10 dtk) supaya tidak langsung patah-patah saat refill.
    if (wasPlaying) {
      unawaited(_refillBufferAfter2x(player));
    }
  }

  /// Tahan putaran sejenak sampai buffer terkumpul lagi setelah lepas 2x.
  /// Menampilkan spinner "Memuat video…" (overlay widget ini), lalu
  /// lanjut memutar bila controller masih yang sama dan video belum habis.
  /// Bukan error, bukan reconnect, bukan pindah server/kualitas.
  Future<void> _refillBufferAfter2x(VideoPlayerController player) async {
    double bufferedAhead() {
      try {
        final v = player.value;
        final pos = v.position;
        var end = pos;
        for (final r in v.buffered) {
          if (r.end > end) end = r.end;
        }
        return (end - pos).inMilliseconds / 1000.0;
      } catch (_) {
        return 999; // tidak bisa dibaca -> jangan tahan
      }
    }

    if (bufferedAhead() >= 3.0) return;
    if (!mounted || widget.player != player) return;
    // Tandai refill SEBELUM pause diterapkan: tekanan play/pause
    // pengguna selama await pause() harus membatalkan refill ini,
    // bukan ditimpa play() otomatis di akhir refill.
    final generation = ++_refillGeneration;
    _isRefillingBuffer = true;
    setState(() {});
    try {
      await player.pause();
    } catch (_) {
      if (generation == _refillGeneration) {
        _isRefillingBuffer = false;
        if (mounted) setState(() {});
      }
      return;
    }
    final started = DateTime.now();
    while (mounted &&
        widget.player == player &&
        generation == _refillGeneration) {
      if (bufferedAhead() >= 4.0) break;
      if (DateTime.now().difference(started).inSeconds >= 10) break;
      await Future.delayed(const Duration(milliseconds: 300));
    }
    // Dibatalkan pengguna / player berganti / unmount: jangan putar
    // lagi. Unmount ditangani dispose() (resume sebisa mungkin),
    // pembatalan pengguna berarti pause memang kehendak pengguna.
    if (!mounted || widget.player != player || generation != _refillGeneration) {
      return;
    }
    setState(() => _isRefillingBuffer = false);
    try {
      final v = player.value;
      if (!v.isPlaying && v.position < v.duration) await player.play();
    } catch (_) {}
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  void _showQualityModal(BuildContext context) {
    _hideTimer?.cancel();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppMetrics.cardRadius)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Grab handle
                  Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 12),
                    width: 36,
                    height: 5,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : AppColors.ink26,
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                          ),
                          child: Icon(CupertinoIcons.slider_horizontal_3, color: isDark ? Colors.white : AppColors.ink, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Kualitas Video',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: isDark ? Colors.white : AppColors.darkSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Divider(height: 1, color: isDark ? AppColors.hairlineDark : AppColors.hairlineLight),
                  ...widget.qualities.map((quality) {
                    final active = (_currentSelectedQuality.isNotEmpty ? _currentSelectedQuality : widget.selectedQuality)
                            .toLowerCase()
                            .replaceAll('p', '') ==
                        quality.toLowerCase().replaceAll('p', '');
                    return InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() {
                          _currentSelectedQuality = quality;
                        });
                        widget.onSelectQuality(quality);
                        if (widget.isFullScreen) {
                          SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                quality,
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                  color: active ? (isDark ? Colors.white : AppColors.ink) : (isDark ? Colors.white : AppColors.darkSurface),
                                ),
                              ),
                            ),
                            if (active)
                              Icon(CupertinoIcons.checkmark_alt, color: isDark ? Colors.white : AppColors.ink, size: 20),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        );
      },
    ).then((_) {
      if (widget.isFullScreen) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      }
      _resetHideTimer();
    });
  }

  void _showSpeedModal(BuildContext context) {
    _hideTimer?.cancel();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppMetrics.cardRadius)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 12),
                    width: 36,
                    height: 5,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : AppColors.ink26,
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                          ),
                          child: Icon(CupertinoIcons.speedometer, color: isDark ? Colors.white : AppColors.ink, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Kecepatan Pemutaran',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: isDark ? Colors.white : AppColors.darkSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Divider(height: 1, color: isDark ? AppColors.hairlineDark : AppColors.hairlineLight),
                  ...speeds.map((s) {
                    final active = (_currentPlaybackSpeed - s).abs() < 0.05;
                    return InkWell(
                      onTap: () async {
                        Navigator.pop(ctx);
                        setState(() {
                          _currentPlaybackSpeed = s;
                        });
                        try {
                          await widget.player.setPlaybackSpeed(s);
                        } catch (e) {
                          debugPrint('[Speed] player.setPlaybackSpeed failed: $e');
                        }
                        widget.onSpeedChange(s);
                        if (widget.isFullScreen) {
                          SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                s == 1.0 ? '1.0x (Normal)' : '${s}x',
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                  color: active ? (isDark ? Colors.white : AppColors.ink) : (isDark ? Colors.white : AppColors.darkSurface),
                                ),
                              ),
                            ),
                            if (active)
                              Icon(CupertinoIcons.checkmark_alt, color: isDark ? Colors.white : AppColors.ink, size: 20),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        );
      },
    ).then((_) {
      if (widget.isFullScreen) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      }
      _resetHideTimer();
    });
  }

  @override
  Widget build(BuildContext context) {
    final val = widget.player.value;
    final isInitialized = val.isInitialized;
    final isPlaying = val.isPlaying;
    final isBuffering = val.isBuffering;
    final position = _isDragging
        ? Duration(milliseconds: _dragValue.toInt())
        : val.position;
    final duration = val.duration;
    final isFullScreen = widget.isFullScreen;

    double maxBufferedMs = 0.0;
    if (val.buffered.isNotEmpty) {
      for (final range in val.buffered) {
        final endMs = range.end.inMilliseconds.toDouble();
        if (endMs > maxBufferedMs) {
          maxBufferedMs = endMs;
        }
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleControls,
          onDoubleTapDown: (details) {
            final x = details.localPosition.dx;
            if (widget.enableDoubleTapCenterFullscreen &&
                x >= screenWidth * 0.35 &&
                x <= screenWidth * 0.65) {
              if (widget.onToggleFullScreen != null) {
                HapticFeedback.selectionClick();
                widget.onToggleFullScreen?.call();
                _resetHideTimer();
                return;
              }
            }
            if (x < screenWidth / 2) {
              _triggerSkip(isForward: false);
            } else {
              _triggerSkip(isForward: true);
            }
          },
          onLongPressStart: (_) => _start2xSpeed(),
          onLongPressEnd: (_) => _stop2xSpeed(),
          onLongPressCancel: () => _stop2xSpeed(),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. 2X SPEED FLOATING CAPSULE (Top Center)
              if (_isHolding2x)
                Positioned(
                  top: 14,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: const MokoPlayerSpeedCapsule(
                      label: '2X Kecepatan',
                    ),
                  ),
                ),

              // 1b. REFILL BUFFER SETELAH LEPAS 2X (tahan putaran sampai
              // buffer >= 4 dtk; spinner "Memuat video…", bukan error)
              if (_isRefillingBuffer)
                Positioned.fill(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.ink.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                      ),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Memuat video…',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // 2. DOUBLE TAP SKIP RIPPLE INDICATORS
              if (_showLeftSkip)
                Positioned(
                  left: 36,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.ink.withValues(alpha: 0.70),
                        border: Border.all(color: Colors.white24, width: 1),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.ink45,
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(CupertinoIcons.gobackward_10, color: Colors.white, size: 28),
                          const SizedBox(height: 2),
                          Text(
                            '-10s',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              if (_showRightSkip)
                Positioned(
                  right: 36,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.ink.withValues(alpha: 0.70),
                        border: Border.all(color: Colors.white24, width: 1),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.ink45,
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(CupertinoIcons.goforward_10, color: Colors.white, size: 28),
                          const SizedBox(height: 2),
                          Text(
                            '+10s',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // 3. BUFFERING INDICATOR
              if (isBuffering && !isPlaying)
                const Center(
                  child: CupertinoActivityIndicator(radius: 16, color: Colors.white),
                ),

              // 4. MAIN CONTROLS OVERLAY (Smooth Fade)
              IgnorePointer(
                ignoring: !_isVisible,
                child: AnimatedOpacity(
                  opacity: _isVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 240),
                  child: MokoPlayerControlGradient(
                    child: SafeArea(
                      bottom: isFullScreen,
                      top: isFullScreen,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // â”€â”€â”€ TOP BAR â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 12, 0),
                            child: Row(
                              children: [
                                // Back button
                                MokoPlayerCircleButton(
                                  icon: CupertinoIcons.chevron_back,
                                  tooltip: 'Kembali',
                                  onTap: () {
                                    if (isFullScreen) {
                                      widget.onToggleFullScreen?.call();
                                    } else {
                                      widget.onBack?.call();
                                    }
                                  },
                                ),
                                const SizedBox(width: 8),

                                // Title & Episode
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        widget.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                          letterSpacing: -0.3,
                                          shadows: const [
                                            Shadow(
                                              color: AppColors.ink54,
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        widget.episodeLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),

                                // Resolution Button
                                if (widget.qualities.isNotEmpty)
                                  MokoPlayerPillButton(
                                    icon: CupertinoIcons.slider_horizontal_3,
                                    label: _currentSelectedQuality.isNotEmpty
                                        ? _currentSelectedQuality
                                        : widget.selectedQuality,
                                    tooltip: 'Ganti Resolusi',
                                    onTap: () => _showQualityModal(context),
                                  ),
                                const SizedBox(width: 6),

                                // Speed Button
                                MokoPlayerPillButton(
                                  icon: CupertinoIcons.speedometer,
                                  label: '${_currentPlaybackSpeed}x',
                                  tooltip: 'Kecepatan',
                                  onTap: () => _showSpeedModal(context),
                                ),

                                // PiP Button (only in non-fullscreen)
                                if (!isFullScreen && widget.onPip != null) ...[
                                  const SizedBox(width: 6),
                                  MokoPlayerCircleButton(
                                    icon: CupertinoIcons.rectangle_on_rectangle_angled,
                                    iconSize: 19,
                                    tooltip: 'Picture in Picture',
                                    onTap: widget.onPip,
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // â”€â”€â”€ CENTER CONTROLS (Skip 10s, Play/Pause) â”€â”€â”€â”€â”€â”€â”€â”€â”€
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Previous Episode
                              if (widget.onPreviousEpisode != null) ...[
                                MokoPlayerCircleButton(
                                  icon: CupertinoIcons.backward_end_fill,
                                  size: 48,
                                  iconSize: 22,
                                  tooltip: 'Episode Sebelumnya',
                                  enabled: widget.hasPreviousEpisode,
                                  onTap: () {
                                    widget.onPreviousEpisode!();
                                    _resetHideTimer();
                                  },
                                ),
                                const SizedBox(width: 10),
                              ],

                              // Skip Back 10s
                              MokoPlayerCircleButton(
                                icon: CupertinoIcons.gobackward_10,
                                size: 48,
                                iconSize: 26,
                                tooltip: 'Mundur 10 detik',
                                onTap: () => _triggerSkip(isForward: false),
                              ),
                              const SizedBox(width: 16),

                              // Play / Pause Circle
                              MokoPlayPauseButton(
                                isPlaying: isPlaying,
                                playIcon: CupertinoIcons.play_arrow_solid,
                                pauseIcon: CupertinoIcons.pause_fill,
                                onTap: () {
                                  // Tekanan play/pause selama refill
                                  // adalah kehendak pengguna: batalkan
                                  // refill supaya tidak memutar lagi
                                  // sesudah pengguna menekan pause.
                                  _cancelRefillBuffer();
                                  if (widget.player.value.isPlaying) {
                                    widget.player.pause();
                                  } else {
                                    widget.player.play();
                                  }
                                  _resetHideTimer();
                                },
                              ),
                              const SizedBox(width: 16),

                              // Skip Forward 10s
                              MokoPlayerCircleButton(
                                icon: CupertinoIcons.goforward_10,
                                size: 48,
                                iconSize: 26,
                                tooltip: 'Maju 10 detik',
                                onTap: () => _triggerSkip(isForward: true),
                              ),

                              // Next Episode
                              if (widget.onNextEpisode != null) ...[
                                const SizedBox(width: 10),
                                MokoPlayerCircleButton(
                                  icon: CupertinoIcons.forward_end_fill,
                                  size: 48,
                                  iconSize: 22,
                                  tooltip: 'Episode Berikutnya',
                                  enabled: widget.hasNextEpisode,
                                  onTap: () {
                                    widget.onNextEpisode!();
                                    _resetHideTimer();
                                  },
                                ),
                              ],
                            ],
                          ),

                          // â”€â”€â”€ BOTTOM BAR (Timeline, Duration, Fullscreen) â”€â”€â”€â”€
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    // Current Position
                                    Text(
                                      _formatDuration(position),
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),

                                    // Timeline Slider
                                    Expanded(
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          trackHeight: 4,
                                          thumbShape: const RoundSliderThumbShape(
                                            enabledThumbRadius: 7,
                                            elevation: 3,
                                          ),
                                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                                          activeTrackColor: Colors.white,
                                          secondaryActiveTrackColor: Colors.white.withValues(alpha: 0.40),
                                          inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
                                          thumbColor: Colors.white,
                                          overlayColor: Colors.white.withValues(alpha: 0.22),
                                        ),
                                        child: Slider(
                                          value: isInitialized
                                              ? position.inMilliseconds
                                                  .toDouble()
                                                  .clamp(0.0, duration.inMilliseconds.toDouble())
                                              : 0.0,
                                          secondaryTrackValue: isInitialized && duration.inMilliseconds > 0
                                              ? maxBufferedMs.clamp(0.0, duration.inMilliseconds.toDouble())
                                              : null,
                                          min: 0.0,
                                          max: isInitialized && duration.inMilliseconds > 0
                                              ? duration.inMilliseconds.toDouble()
                                              : 1.0,
                                          onChangeStart: (val) {
                                            _isDragging = true;
                                            _dragValue = val;
                                            _hideTimer?.cancel();
                                          },
                                          onChanged: (val) {
                                            setState(() {
                                              _dragValue = val;
                                            });
                                          },
                                          onChangeEnd: (val) {
                                            _isDragging = false;
                                            widget.player.seekTo(Duration(milliseconds: val.toInt()));
                                            _resetHideTimer();
                                          },
                                        ),
                                      ),
                                    ),

                                    // Total Duration
                                    Text(
                                      _formatDuration(duration),
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white60,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),


                                    // Fullscreen Button
                                    if (widget.onToggleFullScreen != null)
                                      AnimatedFullscreenButton(
                                        isFullscreen: isFullScreen,
                                        onTap: () {
                                          widget.onToggleFullScreen?.call();
                                          _resetHideTimer();
                                        },
                                        size: 44,
                                        iconSize: 20,
                                      ),
                                  ],
                                ),
                              ],
                            ),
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
      },
    );
  }
}
