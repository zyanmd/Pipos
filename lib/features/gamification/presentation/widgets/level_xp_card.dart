import 'package:flutter/cupertino.dart';
import '../../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/widgets/glass_container.dart';
import '../../../auth/data/models/user_model.dart';
import '../../data/gamification_repository.dart';
import '../leaderboard_screen.dart';
import '../../../../shared/widgets/moko_dialogs.dart';

class LevelXpCard extends StatefulWidget {
  final UserModel? user;
  final VoidCallback? onXpUpdated;
  final bool compact;

  const LevelXpCard({
    super.key,
    this.user,
    this.onXpUpdated,
    this.compact = false,
  });

  @override
  State<LevelXpCard> createState() => _LevelXpCardState();
}

class _LevelXpCardState extends State<LevelXpCard> {
  bool _isClaiming = false;

  Future<void> _claimDailyBonus() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) return;

    setState(() => _isClaiming = true);
    HapticFeedback.mediumImpact();

    final res = await GamificationRepository.instance.claimDailyBonus();
    if (!mounted) return;
    setState(() => _isClaiming = false);

    if (res != null && res['success'] == true) {
      HapticFeedback.heavyImpact();
      final bonus = res['bonus_amount'] ?? 25;
      final streak = res['streak'] ?? 1;

      // Refresh auth profile
      await auth.refreshUser();
      widget.onXpUpdated?.call();

      if (!mounted) return;
      _showClaimSuccessDialog(bonus as int, streak as int);
    } else {
      HapticFeedback.lightImpact();
      final msg = res?['error']?.toString() ?? 'Bonus harian sudah diklaim hari ini!';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppMetrics.tileRadius)),
          content: Text(msg),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showClaimSuccessDialog(int bonus, int streak) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => MokoAlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(CupertinoIcons.sparkles, color: AppColors.primary, size: 20),
            SizedBox(width: 6),
            Text('Check-in Berhasil!'),
          ],
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '+$bonus XP',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Streak Aktif: $streak Hari berturut-turut\nJaga streak-mu untuk bonus XP lebih besar besok!',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : AppColors.ink87,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        actions: [
          MokoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keren!'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final authUser = context.watch<AuthProvider>().user;
    final user = widget.user ?? authUser;

    if (user == null) return const SizedBox.shrink();

    final level = user.level;
    final rank = user.displayRank;
    final currentLevelXp = user.currentLevelProgressXp;
    final spanXp = user.currentLevelSpanXp;
    final progress = user.levelProgressFraction;
    final streak = user.streak;

    if (widget.compact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
          borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
          border: Border.all(
            color: isDark ? Colors.white10 : AppColors.ink.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            // Level Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.coral],
                ),
                borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
              ),
              child: Text(
                'Lv. $level',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              rank,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.ink87,
              ),
            ),
            const Spacer(),
            Text(
              '${user.xp} XP',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white70 : AppColors.ink54,
              ),
            ),
          ],
        ),
      );
    }

    return GlassContainer(
      borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
      padding: const EdgeInsets.all(16),
      blur: 10,
      border: Border.all(
        color: isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.ink.withValues(alpha: 0.06),
        width: 0.6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            // ── TOP ROW: LEVEL BADGE, RANK, & STREAK ──
            Row(
              children: [
                // Level Pill Badge (Apple Vibrant Gradient)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.error],
                    ),
                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(CupertinoIcons.bolt_fill, size: 12, color: Colors.white),
                      const SizedBox(width: 3.5),
                      Text(
                        'Lv. $level',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),

                // Rank Title
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rank,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: isDark ? Colors.white : AppColors.darkSurface,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Pangkat Petualang',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                      ),
                    ],
                  ),
                ),

                // Streak Pill
                if (streak > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: isDark ? 0.15 : 0.1),
                      borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.3),
                        width: 0.7,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(CupertinoIcons.flame_fill, size: 12, color: AppColors.coral),
                        const SizedBox(width: 4),
                        Text(
                          '$streak Hari',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 14),

            // ── PROGRESS BAR ──
            ClipRRect(
              borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
              child: Stack(
                children: [
                  Container(
                    height: 8,
                    width: double.infinity,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : AppColors.ink.withValues(alpha: 0.06),
                  ),
                  FractionallySizedBox(
                    widthFactor: progress,
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.coral],
                        ),
                        borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 7),

            // XP labels
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$currentLevelXp / $spanXp XP',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white70 : AppColors.ink87,
                  ),
                ),
                Text(
                  'Total: ${user.xp} XP',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            Divider(
              height: 1,
              thickness: 0.6,
              color: isDark ? Colors.white10 : AppColors.ink.withValues(alpha: 0.06),
            ),
            const SizedBox(height: 10),

            // ── ACTION BUTTONS: LEADERBOARD & CLAIM DAILY ──
            Row(
              children: [
                // Tombol Papan Peringkat (Leaderboard)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.push(
                        context,
                        CupertinoPageRoute(
                          builder: (_) => const LeaderboardScreen(),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : AppColors.ink.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                        border: Border.all(
                          color: isDark ? Colors.white12 : AppColors.ink12,
                          width: 0.6,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            CupertinoIcons.rosette,
                            size: 16,
                            color: isDark ? Colors.white : AppColors.ink87,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Papan Peringkat',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: isDark ? Colors.white : AppColors.ink87,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                // Tombol Check-in Harian
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _isClaiming ? null : _claimDailyBonus,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary.withValues(alpha: isDark ? 0.25 : 0.15),
                          AppColors.coral.withValues(alpha: isDark ? 0.20 : 0.12),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.4),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isClaiming)
                          const CupertinoActivityIndicator(radius: 7)
                        else
                          const Icon(
                            CupertinoIcons.gift_fill,
                            size: 14,
                            color: AppColors.primary,
                          ),
                        const SizedBox(width: 5),
                        const Text(
                          'Klaim Harian',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
  }
}
