import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../shared/widgets/bouncy_tap.dart';
import '../../services/universal_notification_service.dart';
import '../universal_notification_modal.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/app_metrics.dart';

/// Universal Notification Logo/Button ("Logo Notif Umum Universal")
/// Displays a bell icon with a real-time unread badge combining:
/// - Anime Comments (likes & replies)
/// - General Community Chat (mentions & replies)
class UniversalNotificationButton extends StatelessWidget {
  final double size;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? customOnTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? iconColor;

  const UniversalNotificationButton({
    super.key,
    this.size = 44,
    this.padding,
    this.customOnTap,
    this.backgroundColor,
    this.borderColor,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 5),
      child: ValueListenableBuilder<int>(
        valueListenable: UniversalNotificationService.instance.totalUnreadNotifier,
        builder: (context, totalUnread, _) {
          return Tooltip(
            message: totalUnread > 0 ? 'Notifikasi ($totalUnread baru)' : 'Notifikasi',
            child: BouncyTap(
              scaleDown: 0.88,
              onTap: () {
                if (customOnTap != null) {
                  customOnTap!();
                } else {
                  UniversalNotificationModal.show(context);
                }
              },
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: backgroundColor ??
                          (isDark
                              ? AppColors.darkSurfaceRaised
                              : Colors.white),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: borderColor ??
                            (isDark
                                ? Colors.white.withValues(alpha: 0.14)
                                : AppColors.ink.withValues(alpha: 0.08)),
                        width: AppMetrics.borderWidth,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.ink.withValues(
                            alpha: isDark ? 0.28 : 0.06,
                          ),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        totalUnread > 0
                            ? CupertinoIcons.bell_fill
                            : CupertinoIcons.bell,
                        size: AppMetrics.iconSize,
                        color: iconColor ?? (isDark ? Colors.white : AppColors.ink),
                      ),
                    ),
                  ),
                  if (totalUnread > 0)
                    Positioned(
                      top: -3,
                      right: -3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5.5,
                          vertical: 2,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 20,
                          minHeight: 20,
                        ),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white : AppColors.ink,
                          borderRadius: BorderRadius.circular(
                            AppMetrics.pillRadius,
                          ),
                          border: Border.all(
                            color: isDark
                                ? AppColors.chatChromeDark
                                : Colors.white,
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.ink.withValues(alpha: 0.28),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            totalUnread > 99 ? '99+' : '$totalUnread',
                            style: TextStyle(
                              color: isDark ? AppColors.ink : Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              height: 1.0,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

