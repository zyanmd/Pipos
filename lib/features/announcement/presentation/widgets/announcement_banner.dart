import 'package:flutter/cupertino.dart';
import '../../../../core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../shared/widgets/glass_container.dart';
import '../../data/models/announcement_model.dart';
import '../../data/announcement_repository.dart';
import '../app_features_screen.dart';
import '../../../../core/theme/app_metrics.dart';
import '../../../../shared/widgets/bouncy_tap.dart';
import '../../../../shared/widgets/bubble_decorations.dart';

/// Clean Apple iOS HIG announcement banner widget and detail modal.
/// Fetches active announcements from `/api/announcements` and displays them
/// on Anime, Komik, Anime 18, and Komik 18 screens.
class AnnouncementBanner extends StatefulWidget {
  final EdgeInsetsGeometry? margin;

  const AnnouncementBanner({
    super.key,
    this.margin,
  });

 /// Push-alert fallback announcement if any.
  static AnnouncementModel? latestAnnouncement;

 /// Memeriksa apakah ada pengumuman baru yang belum pernah muncul di popup dialog,
 /// jika ada maka otomatis tampilkan popup dialog iOS yang elegan.
  static Future<void> checkAndShowNewAnnouncementPopup(BuildContext context) async {
    try {
      final repo = AnnouncementRepository.instance;
   // Pastikan data pengumuman aktif sudah termuat
      if (repo.announcements.value.isEmpty) {
        await repo.fetchActiveAnnouncements();
      }
      final item = await repo.getUnseenPopupAnnouncement();
      if (item != null && context.mounted) {
        showNewAnnouncementPopup(context, item);
      }
    } catch (e) {
      debugPrint('[Announcement] Gagal checkAndShowNewAnnouncementPopup: $e');
    }
  }

 /// Menampilkan popup dialog pengumuman baru bergaya Apple iOS Frosted Card
  static void showNewAnnouncementPopup(BuildContext context, AnnouncementModel item) {
    AnnouncementRepository.instance.markPopupAsSeen(item.id);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? Colors.white : AppColors.ink;
    final cardBg = isDark ? AppColors.darkSurfaceAlt : Colors.white;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: AppColors.ink.withValues(alpha: 0.65),
      transitionDuration: const Duration(milliseconds: 320),
      transitionBuilder: (context, anim, secondaryAnim, child) {
        final curve = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return ScaleTransition(
          scale: curve,
          child: FadeTransition(opacity: anim, child: child),
        );
      },
      pageBuilder: (ctx, anim, secondaryAnim) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: MediaQuery.of(ctx).size.width * 0.88,
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
                border: Border.all(
                  color: isDark ? Colors.white12 : AppColors.ink.withValues(alpha: 0.08),
                  width: AppMetrics.borderWidth,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.ink.withValues(alpha: isDark ? 0.5 : 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
         // Icon Header Glowing Circle
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(
                        CupertinoIcons.speaker_2_fill,
                        size: 28,
                        color: primaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

         // Badge Tag
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    ),
                    child: Text(
                      item.badge.isNotEmpty ? item.badge.toUpperCase() : 'PENGUMUMAN BARU',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: isDark ? Colors.white70 : AppColors.ink87,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

         // Title
                  Text(
                    item.title,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(height: 10),

         // Content (Scrollable if long)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Text(
                        item.content,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          height: 1.5,
                          color: isDark ? Colors.white70 : AppColors.ink87,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

         // Action Button 1: External URL (if any)
                  if (item.actionUrl != null && item.actionUrl!.isNotEmpty) ...[
                    BubbleButton(
                      label: item.actionLabel ?? 'Buka Tautan',
                      expanded: true,
                      onPressed: () async {
                        HapticFeedback.lightImpact();
                        Navigator.pop(ctx);
                        final uri = Uri.tryParse(item.actionUrl!);
                        if (uri != null) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                  ],

         // Action Button 2: Jelajahi Semua Fitur Aplikasi
                  BubbleButton(
                    label: 'Jelajahi Semua Fitur',
                    icon: CupertinoIcons.sparkles,
                    variant: BubbleButtonVariant.secondary,
                    expanded: true,
                    height: 46,
                    fontSize: 14,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        CupertinoPageRoute(builder: (_) => const AppFeaturesScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 6),

         // Action Button 3: Dismiss "Mengerti"
                  BubbleButton(
                    label: 'Mengerti, Tutup',
                    variant: BubbleButtonVariant.ghost,
                    expanded: true,
                    height: 42,
                    fontSize: 13,
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

 /// Shows the full announcement detail modal sheet.
  static void showDetail(BuildContext context, AnnouncementModel item) {
    latestAnnouncement = item;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.primary : Colors.white,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppMetrics.sheetRadius),
            ),
            border: Border(
              top: BorderSide(
                color: isDark ? Colors.white12 : AppColors.ink12,
                width: AppMetrics.borderWidth,
              ),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(ctx).padding.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
       // iOS Drag Handle
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : AppColors.ink12,
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  ),
                ),
              ),
              const SizedBox(height: 16),

       // Badge & Close
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white12
                          : AppColors.ink.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    ),
                    child: Text(
                      item.badge.toUpperCase(),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: isDark ? Colors.white70 : AppColors.ink87,
                      ),
                    ),
                  ),
                  BubbleIconButton(
                    icon: CupertinoIcons.xmark,
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),

       // Title
              Text(
                item.title,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: isDark ? Colors.white : AppColors.ink87,
                ),
              ),
              const SizedBox(height: 10),

       // Content
              Text(
                item.content,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: isDark ? Colors.white70 : AppColors.ink54,
                ),
              ),

              if (item.actionUrl != null && item.actionUrl!.isNotEmpty) ...[
                const SizedBox(height: 22),
                BubbleButton(
                  label: item.actionLabel ?? 'Buka Tautan',
                  expanded: true,
                  onPressed: () async {
                    HapticFeedback.lightImpact();
                    final uri = Uri.tryParse(item.actionUrl!);
                    if (uri != null) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                ),
              ],

              const SizedBox(height: 10),
       // Tombol Lihat Semua Fitur Aplikasi
              BubbleButton(
                label: 'Semua Fitur Aplikasi',
                icon: CupertinoIcons.sparkles,
                variant: BubbleButtonVariant.secondary,
                expanded: true,
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    CupertinoPageRoute(builder: (_) => const AppFeaturesScreen()),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  State<AnnouncementBanner> createState() => _AnnouncementBannerState();
}

class _AnnouncementBannerState extends State<AnnouncementBanner> {
  final _repo = AnnouncementRepository.instance;

  @override
  void initState() {
    super.initState();
    _repo.fetchActiveAnnouncements();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ValueListenableBuilder<List<AnnouncementModel>>(
      valueListenable: _repo.announcements,
      builder: (context, _, __) {
        final visible = _repo.visibleAnnouncements;
        final item = visible.isNotEmpty ? visible.first : AnnouncementBanner.latestAnnouncement;
        if (item == null) return const SizedBox.shrink();

        return Padding(
          padding: widget.margin ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: BouncyTap(
            scaleDown: 0.98,
            onTap: () {
              HapticFeedback.lightImpact();
              AnnouncementBanner.showDetail(context, item);
            },
            child: GlassContainer(
              borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
              blur: 10,
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.15)
                    : AppColors.ink.withValues(alpha: 0.08),
                width: AppMetrics.borderWidth,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
          // Megaphone Icon Bubble
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.10)
                            : AppColors.ink.withValues(alpha: 0.06),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          CupertinoIcons.speaker_2_fill,
                          size: 18,
                          color: isDark ? Colors.white : AppColors.ink87,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

          // Title + preview text
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              if (item.badge.isNotEmpty) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.12)
                                        : AppColors.ink.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(
                                      AppMetrics.pillRadius,
                                    ),
                                  ),
                                  child: Text(
                                    item.badge
                                        .replaceAll(
                                            RegExp(
                                                r'[\u{1F300}-\u{1F9FF}\u{2600}-\u{26FF}\u{2700}-\u{27BF}]',
                                                unicode: true,
                                            ),
                                            '',
                                        )
                                        .trim()
                                        .toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.3,
                                      color: isDark
                                          ? Colors.white70
                                          : AppColors.ink87,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 7),
                              ],
                              Expanded(
                                child: Text(
                                  item.title
                                      .replaceAll(
                                          RegExp(
                                              r'[\u{1F300}-\u{1F9FF}\u{2600}-\u{26FF}\u{2700}-\u{27BF}]',
                                              unicode: true,
                                          ),
                                          '',
                                      )
                                      .trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                    color:
                                        isDark ? Colors.white : AppColors.ink87,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.content.replaceAll(RegExp(r'\s+'), ' ').trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.3,
                              color: isDark
                                  ? Colors.white60
                                  : AppColors.ink.withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),

          // Circular Dismiss button
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _repo.dismissAnnouncement(item.id);
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : AppColors.ink.withValues(alpha: 0.05),
                        ),
                        child: Center(
                          child: Icon(
                            CupertinoIcons.xmark,
                            size: 14,
                            color: isDark ? Colors.white60 : AppColors.ink45,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

