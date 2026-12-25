import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/user_decor_resolver.dart';
import '../../../../core/theme/app_metrics.dart';
import '../../../../shared/providers/auth_provider.dart';
import '../../../../shared/widgets/glass_container.dart';
import '../../../../shared/widgets/app_bars.dart';
import '../../../../shared/widgets/bouncy_tap.dart';
import '../../../../shared/widgets/bubble_decorations.dart';
import '../../../../shared/widgets/decorated_avatar.dart';
import '../../../../shared/widgets/user_profile_card_modal.dart';
import '../data/gamification_repository.dart';
import '../data/models/leaderboard_user_model.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  String _selectedPeriod = 'all'; // 'all', 'monthly', 'weekly'
  bool _isLoading = true;
  String? _error;
  List<LeaderboardUserModel> _users = [];
  LeaderboardUserModel? _myRank;

  @override
  void initState() {
    super.initState();
    _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final res = await GamificationRepository.instance.getLeaderboard(
      period: _selectedPeriod,
      limit: 20,
    );

    if (!mounted) return;

    if (res != null) {
      setState(() {
        _users = res.users.take(20).toList();
        _myRank = res.myRank;
        _isLoading = false;
      });
    } else {
      setState(() {
        _error = 'Gagal memuat papan peringkat';
        _isLoading = false;
      });
    }
  }

  void _onPeriodChanged(String period) {
    if (_selectedPeriod == period) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedPeriod = period);
    _loadLeaderboard();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUserId = context.watch<AuthProvider>().user?.id;

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FloatingBubbleAppBar(
          title: 'Papan Peringkat',
          actions: [
            BubbleIconButton(
              icon: CupertinoIcons.arrow_clockwise,
              tooltip: 'Muat ulang',
              onPressed: () {
                HapticFeedback.lightImpact();
                _loadLeaderboard();
              },
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
       // ── 1. SEGMENTED PERIOD TABS (Apple Bubble Pill Style) ──
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: _buildPeriodSelector(isDark),
              ),

      // ── 2. CONTENT (PODIUM + LIST) ──
            Expanded(
              child: _isLoading
                  ? const Center(child: CupertinoActivityIndicator(radius: 14))
                  : _error != null
                      ? _buildErrorView(isDark)
                      : _users.isEmpty
                          ? _buildEmptyView(isDark)
                          : RefreshIndicator(
                              onRefresh: _loadLeaderboard,
                              color: const Color(0xFFFF9500),
                              child: CustomScrollView(
                                physics: const AlwaysScrollableScrollPhysics(
                                  parent: BouncingScrollPhysics(),
                                ),
                                slivers: [
                 // Top 3 Podium
                                  if (_users.length >= 3)
                                    SliverToBoxAdapter(
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                                        child: _buildPodium(isDark),
                                      ),
                                    ),

                 // List Header
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                                      child: Row(
                                        children: [
                                          Text(
                                            _users.length >= 3 ? 'Peringkat Lainnya' : 'Daftar Peringkat',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                              letterSpacing: 0.1,
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            '${_users.length} Petualang',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: isDark ? Colors.white38 : Colors.black38,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                 // Ranked List
                                  SliverPadding(
                                    padding: EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      _myRank != null ? 100 : 32,
                                    ),
                                    sliver: SliverList(
                                      delegate: SliverChildBuilderDelegate(
                                        (context, index) {
                                          final listStartIndex = _users.length >= 3 ? 3 : 0;
                                          final actualIndex = listStartIndex + index;
                                          if (actualIndex >= _users.length) return null;

                                          final user = _users[actualIndex];
                                          final isMe = currentUserId != null && currentUserId == user.id;

                                          return _buildRankListItem(user, actualIndex + 1, isDark, isMe);
                                        },
                                        childCount: _users.length >= 3 ? _users.length - 3 : _users.length,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
            ),

      // ── 3. STICKY BOTTOM HUD ("Peringkat Kamu") ──
            if (_myRank != null && !_isLoading)
              _buildMyRankBottomHud(_myRank!, isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPeriodSelector(bool isDark) {
    const periods = [
      (key: 'all', label: 'Semua Waktu', icon: CupertinoIcons.sparkles),
      (key: 'monthly', label: 'Bulan Ini', icon: CupertinoIcons.calendar),
      (key: 'weekly', label: 'Minggu Ini', icon: CupertinoIcons.flame_fill),
    ];

    final containerBg = isDark ? const Color(0xFF18181E) : Colors.white;

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: containerBg,
        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.black.withValues(alpha: 0.08),
          width: AppMetrics.borderWidth,
        ),
        boxShadow: isDark ? null : AppMetrics.lightSoftShadow,
      ),
      child: Row(
        children: periods.map((p) {
          final isSelected = _selectedPeriod == p.key;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _onPeriodChanged(p.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark ? Colors.white : Colors.black)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.10),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          p.icon,
                          size: 14,
                          color: isSelected
                              ? (isDark ? Colors.black : Colors.white)
                              : (isDark ? Colors.white54 : Colors.black45),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            p.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                              letterSpacing: -0.2,
                              color: isSelected
                                  ? (isDark ? Colors.black : Colors.white)
                                  : (isDark ? Colors.white60 : Colors.black54),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildPodium(bool isDark) {
    final first = _users[0];
    final second = _users[1];
    final third = _users[2];

    return BubbleCard(
      padding: const EdgeInsets.fromLTRB(12, 22, 12, 18),
      radius: AppMetrics.sheetRadius,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
     // #2 Silver (Left)
          Expanded(
            child: _buildPodiumColumn(
              user: second,
              rank: 2,
              height: 124,
              badgeColor: const Color(0xFF9E9E9E),
              gradientColors: [const Color(0xFFB0B0B8), const Color(0xFF8E8E93)],
              isDark: isDark,
            ),
          ),
          const SizedBox(width: 8),

     // #1 Gold (Center, Highest)
          Expanded(
            child: _buildPodiumColumn(
              user: first,
              rank: 1,
              height: 156,
              badgeColor: const Color(0xFFFF9500),
              gradientColors: [const Color(0xFFFFB300), const Color(0xFFFF8F00)],
              isCenter: true,
              isDark: isDark,
            ),
          ),
          const SizedBox(width: 8),

     // #3 Bronze (Right)
          Expanded(
            child: _buildPodiumColumn(
              user: third,
              rank: 3,
              height: 108,
              badgeColor: const Color(0xFFCD7F32),
              gradientColors: [const Color(0xFFD78848), const Color(0xFFB86B28)],
              isDark: isDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPodiumColumn({
    required LeaderboardUserModel user,
    required int rank,
    required double height,
    required Color badgeColor,
    required List<Color> gradientColors,
    bool isCenter = false,
    required bool isDark,
  }) {
    final decor = UserDecorResolver.instance.get(user.username);
    final avatarUrl = decor?.avatarUrl ?? user.avatarUrl;
    final decorUrl = decor?.decorationUrl ?? user.fullAvatarDecorationUrl;
    final decorCode = decor?.decorationCode ?? user.avatarDecorationCode;

    return BouncyTap(
      scaleDown: 0.96,
      onTap: () {
        HapticFeedback.lightImpact();
        showUserProfileCard(context, username: user.username);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
     // Crown / Medal Icon
          if (isCenter)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              child: const Text('👑', style: TextStyle(fontSize: 24)),
            )
          else
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              child: Text(rank == 2 ? '🥈' : '🥉', style: const TextStyle(fontSize: 18)),
            ),

     // Avatar
          DecoratedAvatar(
            avatarUrl: avatarUrl,
            decorationUrl: decorUrl,
            decorationCode: decorCode,
            decorationScale: decor?.decorationScale ?? 1.0,
            offsetX: decor?.decorationOffsetX ?? 0,
            offsetY: decor?.decorationOffsetY ?? 0,
            fallbackName: user.username,
            radius: isCenter ? 30 : 25,
          ),
          const SizedBox(height: 8),

     // Username
          Text(
            user.username,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isCenter ? 14 : 12.5,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : Colors.black,
            ),
          ),
          const SizedBox(height: 4),

     // Level Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
            ),
            child: Text(
              'Lv. ${user.level}',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
            ),
          ),
          const SizedBox(height: 10),

     // Podium Pedestal
          Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  gradientColors[0].withValues(alpha: isDark ? 0.35 : 0.22),
                  gradientColors[1].withValues(alpha: isDark ? 0.14 : 0.08),
                ],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppMetrics.cardRadius),
                bottom: Radius.circular(14),
              ),
              border: Border.all(
                color: badgeColor.withValues(alpha: 0.42),
                width: AppMetrics.borderWidth,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
        // Rank number
                Container(
                  width: isCenter ? 36 : 30,
                  height: isCenter ? 36 : 30,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: badgeColor.withValues(alpha: 0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      '$rank',
                      style: TextStyle(
                        fontSize: isCenter ? 16 : 14,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

        // XP Amount
                Text(
                  '${user.xp} XP',
                  style: TextStyle(
                    fontSize: isCenter ? 12.5 : 11.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),

        // Rank Title
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    user.rank,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRankListItem(LeaderboardUserModel user, int rank, bool isDark, bool isMe) {
    final decor = UserDecorResolver.instance.get(user.username);
    final avatarUrl = decor?.avatarUrl ?? user.avatarUrl;
    final decorUrl = decor?.decorationUrl ?? user.fullAvatarDecorationUrl;
    final decorCode = decor?.decorationCode ?? user.avatarDecorationCode;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: BubbleCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        radius: AppMetrics.cardRadius,
        color: isMe
            ? (const Color(0xFFFF9500).withValues(alpha: isDark ? 0.16 : 0.08))
            : null,
        borderColor: isMe
            ? const Color(0xFFFF9500).withValues(alpha: 0.45)
            : null,
        onTap: () {
          HapticFeedback.lightImpact();
          showUserProfileCard(context, username: user.username);
        },
        child: Row(
          children: [
      // Rank Number Pill
            SizedBox(
              width: 34,
              child: Text(
                '#$rank',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
            ),
            const SizedBox(width: 4),

      // Decorated Avatar
            DecoratedAvatar(
              avatarUrl: avatarUrl,
              decorationUrl: decorUrl,
              decorationCode: decorCode,
              decorationScale: decor?.decorationScale ?? 1.0,
              offsetX: decor?.decorationOffsetX ?? 0,
              offsetY: decor?.decorationOffsetY ?? 0,
              fallbackName: user.username,
              radius: 22,
            ),
            const SizedBox(width: 12),

      // Username & Rank Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          user.username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                      if (user.verifiedBadge) ...[
                        const SizedBox(width: 5),
                        const Icon(CupertinoIcons.checkmark_seal_fill, size: 15, color: Color(0xFFFFB43A)),
                      ],
                      if (isMe) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF9500),
                            borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                          ),
                          child: const Text(
                            'KAMU',
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                        ),
                        child: Text(
                          'Lv. ${user.level}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          user.rank,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

      // Total XP Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(CupertinoIcons.bolt_fill, size: 13, color: Color(0xFFFF9500)),
                  const SizedBox(width: 4),
                  Text(
                    '${user.xp}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyRankBottomHud(LeaderboardUserModel myRank, bool isDark) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.of(context).padding.bottom + 14),
      decoration: BoxDecoration(
        color: (isDark ? const Color(0xFF1A1A22) : Colors.white).withValues(alpha: 0.96),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppMetrics.sheetRadius)),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black12,
          width: AppMetrics.borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 8,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
     // Rank Position Circle
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF9500), Color(0xFFFF5E3A)],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF9500).withValues(alpha: 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Text(
                '#${myRank.rankPosition}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

     // Info
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Peringkat Kamu',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF9500).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      ),
                      child: Text(
                        'Lv. ${myRank.level}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFFF9500),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  myRank.rank,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  ),
                ),
              ],
            ),
          ),

     // Total XP
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
            ),
            child: Text(
              '${myRank.xp} XP',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyView(bool isDark) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05),
            ),
            child: Icon(CupertinoIcons.rosette, size: 38, color: isDark ? Colors.white38 : Colors.black38),
          ),
          const SizedBox(height: 14),
          Text(
            'Belum ada data peringkat',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Jadilah petualang pertama yang meraih XP!',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView(bool isDark) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.amber.withValues(alpha: 0.14),
            ),
            child: Icon(CupertinoIcons.exclamationmark_triangle, size: 36, color: Colors.amber[700]),
          ),
          const SizedBox(height: 12),
          Text(
            _error ?? 'Terjadi kesalahan',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
          const SizedBox(height: 14),
          BubbleButton(
            label: 'Coba Lagi',
            icon: CupertinoIcons.refresh,
            height: 44,
            onPressed: _loadLeaderboard,
          ),
        ],
      ),
    );
  }
}
