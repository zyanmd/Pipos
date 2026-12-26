import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../features/update/data/models/app_update_model.dart';
import '../../features/update/services/app_update_service.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import 'bouncy_tap.dart';
import 'decorated_avatar.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_metrics.dart';

/// Minimalist iOS Frosted Glass Navigation Bar for Mobile:
/// - Exact same design language as the rest of the app (GlassContainer)
/// - Pure monochrome iOS aesthetic: clean blur, no chromatic aberration or distortion
/// - Active item uses bold typography and icon
/// - Profil item renders the user's DecoratedAvatar with clean active indicator
/// - Gestural Scrubbing / Slide: tekan tahan & geser ke tab lain dengan haptic responsif
class MokoBottomNavBar extends StatefulWidget {
  const MokoBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final void Function(int) onTap;

  @override
  State<MokoBottomNavBar> createState() => _MokoBottomNavBarState();
}

class _MokoBottomNavBarState extends State<MokoBottomNavBar> {
  final GlobalKey _barKey = GlobalKey();
  Timer? _holdTimer;
  bool _isHolding = false;
  bool _isScrubbing = false;
  bool _suppressTap = false;
  Offset? _pointerDownPos;
  int? _activeScrubIndex;

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event) {
    _pointerDownPos = event.localPosition;
    _suppressTap = false;
    _isHolding = false;
    _isScrubbing = false;
    _activeScrubIndex = widget.currentIndex;

    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      _isHolding = true;
      HapticFeedback.mediumImpact();
      setState(() {});
    });
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (_pointerDownPos == null) return;
    final dxDelta = (event.localPosition.dx - _pointerDownPos!.dx).abs();

  // Aktifkan mode geser jika ditahan atau pergeseran horizontal melebihi 10px
    if (_isHolding || dxDelta > 10) {
      _holdTimer?.cancel();
      if (!_isScrubbing) {
        _isScrubbing = true;
        _suppressTap = true;
        HapticFeedback.selectionClick();
      }

      _updateScrubIndex(event.localPosition.dx);
    }
  }

  void _updateScrubIndex(double localDx) {
    final renderBox = _barKey.currentContext?.findRenderObject() as RenderBox?;
    final barWidth = renderBox?.size.width ?? 0;
    if (barWidth <= 0) return;

    const horizontalPadding = 6.0;
    final contentWidth = barWidth - (horizontalPadding * 2);
    if (contentWidth <= 0) return;

    final clampedX =
        (localDx - horizontalPadding).clamp(0.0, contentWidth - 0.001);
    final tabWidth = contentWidth / 5.0;
    final targetIndex = (clampedX / tabWidth).floor().clamp(0, 4);

    if (targetIndex != _activeScrubIndex) {
      _activeScrubIndex = targetIndex;
      HapticFeedback.selectionClick();
      widget.onTap(targetIndex);
      setState(() {});
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    _holdTimer?.cancel();
    if (_isScrubbing) {
      HapticFeedback.lightImpact();
      _suppressTap = true;
      Future.delayed(const Duration(milliseconds: 160), () {
        if (mounted) {
          setState(() => _suppressTap = false);
        }
      });
    }
    setState(() {
      _isHolding = false;
      _isScrubbing = false;
      _activeScrubIndex = null;
      _pointerDownPos = null;
    });
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _holdTimer?.cancel();
    setState(() {
      _isHolding = false;
      _isScrubbing = false;
      _suppressTap = false;
      _activeScrubIndex = null;
      _pointerDownPos = null;
    });
  }

  void _handleItemTap(int index) {
    if (_isScrubbing || _suppressTap) return;
    widget.onTap(index);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.user;

  // Layar sempit (<=380dp): bubble tema & lingkaran item diperkecil agar
  // pill navigasi tidak terjepit / item tidak bertumpuk.
    final compactNav = MediaQuery.sizeOf(context).width < 380;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final bottomMargin = bottomInset > 0 ? bottomInset + 4 : 14.0;
    final effectiveIndex = (_isScrubbing && _activeScrubIndex != null)
        ? _activeScrubIndex!
        : widget.currentIndex;

    return RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, bottomMargin),
        child: Row(
          children: [
      // Main Navigation Pill (5 tabs)
            Expanded(
              child: Listener(
                onPointerDown: _onPointerDown,
                onPointerMove: _onPointerMove,
                onPointerUp: _onPointerUp,
                onPointerCancel: _onPointerCancel,
                behavior: HitTestBehavior.translucent,
                child: AnimatedScale(
                  scale: (_isHolding || _isScrubbing) ? 1.02 : 1.0,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  child: Container(
                    key: _barKey,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceRaised98
                          : const Color(0xFAFFFFFF),
                      borderRadius:
                          BorderRadius.circular(AppMetrics.pillRadius),
                      border: Border.all(
                        color: isDark
                            ? AppColors.primary.withValues(alpha: 0.18)
                            : AppColors.ink.withValues(alpha: 0.08),
                        width: AppMetrics.borderWidth,
                      ),
                      boxShadow: isDark
                          ? AppMetrics.softShadow
                          : AppMetrics.lightSoftShadow,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: SizedBox(
                      height: AppMetrics.navBarHeight,
                      child: Row(
                        children: [
             // Tab 0: Beranda
                          Expanded(
                            child: _BottomNavItem(
                              size: compactNav ? 46 : 52,
                              icon: CupertinoIcons.house,
                              activeIcon: CupertinoIcons.house_fill,
                              label: 'Beranda',
                              active: effectiveIndex == 0,
                              isDark: isDark,
                              isScrubbing: _isScrubbing,
                              onTap: () => _handleItemTap(0),
                            ),
                          ),

             // Tab 1: Komik
                          Expanded(
                            child: _BottomNavItem(
                              size: compactNav ? 46 : 52,
                              icon: CupertinoIcons.book,
                              activeIcon: CupertinoIcons.book_fill,
                              label: 'Komik',
                              active: effectiveIndex == 1,
                              isDark: isDark,
                              isScrubbing: _isScrubbing,
                              onTap: () => _handleItemTap(1),
                            ),
                          ),

             // Tab 2: Drama (short drama)
                          Expanded(
                            child: _BottomNavItem(
                              size: compactNav ? 46 : 52,
                              icon: CupertinoIcons.film,
                              activeIcon: CupertinoIcons.film_fill,
                              label: 'Drama',
                              active: effectiveIndex == 2,
                              isDark: isDark,
                              isScrubbing: _isScrubbing,
                              onTap: () => _handleItemTap(2),
                            ),
                          ),

             // Tab 3: Nobar (Watch Party & Komunitas)
                          Expanded(
                            child: _BottomNavItem(
                              size: compactNav ? 46 : 52,
                              icon: CupertinoIcons.play_rectangle,
                              activeIcon: CupertinoIcons.play_rectangle_fill,
                              label: 'Nobar',
                              active: effectiveIndex == 3,
                              isDark: isDark,
                              isScrubbing: _isScrubbing,
                              onTap: () => _handleItemTap(3),
                            ),
                          ),

             // Tab 4: Profil (with DecoratedAvatar & active ring)
                          Expanded(
                            child: _BottomProfileNavItem(
                              size: compactNav ? 46 : 52,
                              user: user,
                              label: 'Profil',
                              active: effectiveIndex == 4,
                              isDark: isDark,
                              isScrubbing: _isScrubbing,
                              onTap: () => _handleItemTap(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 8),

      // Separate Theme Toggle Bubble (Perfect Circle matching Telegram bottom bubbles)
            _ThemeToggleBubble(
                isDark: isDark,
                size: compactNav ? 54 : AppMetrics.navBarHeight),
          ],
        ),
      ),
    );
  }
}

/// Floating Companion Bubble for Quick Light/Dark Theme Switching
class _ThemeToggleBubble extends StatelessWidget {
  const _ThemeToggleBubble(
      {required this.isDark, this.size = AppMetrics.navBarHeight});

  final bool isDark;
  final double size;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      scaleDown: 0.88,
      onTap: () {
        HapticFeedback.mediumImpact();
        context.read<ThemeProvider>().toggle();
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceRaised98 : const Color(0xFAFFFFFF),
          shape: BoxShape.circle,
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : AppColors.ink.withValues(alpha: 0.08),
            width: AppMetrics.borderWidth,
          ),
          boxShadow:
              isDark ? AppMetrics.softShadow : AppMetrics.lightSoftShadow,
        ),
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            transitionBuilder: (child, animation) {
              return RotationTransition(
                turns: animation,
                child: ScaleTransition(
                  scale: animation,
                  child: child,
                ),
              );
            },
            child: Icon(
              isDark ? CupertinoIcons.moon_fill : CupertinoIcons.sun_max_fill,
              key: ValueKey<bool>(isDark),
              size: 26,
              color: AppColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    this.size = 52,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.isDark,
    required this.isScrubbing,
    required this.onTap,
  });

  final double size;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final bool isDark;
  final bool isScrubbing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      scaleDown: 0.90,
      onTap: onTap,
      child: Tooltip(
        message: label,
        child: Center(
          child: AnimatedScale(
            scale: active && isScrubbing ? 1.08 : 1.0,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: active
                    ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.30)
                    : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  active ? activeIcon : icon,
                  size: 26,
                  color: active
                      ? (isDark ? AppColors.primary : AppColors.amberDeep)
                      : (isDark ? Colors.white54 : AppColors.ink45),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomProfileNavItem extends StatelessWidget {
  const _BottomProfileNavItem({
    this.size = 52,
    required this.user,
    required this.label,
    required this.active,
    required this.isDark,
    required this.isScrubbing,
    required this.onTap,
  });

  final double size;
  final dynamic user;
  final String label;
  final bool active;
  final bool isDark;
  final bool isScrubbing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      scaleDown: 0.90,
      onTap: onTap,
      child: Tooltip(
        message: label,
        child: Center(
          child: AnimatedScale(
            scale: active && isScrubbing ? 1.08 : 1.0,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: active
                    ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.30)
                    : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: ValueListenableBuilder<AppUpdateModel?>(
                  valueListenable:
                      AppUpdateService.instance.availableUpdateNotifier,
                  builder: (context, update, _) {
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        DecoratedAvatar(
                          avatarUrl: user?.avatarUrl,
                          decorationUrl: user?.fullAvatarDecorationUrl ??
                              user?.avatarDecorationUrl,
                          decorationCode: user?.avatarDecorationCode,
                          radius: 15,
                          fallbackName: 'Profil',
                        ),
                        if (update != null)
                          Positioned(
                            top: -1,
                            right: -1,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: AppColors.error,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDark
                                      ? AppColors.chatBgDark
                                      : Colors.white,
                                  width: 1.2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

typedef IOSBottomNavBar = MokoBottomNavBar;
