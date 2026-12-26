import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_metrics.dart';

/// Bubble container solid ala Moko sosial: amber di arang keunguan,
/// permukaan solid + border halus, tanpa BackdropFilter/blur/shadow berat.
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.borderRadius,
    this.blur = 12.0,
    this.color,
    this.gradient,
    this.border,
    this.boxShadow,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final double blur;
  final Color? color;
  final Gradient? gradient;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = borderRadius ?? BorderRadius.circular(AppMetrics.cardRadius);

    final defaultColor = color ??
        (isDark ? AppColors.darkCard : Colors.white);

    final defaultBorder = border ??
        Border.all(
          color: isDark
              ? AppColors.primary.withValues(alpha: 0.16)
              : AppColors.ink.withValues(alpha: 0.08),
          width: AppMetrics.borderWidth,
        );

    Widget content = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? defaultColor : null,
        gradient: gradient,
        borderRadius: radius,
        border: defaultBorder,
      ),
      child: child,
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
    // Tanpa shadow bawaan: bubble ringan, border halus saja.
        boxShadow: boxShadow,
      ),
      child: clipBehavior == Clip.none
          ? content
          : ClipRRect(
              borderRadius: radius,
              clipBehavior: clipBehavior,
              child: content,
            ),
    );
  }
}

/// Ambient background for Native iPhone dark / light aesthetic.
/// Clean Apple OLED True Black with subtle, refined depth — zero noise, zero lag.
///
/// Deliberately flat: a single gradient wash, no decorative layers, so screens
/// stay calm and content keeps full contrast.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

  // Latar datar arang keunguan / kertas hangat: tanpa gradasi besar
  // yang harus digambar ulang di belakang tiap layar.
    return ColoredBox(
      color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      child: child,
    );
  }
}
