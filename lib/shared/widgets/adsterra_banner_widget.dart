import 'package:flutter/cupertino.dart';
import '../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/adsterra_service.dart';
import '../../core/constants/app_colors.dart';

/// Banner iklan sponsor Adsterra elegan bergaya Apple Monochrome (Moko).
/// Nyaman dilihat, tidak mengganggu jalannya tontonan video.
class AdsterraBannerWidget extends StatefulWidget {
  final EdgeInsetsGeometry margin;
  final bool isDismissible;

  const AdsterraBannerWidget({
    super.key,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    this.isDismissible = true,
  });

  @override
  State<AdsterraBannerWidget> createState() => _AdsterraBannerWidgetState();
}

class _AdsterraBannerWidgetState extends State<AdsterraBannerWidget> {
  bool _isDismissed = false;

  @override
  Widget build(BuildContext context) {
    if (_isDismissed) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.chatChromeDark : Colors.white;
    final borderColor = isDark ? AppColors.hairlineDark : AppColors.hairlineLight;
    final badgeBg = isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.ink.withValues(alpha: 0.06);
    final textColor = isDark ? Colors.white : AppColors.darkSurface;
    final subtextColor = isDark ? Colors.white60 : AppColors.ink54;

    return Container(
      margin: widget.margin,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
        border: Border.all(color: borderColor, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: isDark ? 0.3 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          onTap: () {
            HapticFeedback.lightImpact();
            AdsterraService.openSmartlink();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                // Icon / Badge Sponsor
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                    border: Border.all(color: borderColor, width: 0.5),
                  ),
                  child: Center(
                    child: Icon(
                      CupertinoIcons.sparkles,
                      size: 20,
                      color: textColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Text Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withValues(alpha: 0.12) : AppColors.ink.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                            ),
                            child: Text(
                              'SPONSOR',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                color: textColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Dukung Server Animeverse',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Kunjungi penawaran dari sponsor untuk menjaga server tetap gratis.',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: subtextColor,
                          height: 1.25,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // CTA Action Button
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white : AppColors.ink,
                    borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Buka',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.ink : Colors.white,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        CupertinoIcons.arrow_up_right,
                        size: 12,
                        color: isDark ? AppColors.ink : Colors.white,
                      ),
                    ],
                  ),
                ),
                if (widget.isDismissible) ...[
                  const SizedBox(width: 4),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _isDismissed = true;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Icon(
                        CupertinoIcons.xmark,
                        size: 14,
                        color: subtextColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
