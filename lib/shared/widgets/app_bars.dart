import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_metrics.dart';
import 'bubble_decorations.dart';

/// Hero-style large title app bar that collapses into a blurred compact bar.
/// iOS-style large title with shrink-on-scroll behavior.
class LargeTitleAppBar extends StatelessWidget {
  const LargeTitleAppBar({
    super.key,
    required this.title,
    this.actions,
    this.subtitle,
    this.leading,
  });

  final String title;
  final List<Widget>? actions;
  final String? subtitle;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 116,
      floating: false,
      pinned: true,
      stretch: true,
      leading: leading,
      actions: actions,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final shrink = 1 -
              ((constraints.maxHeight - kToolbarHeight) /
                  (116 - kToolbarHeight))
                  .clamp(0.0, 1.0);
          final isShrunk = shrink > 0.6;
          return FlexibleSpaceBar(
            centerTitle: false,
            titlePadding: EdgeInsets.only(
              left: 16 + (isShrunk ? 0 : 0),
              bottom: isShrunk ? 13 : 12,
            ),
            title: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : AppColors.lightTextPrimary,
                fontSize: isShrunk ? 17 : 32,
                fontWeight: isShrunk ? FontWeight.w600 : FontWeight.w700,
                letterSpacing: isShrunk ? 0 : -0.5,
                fontFamily: 'Poppins',
              ),
              child: Text(title),
            ),
          );
        },
      ),
    );
  }
}

/// Compact bar with translucent blur background — used on detail screens.
class BlurAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BlurAppBar({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.transparent = false,
  });

  final String? title;
  final Widget? leading;
  final List<Widget>? actions;
  final bool transparent;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final effectiveLeading = leading ??
        (Navigator.canPop(context)
            ? Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Center(
                  child: BubbleIconButton(
                    icon: CupertinoIcons.chevron_back,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ),
              )
            : null);

    return AppBar(
      backgroundColor: transparent
          ? Colors.transparent
          : (Theme.of(context).brightness == Brightness.dark
              ? const Color(0xF20F0F12)
              : const Color(0xF8FFFFFF)),
      elevation: 0,
      scrolledUnderElevation: 0,
      leadingWidth: effectiveLeading != null ? 60 : null,
      leading: effectiveLeading,
      actions: actions,
      title: title == null
          ? null
          : Text(
              title!,
              style: TextStyle(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : AppColors.lightTextPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 17,
              ),
            ),
    );
  }
}

/// Floating pill title chrome (`44px` height, `999` radius) matching Moko's
/// uniform floating-bubble top bar.
class BubbleTitlePill extends StatelessWidget {
  const BubbleTitlePill({
    super.key,
    required this.title,
    this.trailing,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        height: AppMetrics.iconButtonSize,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF1C1628).withValues(alpha: 0.92)
              : Colors.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : Colors.black.withValues(alpha: 0.08),
            width: AppMetrics.borderWidth,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.06),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Standard floating bubble `AppBar` with circular glass buttons and pill title.
class FloatingBubbleAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const FloatingBubbleAppBar({
    super.key,
    required this.title,
    this.titleTrailing,
    this.leading,
    this.actions,
  });

  final String title;
  final Widget? titleTrailing;
  final Widget? leading;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(62);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.canPop(context);
    final effectiveLeading = leading ??
        (canPop
            ? Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Center(
                  child: BubbleIconButton(
                    icon: CupertinoIcons.chevron_back,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ),
              )
            : null);

    return AppBar(
      toolbarHeight: 62,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      leadingWidth: effectiveLeading != null ? 58 : null,
      leading: effectiveLeading,
      titleSpacing: effectiveLeading != null ? 4 : 14,
      title: BubbleTitlePill(title: title, trailing: titleTrailing),
      actions: actions == null
          ? null
          : [...actions!, const SizedBox(width: 8)],
    );
  }
}

/// Floating bubble `SliverAppBar` matching the home & schedule top bars.
class FloatingBubbleSliverAppBar extends StatelessWidget {
  const FloatingBubbleSliverAppBar({
    super.key,
    required this.title,
    this.titleTrailing,
    this.leading,
    this.actions,
    this.floating = true,
    this.pinned = true,
  });

  final String title;
  final Widget? titleTrailing;
  final Widget? leading;
  final List<Widget>? actions;
  final bool floating;
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.canPop(context);
    final effectiveLeading = leading ??
        (canPop
            ? Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Center(
                  child: BubbleIconButton(
                    icon: CupertinoIcons.chevron_back,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ),
              )
            : null);

    return SliverAppBar(
      toolbarHeight: 62,
      floating: floating,
      pinned: pinned,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      leadingWidth: effectiveLeading != null ? 58 : null,
      leading: effectiveLeading,
      titleSpacing: effectiveLeading != null ? 4 : 14,
      title: BubbleTitlePill(title: title, trailing: titleTrailing),
      actions: actions == null
          ? null
          : [...actions!, const SizedBox(width: 8)],
    );
  }
}
