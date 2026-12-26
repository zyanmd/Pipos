import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../providers/theme_provider.dart';
import '../../core/theme/app_metrics.dart';
import 'bouncy_tap.dart';
import '../../core/constants/app_colors.dart';

/// Moko "Bubble" decoration system.
///
/// A tiny, GPU-friendly set of decorative layers that give every screen the
/// playful floating-bubble look: soft drifting bubbles on the backdrop,
/// tilted squircle tiles with a glossy rim, and a bubble pill chrome.
///
/// Everything here is pure decoration:
/// * monochrome (follows the app black/white palette),
/// * wrapped in [IgnorePointer] so it never steals gestures,
/// * honours the in-app animation switch ([ThemeProvider.isAnimationEnabled])
///  and the OS "reduce motion" accessibility flag.
class BubbleField extends StatefulWidget {
  const BubbleField({
    super.key,
    this.color,
    this.opacity = 0.55,
    this.bubbles = 6,
    this.rings = 2,
    this.animated = true,
    this.seed = 11,
  });

 /// Bubble tint. Defaults to white on dark themes and black on light themes.
  final Color? color;

 /// Global intensity (0 = invisible, 1 = full).
  final double opacity;

 /// Number of soft filled bubbles.
  final int bubbles;

 /// Number of large hollow rings ("bubble outlines").
  final int rings;

  final bool animated;

 /// Change this to get a different deterministic bubble layout.
  final int seed;

  @override
  State<BubbleField> createState() => _BubbleFieldState();
}

class _BubbleSpec {
  const _BubbleSpec({
    required this.fx,
    required this.fy,
    required this.radius,
    required this.phase,
    required this.speed,
    required this.drift,
  });

  final double fx;
  final double fy;
  final double radius;
  final double phase;
  final double speed;
  final double drift;
}

class _RingSpec {
  const _RingSpec({
    required this.fx,
    required this.fy,
    required this.radius,
    required this.phase,
    required this.drift,
  });

  final double fx;
  final double fy;
  final double radius;
  final double phase;
  final double drift;
}

class _BubbleFieldState extends State<BubbleField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 34),
  );

  List<_BubbleSpec> _bubbles = const [];
  List<_RingSpec> _rings = const [];
  int _seed = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant BubbleField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seed != widget.seed ||
        oldWidget.bubbles != widget.bubbles ||
        oldWidget.rings != widget.rings) {
      _seed = -1;
      _buildSpecs();
    }
    if (oldWidget.animated != widget.animated) _syncMotion();
  }

  void _syncMotion() {
    if (_seed != widget.seed) _buildSpecs();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final allow = widget.animated &&
        !reduceMotion &&
        ThemeProvider.instance.isAnimationEnabled;
    if (allow && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!allow && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  void _buildSpecs() {
    _seed = widget.seed;
    final rand = math.Random(widget.seed);
    _bubbles = List<_BubbleSpec>.generate(widget.bubbles, (i) {
      return _BubbleSpec(
        fx: rand.nextDouble(),
        fy: rand.nextDouble(),
        radius: 18 + rand.nextDouble() * 70,
        phase: rand.nextDouble(),
        speed: 0.35 + rand.nextDouble(),
        drift: 8 + rand.nextDouble() * 26,
      );
    });
    _rings = List<_RingSpec>.generate(widget.rings, (i) {
      return _RingSpec(
        fx: rand.nextDouble(),
        fy: rand.nextDouble(),
        radius: 90 + rand.nextDouble() * 120,
        phase: rand.nextDouble(),
        drift: 6 + rand.nextDouble() * 14,
      );
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = widget.color ?? (isDark ? Colors.white : AppColors.ink);

    if (_seed != widget.seed) _buildSpecs();

    return RepaintBoundary(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            return CustomPaint(
              painter: _BubbleFieldPainter(
                t: _ctrl.value,
                color: tint,
                opacity: widget.opacity.clamp(0.0, 1.0),
                bubbles: _bubbles,
                rings: _rings,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BubbleFieldPainter extends CustomPainter {
  _BubbleFieldPainter({
    required this.t,
    required this.color,
    required this.opacity,
    required this.bubbles,
    required this.rings,
  });

  final double t;
  final Color color;
  final double opacity;
  final List<_BubbleSpec> bubbles;
  final List<_RingSpec> rings;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0.001) return;

  // â”€â”€ 1. Big hollow rings (the "outline bubble" look) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
    for (final r in rings) {
      final dx = size.width * r.fx;
      final dy = size.height * r.fy +
          math.sin((t * 2 * math.pi) + r.phase * 2 * math.pi) * r.drift;
      final rect = Rect.fromCircle(center: Offset(dx, dy), radius: r.radius);
      canvas.drawCircle(
        Offset(dx, dy),
        r.radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = color.withValues(alpha: 0.07 * opacity),
      );
      canvas.drawCircle(
        Offset(dx, dy),
        r.radius * 0.62,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = color.withValues(alpha: 0.042 * opacity),
      );
      canvas.drawArc(
        rect,
        math.pi * 1.12,
        math.pi * 0.42,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: 0.10 * opacity),
      );
    }

  // â”€â”€ 2. Soft filled bubbles with a glossy top-left rim â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
    for (final b in bubbles) {
      final dx = size.width * b.fx;
      final dy = size.height * b.fy +
          math.sin((t * 2 * math.pi * b.speed) + b.phase * 2 * math.pi) *
              b.drift;
      final center = Offset(dx, dy);
      final radius = b.radius;
      final gradientRect = Rect.fromCircle(
        center: center,
        radius: radius * 1.4,
      );

      canvas.drawCircle(
        center,
        radius * 1.4,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: 0.11 * opacity),
              color.withValues(alpha: 0.042 * opacity),
              color.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.58, 1.0],
          ).createShader(gradientRect),
      );

      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = color.withValues(alpha: 0.10 * opacity),
      );

   // Glossy arc highlight (top-left, like a soap bubble).
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * 0.82),
        math.pi * 1.05,
        math.pi * 0.48,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, radius * 0.05)
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: 0.17 * opacity),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BubbleFieldPainter old) {
    return old.t != t ||
        old.color != color ||
        old.opacity != opacity ||
        !identical(old.bubbles, bubbles) ||
        !identical(old.rings, rings);
  }
}

/// Clean rounded tile used for icons and empty-state illustrations.
class BubbleTile extends StatelessWidget {
  const BubbleTile({
    super.key,
    required this.child,
    this.size = 52,
    this.angle = 0,
    this.color,
    this.borderColor,
    this.borderWidth = AppMetrics.borderWidth,
    this.shadow = false,
  });

  final Widget child;
  final double size;

 /// Rotation in radians (kept for API compatibility).
  final double angle;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = color ?? (isDark ? AppColors.darkSurface : Colors.white);
    final rim = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.10)
            : AppColors.ink.withValues(alpha: 0.07));
    final radius = BorderRadius.circular(AppMetrics.tileRadius);

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: Border.all(color: rim, width: borderWidth),
      ),
      child: Center(child: child),
    );
  }
}

/// Layout description for one floating tile inside a [BubbleScatter].
class BubbleScatterTile {
  const BubbleScatterTile({
    required this.alignment,
    required this.icon,
    this.label,
    this.size = 46,
    this.angle = 0,
    this.color,
    this.iconColor,
    this.phase = 0,
    this.floatDistance = 6,
  });

  final Alignment alignment;
  final IconData icon;

 /// When set, renders a short text label instead of the icon.
  final String? label;
  final double size;
  final double angle;
  final Color? color;
  final Color? iconColor;

 /// 0..1 offset so multiple tiles don't float in sync.
  final double phase;
  final double floatDistance;
}

/// A cluster of softly floating [BubbleTile]s used as decoration around hero
/// content. Fills the parent and never intercepts taps.
class BubbleScatter extends StatefulWidget {
  const BubbleScatter({
    super.key,
    required this.tiles,
    this.animated = true,
    this.speed = const Duration(seconds: 7),
  });

  final List<BubbleScatterTile> tiles;
  final bool animated;
  final Duration speed;

  @override
  State<BubbleScatter> createState() => _BubbleScatterState();
}

class _BubbleScatterState extends State<BubbleScatter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: widget.speed,
  );
  bool _allowMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _allowMotion = widget.animated &&
        !reduceMotion &&
        ThemeProvider.instance.isAnimationEnabled;
    if (_allowMotion && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!_allowMotion && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void didUpdateWidget(covariant BubbleScatter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.speed != widget.speed) {
      _ctrl.duration = widget.speed;
      if (_ctrl.isAnimating) _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultIcon = isDark ? Colors.white : AppColors.ink;

    return RepaintBoundary(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final t = _ctrl.value * 2 * math.pi;
            return Stack(
              fit: StackFit.expand,
              children: [
                for (final tile in widget.tiles)
                  Align(
                    alignment: tile.alignment,
                    child: Transform.translate(
                      offset: Offset(
                        0,
                        _allowMotion
                            ? math.sin(t + tile.phase * 2 * math.pi) *
                                tile.floatDistance
                            : 0,
                      ),
                      child: BubbleTile(
                        size: tile.size,
                        angle: tile.angle,
                        color: tile.color,
                        child: tile.label != null
                            ? Text(
                                tile.label!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: tile.size * 0.2,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                  color: tile.iconColor ?? defaultIcon,
                                ),
                              )
                            : Icon(
                                tile.icon,
                                size: tile.size * 0.44,
                                color: tile.iconColor ?? defaultIcon,
                              ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Small flat pill used for labels / tags.
class BubblePill extends StatelessWidget {
  const BubblePill({
    super.key,
    required this.child,
    this.icon,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.color,
    this.foreground,
    this.borderColor,
  });

  final Widget child;
  final IconData? icon;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? foreground;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = foreground ?? (isDark ? Colors.white : AppColors.ink);
    final bg = color ??
        (isDark
            ? Colors.white.withValues(alpha: 0.10)
            : AppColors.ink.withValues(alpha: 0.05));

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
        border: Border.all(
          color: borderColor ??
              (isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : AppColors.ink.withValues(alpha: 0.07)),
          width: AppMetrics.borderWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 6),
          ],
          DefaultTextStyle.merge(
            style: TextStyle(
              color: fg,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Visual variants for [BubbleButton].
enum BubbleButtonVariant { primary, secondary, ghost }

/// Big, thumb-friendly iOS "bubble" pill button.
///
/// Default height is 56 so it is comfortable to hit one-handed, with a glossy
/// inner highlight, soft outer shadow and spring press feedback.
class BubbleButton extends StatelessWidget {
  const BubbleButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.variant = BubbleButtonVariant.primary,
    this.height = AppMetrics.controlHeight,
    this.expanded = false,
    this.loading = false,
    this.fontSize,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final BubbleButtonVariant variant;
  final double height;

 /// When true the button stretches to fill its parent width.
  final bool expanded;
  final bool loading;
  final double? fontSize;

  bool get _enabled => onPressed != null && !loading;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isPrimary = variant == BubbleButtonVariant.primary;
    final isGhost = variant == BubbleButtonVariant.ghost;

    final Color bg = isPrimary
        ? (isDark ? Colors.white : AppColors.ink)
        : isGhost
            ? Colors.transparent
            : (isDark
                ? Colors.white.withValues(alpha: 0.12)
                : AppColors.ink.withValues(alpha: 0.06));
    final Color fg = isPrimary
        ? (isDark ? AppColors.ink : Colors.white)
        : (isDark ? Colors.white : AppColors.ink);

    final Border? border = isPrimary
        ? null
        : isGhost
            ? null
            : Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.18)
                    : AppColors.ink.withValues(alpha: 0.10),
                width: AppMetrics.borderWidth,
              );

    final content = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 17,
            height: 17,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          )
        else if (icon != null)
          Icon(icon, size: (fontSize ?? 16) + 3, color: fg),
        if (loading || icon != null) const SizedBox(width: 9),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontSize: fontSize ?? 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: 8),
          Icon(trailingIcon, size: (fontSize ?? 16) + 2, color: fg),
        ],
      ],
    );

    final button = AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: _enabled ? 1.0 : 0.45,
      child: Container(
        height: height,
        padding:
            EdgeInsets.symmetric(horizontal: expanded ? 16 : height * 0.42),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          border: border,
        ),
        child: Center(widthFactor: 1.0, child: content),
      ),
    );

    final tappable = BouncyTap(
      scaleDown: 0.94,
      onTap: _enabled ? onPressed : null,
      child: button,
    );

    return Semantics(
      button: true,
      enabled: _enabled,
      label: label,
      child: expanded
          ? SizedBox(width: double.infinity, child: tappable)
          : tappable,
    );
  }
}

/// Circular glass bubble icon button with a uniform 44×44 visual circle
/// and guaranteed 48×48 touch target (matches floating bubble UI kit).
class BubbleIconButton extends StatelessWidget {
  const BubbleIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.size = AppMetrics.iconButtonSize,
    this.iconSize,
    this.tooltip,
    this.filled = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final double? iconSize;
  final String? tooltip;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : AppColors.ink;
    final bg = filled
        ? (isDark ? Colors.white : AppColors.ink)
        : (isDark
            ? AppColors.darkSurfaceRaised80
            : Colors.white.withValues(alpha: 0.92));
    final rim = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.ink.withValues(alpha: 0.08);

    final circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: rim, width: AppMetrics.borderWidth),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: isDark ? 0.28 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          icon,
          size: iconSize ?? AppMetrics.iconSize,
          color: filled ? (isDark ? AppColors.ink : Colors.white) : fg,
        ),
      ),
    );

  // Minimum 48×48 hit area even when a compact visual size is requested.
    final padded = SizedBox(
      width: math.max(size, 48),
      height: math.max(size, 48),
      child: Center(child: circle),
    );

    final tappable =
        BouncyTap(scaleDown: 0.90, onTap: onPressed, child: padded);

    return tooltip == null
        ? tappable
        : Tooltip(message: tooltip!, child: tappable);
  }
}

/// Clean rounded bubble surface card with a crisp frosted border and optional tap.
class BubbleCard extends StatelessWidget {
  const BubbleCard({
    super.key,
    required this.child,
    this.padding = AppMetrics.cardPadding,
    this.margin,
    this.radius = AppMetrics.cardRadius,
    this.onTap,
    this.color,
    this.borderColor,
    this.borderWidth = AppMetrics.borderWidth,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = color ?? (isDark ? AppColors.darkSurfaceRaised : Colors.white);

    final card = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ??
              (isDark
                  ? Colors.white.withValues(alpha: 0.11)
                  : AppColors.ink.withValues(alpha: 0.08)),
          width: borderWidth,
        ),
        boxShadow: isDark ? AppMetrics.softShadow : AppMetrics.lightSoftShadow,
      ),
      child: child,
    );

    if (onTap == null) return card;
    return BouncyTap(scaleDown: 0.98, onTap: onTap, child: card);
  }
}

/// Full-width primary pill CTA in the Moko Bubble language.
///
/// Satu spesifikasi untuk semua halaman detail (Tonton / Baca / Lanjutkan) agar
/// tinggi, radius kapsul, ketebalan label, dan shadow-nya selalu identik.
/// Monokrom secara default; beri [gradient]/[foreground] hanya bila butuh aksen.
class BubbleCta extends StatelessWidget {
  const BubbleCta({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.height = AppMetrics.controlHeight,
    this.gradient,
    this.foreground,
    this.loading = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final double height;
  final List<Color>? gradient;
  final Color? foreground;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = foreground ?? (isDark ? AppColors.ink : Colors.white);
    final colors = gradient ??
        (isDark
            ? const [AppColors.lightBackground, AppColors.lightSurfaceAlt]
            : const [AppColors.primary, AppColors.darkCard]);

    return BouncyTap(
      scaleDown: 0.975,
      onTap: loading ? null : onTap,
      child: Container(
        width: double.infinity,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          boxShadow:
              isDark ? AppMetrics.softShadow : AppMetrics.lightSoftShadow,
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading) ...[
                SizedBox(
                  width: AppMetrics.iconSize,
                  height: AppMetrics.iconSize,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(fg),
                  ),
                ),
                const SizedBox(width: 8),
              ] else if (icon != null) ...[
                Icon(icon, size: AppMetrics.iconSize, color: fg),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: AppMetrics.buttonFontSize,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Secondary action control in the Moko Bubble language.
///
/// * Tanpa [label] -> bubble lingkaran seukuran [height] (dipusatkan), cocok di
///  dalam `Expanded` pada baris aksi cepat.
/// * Dengan [label] -> kapsul penuh dengan ikon + teks.
///
/// Tinggi default sama dengan [BubbleCta] sehingga CTA & aksi sekunder sejajar.
class BubbleActionPill extends StatelessWidget {
  const BubbleActionPill({
    super.key,
    this.icon,
    this.onTap,
    this.label,
    this.badge,
    this.trailingIcon,
    this.isActive = false,
    this.activeColor,
    this.activeForeground,
    this.iconColor,
    this.background,
    this.foreground,
    this.height = AppMetrics.controlHeight,
    this.enabled = true,
    this.expanded = true,
    this.scaleDown = 0.94,
  });

  final IconData? icon;
  final VoidCallback? onTap;
  final String? label;

 /// Badge kecil di depan label (mis. `720p`, `S1`).
  final String? badge;

 /// Chevron/ikon penutup setelah label (mis. `chevron_down`).
  final IconData? trailingIcon;

  final bool isActive;
  final Color? activeColor;
  final Color? activeForeground;
  final Color? iconColor;

 /// Warna tetap untuk tombol beraksen sendiri (mis. aksi merah).
  final Color? background;
  final Color? foreground;

  final double height;

 /// `false` meredupkan tombol sekaligus mematikan [onTap].
  final bool enabled;

 /// `false` = lebar mengikuti konten (chip di dalam `Row`/`ListView`).
  final bool expanded;

  final double scaleDown;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = activeColor ?? (isDark ? Colors.white : AppColors.ink);
    final activeFg = activeForeground ?? (isDark ? AppColors.ink : Colors.white);
    final baseFg = foreground ?? (isDark ? Colors.white : AppColors.ink);
    final fg = isActive ? activeFg : (iconColor ?? baseFg);

    final isCircle = label == null;
    final bg = background ??
        (isActive
            ? activeBg
            : (isDark
                ? Colors.white.withValues(alpha: 0.07)
                : AppColors.ink.withValues(alpha: 0.04)));
    final rim = background != null || isActive
        ? bg
        : (isDark
            ? Colors.white.withValues(alpha: 0.12)
            : AppColors.ink.withValues(alpha: 0.07));

    final labelText = Text(
      label ?? '',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: AppMetrics.compactFontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: fg,
      ),
    );

    final pill = Container(
      width: isCircle ? height : (expanded ? double.infinity : null),
      height: height,
      constraints:
          isCircle || expanded ? null : BoxConstraints(minWidth: height),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
        border: Border.all(color: rim, width: AppMetrics.borderWidth),
        boxShadow: isActive || background != null
            ? AppMetrics.softShadow
            : (isDark
                ? null
                : [
                    BoxShadow(
                      color: AppColors.ink.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]),
      ),
      child: Center(
        child: isCircle
            ? Icon(icon!, size: AppMetrics.iconSize, color: fg)
            : Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppMetrics.itemGap,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (badge != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: fg.withValues(alpha: isActive ? 0.20 : 0.12),
                          borderRadius:
                              BorderRadius.circular(AppMetrics.pillRadius),
                        ),
                        child: Text(
                          badge!,
                          style: TextStyle(
                            fontSize: AppMetrics.labelFontSize,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.1,
                            color: fg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (icon != null) ...[
                      Icon(icon, size: AppMetrics.iconSize - 4, color: fg),
                      const SizedBox(width: 6),
                    ],
                    if (expanded) Flexible(child: labelText) else labelText,
                    if (trailingIcon != null) ...[
                      const SizedBox(width: 5),
                      Icon(
                        trailingIcon,
                        size: AppMetrics.iconSize - 6,
                        color: fg.withValues(alpha: 0.75),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );

    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: BouncyTap(
        scaleDown: scaleDown,
        onTap: enabled ? onTap : null,
        child: isCircle ? Center(child: pill) : pill,
      ),
    );
  }
}
