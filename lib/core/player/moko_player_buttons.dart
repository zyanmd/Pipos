import 'package:flutter/cupertino.dart';
import '../theme/app_metrics.dart';
import '../constants/app_colors.dart';
import 'package:flutter/material.dart';

/// Bahasa visual kontrol player bersama MOKO (rombak 10140).
///
/// Semua tempat nonton (anime, drama, jav, yurinime, zpic, nobar) memakai
/// komponen ini supaya tampilannya satu gaya: lingkaran kaca gelap dengan
/// gradasi halus + garis tepi tipis + bayangan lembut, tombol play putih
/// menonjol di tengah, dan kapsul label untuk resolusi/kecepatan.
/// Tanpa BackdropFilter/blur supaya tetap ringan di atas video.

const _kPlayerShadow = <BoxShadow>[
  BoxShadow(color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 2)),
];

BoxDecoration _glassCircleDecoration({required bool active}) {
  return BoxDecoration(
    shape: BoxShape.circle,
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        AppColors.darkBackground.withValues(alpha: active ? 0.72 : 0.52),
        AppColors.darkSurfaceRaised.withValues(alpha: active ? 0.58 : 0.40),
      ],
    ),
    border: Border.all(
      color: active ? AppColors.primary.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.14),
      width: 1,
    ),
    boxShadow: _kPlayerShadow,
  );
}

/// Pembungkus tekan: skala mengecil halus saat ditekan, area sentuh tetap.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: widget.onTap == null ? null : (_) => _setPressed(true),
      onTapUp: widget.onTap == null ? null : (_) => _setPressed(false),
      onTapCancel: widget.onTap == null ? null : () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.9 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Tombol kontrol player bersama: lingkaran kaca gelap + ikon putih.
class MokoPlayerCircleButton extends StatelessWidget {
  const MokoPlayerCircleButton({
    super.key,
    required this.icon,
    this.tooltip,
    this.size = 44,
    this.iconSize = 22,
    this.enabled = true,
    this.onTap,
  });

  final IconData icon;
  final String? tooltip;
  final double size;
  final double iconSize;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final active = enabled && onTap != null;
    Widget button = _Pressable(
      onTap: active ? onTap : null,
      child: Container(
        width: size,
        height: size,
        decoration: _glassCircleDecoration(active: active),
        child: Icon(
          icon,
          size: iconSize,
          color: Colors.white.withValues(alpha: active ? 1 : 0.35),
        ),
      ),
    );
    if (tooltip != null) {
      button = Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Tombol play/pause besar di tengah player: lingkaran putih menonjol
/// dengan ikon hitam, jadi titik fokus kontrol.
class MokoPlayPauseButton extends StatelessWidget {
  const MokoPlayPauseButton({
    super.key,
    required this.isPlaying,
    this.size = 68,
    this.playIcon = CupertinoIcons.play_fill,
    this.pauseIcon = CupertinoIcons.pause_fill,
    this.onTap,
  });

  final bool isPlaying;
  final double size;
  final IconData playIcon;
  final IconData pauseIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return _Pressable(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, AppColors.lightSurfaceAlt],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.85),
            width: 1,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 8,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: Icon(
            isPlaying ? pauseIcon : playIcon,
            key: ValueKey<bool>(isPlaying),
            size: size * 0.42,
            color: AppColors.darkBackground,
          ),
        ),
      ),
    );
  }
}

/// Tombol kapsul berlabel (resolusi, kecepatan) di kontrol player.
class MokoPlayerPillButton extends StatelessWidget {
  const MokoPlayerPillButton({
    super.key,
    required this.icon,
    required this.label,
    this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget button = _Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.ink.withValues(alpha: 0.58),
              AppColors.ink.withValues(alpha: 0.38),
            ],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.24),
            width: 1,
          ),
          boxShadow: _kPlayerShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
    if (tooltip != null) {
      button = Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Kapsul indikator tahan-layar 2x, dipakai semua player.
class MokoPlayerSpeedCapsule extends StatelessWidget {
  const MokoPlayerSpeedCapsule({super.key, this.label = '2X Kecepatan'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.ink.withValues(alpha: 0.82),
            AppColors.ink.withValues(alpha: 0.64),
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 1,
        ),
        boxShadow: _kPlayerShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(CupertinoIcons.forward_fill, color: Colors.white, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Gradasi overlay kontrol atas-bawah: gelap di tepi, jernih di tengah
/// supaya video tetap terlihat dan kontrol terbaca di adegan terang.
class MokoPlayerControlGradient extends StatelessWidget {
  const MokoPlayerControlGradient({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xB8000000),
            Colors.transparent,
            Colors.transparent,
            Color(0xE0000000),
          ],
          stops: [0.0, 0.30, 0.62, 1.0],
        ),
      ),
      child: child,
    );
  }
}
