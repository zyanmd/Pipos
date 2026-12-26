import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_metrics.dart';

/// Pengganti dialog/action sheet Cupertino dengan identitas
/// Moko (arang keunguan + amber, bubble, rata kiri). Versi Cupertino
/// memakai latar abu iOS hardcoded yang tidak bisa ditimpa tema.
class MokoDialogAction extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool isDefaultAction;
  final bool isDestructiveAction;
  final Widget child;

  const MokoDialogAction({
    super.key,
    required this.onPressed,
    this.isDefaultAction = false,
    this.isDestructiveAction = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDestructiveAction) {
      return ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.coral,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(AppMetrics.controlHeight),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: AppMetrics.buttonFontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: child,
      );
    }
    if (isDefaultAction) {
      return ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          minimumSize: const Size.fromHeight(AppMetrics.controlHeight),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.inter(
            fontSize: AppMetrics.buttonFontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: child,
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor:
            isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
        backgroundColor: Colors.transparent,
        side: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: 0.16)
              : AppColors.ink.withValues(alpha: 0.14),
          width: AppMetrics.borderWidth,
        ),
        minimumSize: const Size.fromHeight(AppMetrics.controlHeight),
        shape: const StadiumBorder(),
        textStyle: GoogleFonts.inter(
          fontSize: AppMetrics.buttonFontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      child: child,
    );
  }
}

class MokoAlertDialog extends StatelessWidget {
  final Widget? title;
  final Widget? content;
  final List<Widget> actions;

  const MokoAlertDialog({
    super.key,
    this.title,
    this.content,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Dialog(
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
        side: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : AppColors.ink.withValues(alpha: 0.08),
          width: AppMetrics.borderWidth,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null)
              DefaultTextStyle(
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
                child: title!,
              ),
            if (content != null) ...[
              const SizedBox(height: 10),
              DefaultTextStyle(
                style: GoogleFonts.inter(
                  fontSize: 14,
                  height: 1.45,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
                child: content!,
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 20),
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: actions[i]),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class MokoActionSheetAction extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool isDefaultAction;
  final bool isDestructiveAction;
  final Widget child;

  const MokoActionSheetAction({
    super.key,
    required this.onPressed,
    this.isDefaultAction = false,
    this.isDestructiveAction = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDestructiveAction
        ? AppColors.coral
        : isDefaultAction
            ? (isDark ? AppColors.primary : AppColors.amberDeep)
            : (isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: DefaultTextStyle(
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight:
                  isDefaultAction ? FontWeight.w700 : FontWeight.w600,
              color: color,
            ),
            child: IconTheme(
              data: IconThemeData(color: color, size: AppMetrics.iconSize),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class MokoActionSheet extends StatelessWidget {
  final Widget? title;
  final Widget? message;
  final List<Widget> actions;
  final Widget? cancelButton;

  const MokoActionSheet({
    super.key,
    this.title,
    this.message,
    this.actions = const [],
    this.cancelButton,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface =
        isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final divider = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.ink.withValues(alpha: 0.07);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : AppColors.ink.withValues(alpha: 0.08),
                  width: AppMetrics.borderWidth,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null || message != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (title != null)
                              DefaultTextStyle(
                                style: GoogleFonts.inter(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lightTextPrimary,
                                ),
                                child: title!,
                              ),
                            if (message != null) ...[
                              const SizedBox(height: 4),
                              DefaultTextStyle(
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted,
                                ),
                                child: message!,
                              ),
                            ],
                          ],
                        ),
                      ),
                    for (var i = 0; i < actions.length; i++) ...[
                      Divider(height: 1, thickness: 1, color: divider),
                      actions[i],
                    ],
                  ],
                ),
              ),
            ),
            if (cancelButton != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : AppColors.ink.withValues(alpha: 0.08),
                    width: AppMetrics.borderWidth,
                  ),
                ),
                child: ClipRRect(
                  borderRadius:
                      BorderRadius.circular(AppMetrics.pillRadius),
                  child: cancelButton,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
