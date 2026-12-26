import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// Telegram-native chat bubble geometry.
///
/// Flat surfaces (no drop shadow), 16px corners and a 6px "tail" corner on the
/// sender's side. Consecutive messages from the same author collapse into a
/// group: the corners facing a neighbour tighten to 6px and the vertical gap
/// shrinks to 2px — the same rhythm the native Telegram clients use.
class ChatBubbleStyle {
  ChatBubbleStyle._();

 // ── Geometry ─────────────────────────────────────────────────────────────
  static const double radius = 20;
  static const double innerRadius = 8;
  static const double tailRadius = 6;
  static const double maxWidthFactor = 0.84;

  static const EdgeInsets contentPadding = EdgeInsets.fromLTRB(14, 9, 14, 8);

 /// Padding isi bubble di HP: horizontal lebih ramping agar area teks
 /// pesan terasa lebih lega di layar sempit.
  static const EdgeInsets contentPaddingCompact = EdgeInsets.fromLTRB(12, 9, 12, 8);
  static const EdgeInsets mediaPadding = EdgeInsets.fromLTRB(4, 4, 4, 4);

 // ── Typography ───────────────────────────────────────────────────────────
  static const double bodySize = 15.0;
  static const double bodyHeight = 1.36;
  static const double authorSize = 13.0;
  static const double metaSize = 11.0;

 // ── Palette ──────────────────────────────────────────────────────────────
  static const Color highlight = AppColors.primary;

  static Color background({
    required bool isOwner,
    required bool isDark,
    bool hasCustomBackground = false,
  }) {
    if (hasCustomBackground) return Colors.transparent;
    if (isOwner) {
      return isDark ? AppColors.bubbleOutDark : AppColors.bubbleOutLight;
    }
    return isDark ? AppColors.bubbleInDark : AppColors.bubbleInLight;
  }

  static Color textColor({
    required bool isOwner,
    required bool isDark,
    bool hasCustomBackground = false,
  }) {
    if (hasCustomBackground) return Colors.white;
    if (isOwner) {
      return isDark ? AppColors.bubbleOutTextDark : AppColors.bubbleOutTextLight;
    }
    return isDark ? AppColors.bubbleTextDark : AppColors.bubbleTextLight;
  }

  static Color metaColor({
    required bool isOwner,
    required bool isDark,
    bool hasCustomBackground = false,
  }) {
    if (hasCustomBackground) return Colors.white70;
    if (isOwner) return Colors.white.withValues(alpha: 0.62);
    return isDark ? AppColors.bubbleMetaDark : AppColors.bubbleMetaLight;
  }

 /// Rounded rect used by the bubble body and its clip area.
  static BorderRadius borderRadius({
    required bool isOwner,
    required bool isFirstInGroup,
    required bool isLastInGroup,
  }) {
    final top = isFirstInGroup ? radius : innerRadius;
    final bottom = isLastInGroup ? radius : innerRadius;

    if (isOwner) {
      return BorderRadius.only(
        topLeft: Radius.circular(top),
        topRight: Radius.circular(top),
        bottomLeft: Radius.circular(bottom),
        bottomRight: Radius.circular(isLastInGroup ? tailRadius : innerRadius),
      );
    }
    return BorderRadius.only(
      topLeft: Radius.circular(top),
      topRight: Radius.circular(top),
      bottomLeft: Radius.circular(isLastInGroup ? tailRadius : innerRadius),
      bottomRight: Radius.circular(bottom),
    );
  }

  static BoxDecoration decoration({
    required bool isOwner,
    required bool isDark,
    required bool isFirstInGroup,
    required bool isLastInGroup,
    bool highlighted = false,
    bool hasCustomBackground = false,
  }) {
    return BoxDecoration(
      color: highlighted
          ? highlight.withValues(alpha: 0.18)
          : background(
              isOwner: isOwner,
              isDark: isDark,
              hasCustomBackground: hasCustomBackground,
            ),
      borderRadius: borderRadius(
        isOwner: isOwner,
        isFirstInGroup: isFirstInGroup,
        isLastInGroup: isLastInGroup,
      ),
      border: highlighted
          ? Border.all(color: highlight, width: 1.4)
          : (hasCustomBackground
              ? Border.all(
                  color: Colors.white.withValues(alpha: 0.16),
                  width: 0.9,
                )
              : Border.all(
                  color: isOwner
                      ? (isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : AppColors.ink.withValues(alpha: 0.08))
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.09)
                          : AppColors.ink.withValues(alpha: 0.06)),
                  width: 1.0,
                )),
      boxShadow: highlighted
          ? [
              BoxShadow(
                color: highlight.withValues(alpha: 0.30),
                blurRadius: 8,
              ),
            ]
          : [
              BoxShadow(
                color: AppColors.ink.withValues(alpha: isDark ? 0.18 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
    );
  }

 /// Vertical air between two bubbles (tight inside a group).
  static EdgeInsets itemPadding({required bool isFirstInGroup}) =>
      EdgeInsets.only(top: isFirstInGroup ? 6 : 2);
}
