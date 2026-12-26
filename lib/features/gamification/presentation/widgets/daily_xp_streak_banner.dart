import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/theme/app_metrics.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/providers/theme_provider.dart';
import '../../../../shared/widgets/bouncy_tap.dart';
import '../../../../shared/widgets/glass_container.dart';
import '../../../auth/presentation/login_screen.dart';
import '../../data/gamification_repository.dart';
import '../../data/models/leaderboard_user_model.dart';
import '../leaderboard_screen.dart';
import '../../../../shared/widgets/moko_dialogs.dart';

/// Aksen XP (identik dengan LevelXpCard) untuk tema Moko Bubble.
const Color _accent = AppColors.primary;
const Color _accentDeep = AppColors.coral;

class DailyXpStreakBanner extends StatefulWidget {
  final VoidCallback? onClaimSuccess;
  final bool compact;

  const DailyXpStreakBanner({
    super.key,
    this.onClaimSuccess,
    this.compact = false,
  });

  @override
  State<DailyXpStreakBanner> createState() => _DailyXpStreakBannerState();
}

class _DailyXpStreakBannerState extends State<DailyXpStreakBanner>
    with SingleTickerProviderStateMixin {
  XpSummaryModel? _summary;
  bool _isClaiming = false;
  bool _isFetching = false;
  bool _loadAttempted = false;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  static const List<int> _defaultRewards = [15, 20, 25, 30, 35, 40, 150];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
      value: 1.0,
    );

    _pulseAnimation = Tween<double>(begin: 0.985, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();

  // Sinkron dengan status login: muat ringkasan XP saat user masuk,
  // dan bersihkan cache saat user keluar.
    final auth = context.read<AuthProvider>();
    if (auth.isAuthenticated) {
      if (!_loadAttempted) _scheduleLoad();
    } else if (_summary != null || _loadAttempted) {
      _summary = null;
      _loadAttempted = false;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

 /// Menyalakan animasi "breathing" hanya bila motion diizinkan
 /// (hemat baterai & hormati reduce motion OS).
  void _syncPulse() {
    if (_motionAllowed && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!_motionAllowed && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 1.0;
    }
  }

 /// Load awal + auto-retry sekali setelah user login tanpa perlu rebuild manual.
  void _scheduleLoad() {
    _loadAttempted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadSummary();
    });
  }

  Future<void> _loadSummary() async {
    if (_isFetching) return;
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) return;

    _isFetching = true;
    XpSummaryModel? summary;
    try {
      summary = await GamificationRepository.instance.getXpSummary();
    } finally {
      _isFetching = false;
    }
    if (!mounted) return;

    setState(() {
      _summary = summary;
    });
    if (summary != null && auth.user != null && summary.xp != auth.user!.xp) {
      auth.refreshUser();
    }
  }

  Future<void> _claim() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      Navigator.push(
        context,
        CupertinoPageRoute(builder: (_) => const LoginScreen()),
      );
      return;
    }

    if (_isClaiming) return;
    setState(() => _isClaiming = true);
    HapticFeedback.mediumImpact();

    final res = await GamificationRepository.instance.claimDailyBonus();
    if (!mounted) return;
    setState(() => _isClaiming = false);

    if (res != null && res['success'] == true) {
      HapticFeedback.heavyImpact();
      final bonus = (res['bonus_amount'] as num?)?.toInt() ?? 25;
      final streak = (res['streak'] as num?)?.toInt() ?? 1;
      final isGrand = res['is_grand_bonus'] == true || streak % 7 == 0;

   // Refresh auth profile & summary
      await auth.refreshUser();
      await _loadSummary();
      widget.onClaimSuccess?.call();

      if (!mounted) return;
      _showSuccessDialog(bonus: bonus, streak: streak, isGrand: isGrand);
    } else {
      HapticFeedback.lightImpact();
      final msg = res?['error']?.toString() ??
          'Bonus harian sudah diklaim hari ini. Kembali lagi besok!';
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

  void _showSuccessDialog({
    required int bonus,
    required int streak,
    required bool isGrand,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => MokoAlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isGrand ? CupertinoIcons.gift_fill : CupertinoIcons.sparkles,
              color: isGrand ? AppColors.primary : AppColors.primary,
              size: 22,
            ),
            const SizedBox(width: 6),
            Text(isGrand ? 'HADIAH BESAR STREAK!' : 'Check-in Berhasil!'),
          ],
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  gradient: isGrand
                      ? const LinearGradient(
                          colors: [AppColors.primary, AppColors.primary],
                        )
                      : null,
                  color: isGrand ? null : AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                ),
                child: Text(
                  '+$bonus XP',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: isGrand ? Colors.white : AppColors.primary,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                isGrand
                    ? 'Luar biasa! Kamu berhasil mempertahankan streak selama 7 hari berturut-turut! Hadiah jackpot +$bonus XP telah masuk ke akunmu'
                    : 'Streak aktif: $streak Hari berturut-turut\nJaga streak-mu setiap hari agar mendapatkan Hadiah Besar +150 XP di Hari ke-7!',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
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
            child: const Text('Mantap!'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    final isLoggedIn = auth.isAuthenticated;
    final user = auth.user;

  // Hitung streak & cycle
    final streak = _summary?.streak ?? user?.streak ?? 0;
    final canClaim = !isLoggedIn || (_summary?.canClaimDaily ?? true);
    final rewards = _summary?.streakRewards.isNotEmpty == true
        ? _summary!.streakRewards
        : _defaultRewards;

  // Hari ke-berapa di dalam siklus 7 hari (1..7)
    int cycleDay = _summary?.streakCycleDay ?? 1;
    if (cycleDay < 1) cycleDay = 1;
    if (cycleDay > 7) cycleDay = 7;

    final todayReward = rewards[(cycleDay - 1).clamp(0, rewards.length - 1)];
    final tomorrowReward = rewards[cycleDay.clamp(0, rewards.length - 1)];
    final isGrandDay = cycleDay == 7;
    final level = _summary?.level ?? user?.level ?? 1;
    final celebrate = isLoggedIn && canClaim && isGrandDay;

    return GlassContainer(
      margin: const EdgeInsets.symmetric(
        horizontal: AppMetrics.pagePadding,
        vertical: 8,
      ),
      borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
      padding: const EdgeInsets.all(18),
      blur: 14,
      border: Border.all(
        color: celebrate ? _accent.withValues(alpha: 0.40) : _hairline(isDark),
        width: AppMetrics.borderWidth,
      ),
      boxShadow: isDark ? AppMetrics.softShadow : AppMetrics.lightSoftShadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(
            isDark: isDark,
            isLoggedIn: isLoggedIn,
            canClaim: canClaim,
            streak: streak,
            level: level,
            cycleDay: cycleDay,
            reward: todayReward,
            tomorrowReward: tomorrowReward,
            isGrandDay: isGrandDay,
          ),
          if (!widget.compact) ...[
            const SizedBox(height: 16),
            _buildWeekTracker(
              isDark: isDark,
              canClaim: canClaim,
              cycleDay: cycleDay,
              rewards: rewards,
            ),
          ],
          const SizedBox(height: 16),
          _buildAction(
            isDark: isDark,
            isLoggedIn: isLoggedIn,
            canClaim: canClaim,
            reward: todayReward,
            tomorrowReward: tomorrowReward,
            isGrandDay: isGrandDay,
          ),
        ],
      ),
    );
  }

 // ── Header: roomy icon bubble + title + clean streak/level pill ───────
  Widget _buildHeader({
    required bool isDark,
    required bool isLoggedIn,
    required bool canClaim,
    required int streak,
    required int level,
    required int cycleDay,
    required int reward,
    required int tomorrowReward,
    required bool isGrandDay,
  }) {
    final String subtitle;
    if (!isLoggedIn) {
      subtitle = 'Masuk untuk kumpulkan XP harian';
    } else if (!canClaim) {
      subtitle = 'Check-in selesai • besok +$tomorrowReward XP';
    } else if (isGrandDay) {
      subtitle = 'Hari ke-7 • jackpot +$reward XP';
    } else {
      subtitle = 'Hari ke-$cycleDay dari 7 • +$reward XP';
    }

    return Row(
      children: [
        _HeaderBubble(
          isDark: isDark,
          icon: isGrandDay && isLoggedIn && canClaim
              ? CupertinoIcons.gift_fill
              : CupertinoIcons.sparkles,
          highlighted: isLoggedIn && canClaim,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Check-in Harian',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: isDark ? Colors.white : AppColors.ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.25,
                  color: _muted(isDark),
                ),
              ),
            ],
          ),
        ),
        if (isLoggedIn && streak > 0) ...[
          const SizedBox(width: 8),
          _streakPill(isDark: isDark, streak: streak),
        ],
        const SizedBox(width: 6),
        _levelPill(isDark: isDark, level: level),
      ],
    );
  }

  Widget _streakPill({required bool isDark, required int streak}) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
        border: Border.all(
          color: _accent.withValues(alpha: 0.30),
          width: AppMetrics.borderWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(CupertinoIcons.flame_fill, size: 14, color: _accent),
          const SizedBox(width: 4),
          Text(
            '$streak',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: _accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _levelPill({required bool isDark, required int level}) {
    return BouncyTap(
      onTap: () => Navigator.push(
        context,
        CupertinoPageRoute(builder: (_) => const LeaderboardScreen()),
      ),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : AppColors.ink.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          border: Border.all(
            color: _hairline(isDark),
            width: AppMetrics.borderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.chart_bar_alt_fill,
              size: 14,
              color: _accent,
            ),
            const SizedBox(width: 5),
            Text(
              'Lv.$level',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

 // ── 7 hari: circular bubble tracker yang lega & bersih ─────────────────
  Widget _buildWeekTracker({
    required bool isDark,
    required bool canClaim,
    required int cycleDay,
    required List<int> rewards,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (index) {
        final dayNum = index + 1;
        final reward = rewards[index.clamp(0, rewards.length - 1)];
        final isClaimed = !canClaim ? dayNum <= cycleDay : dayNum < cycleDay;
        final isTarget = canClaim && dayNum == cycleDay;

        return Expanded(
          child: _DayBubble(
            isDark: isDark,
            dayNum: dayNum,
            reward: reward,
            isClaimed: isClaimed,
            isTarget: isTarget,
            isGrand: dayNum == 7,
            animate: _motionAllowed,
          ),
        );
      }),
    );
  }

 // ── CTA: klaim / sudah klaim / belum login ─────────────────────────────
  Widget _buildAction({
    required bool isDark,
    required bool isLoggedIn,
    required bool canClaim,
    required int reward,
    required int tomorrowReward,
    required bool isGrandDay,
  }) {
    if (!isLoggedIn) {
      return _pillCta(
        isDark: isDark,
        icon: CupertinoIcons.person_crop_circle_fill,
        label: 'Masuk untuk Klaim XP',
        onPressed: _claim,
      );
    }

    if (_isClaiming) {
      return _pillCta(
        isDark: isDark,
        icon: CupertinoIcons.sparkles,
        label: 'Mengklaim...',
        accent: true,
        loading: true,
      );
    }

    if (!canClaim) {
      return _pillStatus(
        isDark: isDark,
        label: 'Sudah check-in • besok +$tomorrowReward XP',
      );
    }

    final button = _pillCta(
      isDark: isDark,
      icon: isGrandDay ? CupertinoIcons.gift_fill : CupertinoIcons.sparkles,
      label: 'Klaim +$reward XP',
      onPressed: _claim,
      accent: true,
      grand: isGrandDay,
    );

    if (isGrandDay && _motionAllowed) {
      return ScaleTransition(scale: _pulseAnimation, child: button);
    }
    return button;
  }


  Widget _pillCta({
    required bool isDark,
    required String label,
    required IconData icon,
    VoidCallback? onPressed,
    bool accent = false,
    bool grand = false,
    bool loading = false,
  }) {
    final enabled = onPressed != null && !loading;
    final fill = isDark ? Colors.white : AppColors.ink;
    final fg = accent ? Colors.white : (isDark ? AppColors.ink : Colors.white);
    final sheen = accent || !isDark ? Colors.white : AppColors.ink;
    final glow = accent ? _accent : AppColors.ink;

    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 15,
            height: 15,
            child: CupertinoActivityIndicator(radius: 7.5, color: fg),
          )
        else
          Icon(icon, size: 16, color: fg),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.1,
              color: fg,
            ),
          ),
        ),
      ],
    );

    return BouncyTap(
      onTap: enabled ? onPressed : null,
      haptic: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.6,
        child: Container(
          height: AppMetrics.controlHeight,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: accent ? null : fill,
            gradient: accent
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: grand
                        ? const [_accentDeep, _accent]
                        : const [_accent, _accentDeep],
                  )
                : null,
            borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: glow.withValues(alpha: accent ? 0.28 : 0.18),
                      blurRadius: 8,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          sheen.withValues(alpha: 0.18),
                          sheen.withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 0.6],
                      ),
                    ),
                  ),
                ),
              ),
              Center(child: content),
            ],
          ),
        ),
      ),
    );
  }


  Widget _pillStatus({required bool isDark, required String label}) {
    return Container(
      height: AppMetrics.controlHeight,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.07)
            : AppColors.ink.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
        border: Border.all(
          color: _hairline(isDark),
          width: AppMetrics.borderWidth,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            CupertinoIcons.checkmark_alt,
            size: 16,
            color: AppColors.success,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white70 : AppColors.ink87,
              ),
            ),
          ),
        ],
      ),
    );
  }

 // ── Helpers ────────────────────────────────────────────────────────────
  bool get _motionAllowed {
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return !reduceMotion && ThemeProvider.instance.isAnimationEnabled;
  }

  static Color _hairline(bool isDark) => isDark
      ? Colors.white.withValues(alpha: 0.10)
      : AppColors.ink.withValues(alpha: 0.07);

  static Color _muted(bool isDark) =>
      isDark ? Colors.white60 : AppColors.ink54;
}

/// Circular day bubble yang rapi dan lega (tidak padat).
class _DayBubble extends StatelessWidget {
  const _DayBubble({
    required this.isDark,
    required this.dayNum,
    required this.reward,
    required this.isClaimed,
    required this.isTarget,
    required this.isGrand,
    required this.animate,
  });

  final bool isDark;
  final int dayNum;
  final int reward;
  final bool isClaimed;
  final bool isTarget;
  final bool isGrand;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final Color captionColor;
    final Color bg;
    final Color border;
    final Widget center;

    if (isTarget) {
      captionColor = _accent;
      bg = _accent;
      border = _accent;
      center = Icon(
        isGrand ? CupertinoIcons.gift_fill : CupertinoIcons.flame_fill,
        size: 16,
        color: Colors.white,
      );
    } else if (isClaimed) {
      captionColor = AppColors.success;
      bg = AppColors.success.withValues(alpha: isDark ? 0.18 : 0.12);
      border = AppColors.success.withValues(alpha: 0.40);
      center = const Icon(
        CupertinoIcons.checkmark_alt,
        size: 16,
        color: AppColors.success,
      );
    } else if (isGrand) {
      captionColor = _accent;
      bg = _accent.withValues(alpha: isDark ? 0.14 : 0.10);
      border = _accent.withValues(alpha: 0.35);
      center = const Icon(CupertinoIcons.gift, size: 16, color: _accent);
    } else {
      captionColor = isDark ? Colors.white54 : AppColors.ink45;
      bg = isDark
          ? Colors.white.withValues(alpha: 0.06)
          : AppColors.ink.withValues(alpha: 0.04);
      border = isDark
          ? Colors.white.withValues(alpha: 0.10)
          : AppColors.ink.withValues(alpha: 0.08);
      center = Text(
        '+$reward',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isDark ? Colors.white60 : AppColors.ink54,
        ),
      );
    }

    return Semantics(
      label: 'Hari $dayNum, $reward XP',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: animate ? const Duration(milliseconds: 220) : Duration.zero,
            curve: Curves.easeOutCubic,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isTarget ? null : bg,
              gradient: isTarget
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_accent, _accentDeep],
                    )
                  : null,
              shape: BoxShape.circle,
              border: Border.all(
                color: border,
                width: isTarget ? 1.5 : AppMetrics.borderWidth,
              ),
              boxShadow: isTarget
                  ? [
                      BoxShadow(
                        color: _accent.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Center(child: center),
          ),
          const SizedBox(height: 6),
          Text(
            'H$dayNum',
            style: TextStyle(
              fontSize: 11,
              fontWeight: isTarget ? FontWeight.w800 : FontWeight.w600,
              color: captionColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular badge bubble di kiri judul.
class _HeaderBubble extends StatelessWidget {
  const _HeaderBubble({
    required this.isDark,
    required this.icon,
    required this.highlighted,
  });

  final bool isDark;
  final IconData icon;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: highlighted
              ? const [_accent, _accentDeep]
              : [
                  isDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : AppColors.ink.withValues(alpha: 0.08),
                  isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : AppColors.ink.withValues(alpha: 0.04),
                ],
        ),
        boxShadow: highlighted
            ? [
                BoxShadow(
                  color: _accent.withValues(alpha: 0.30),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Icon(
        icon,
        size: 20,
        color: highlighted
            ? Colors.white
            : (isDark ? Colors.white70 : AppColors.ink54),
      ),
    );
  }
}
