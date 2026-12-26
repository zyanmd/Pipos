import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/poster_card.dart';
import '../../../shared/widgets/shimmer_placeholder.dart';
import '../data/anime_repository.dart';
import '../data/models/anime_model.dart';
import 'anime_detail_screen.dart';

class AnimeCompletedScreen extends StatefulWidget {
  const AnimeCompletedScreen({super.key});

  @override
  State<AnimeCompletedScreen> createState() => _AnimeCompletedScreenState();
}

class _AnimeCompletedScreenState extends State<AnimeCompletedScreen> {
  final _repo = AnimeRepository.instance;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchCtrl = TextEditingController();

  List<AnimeModel> _items = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _currentPage = 1;
  String? _error;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadPage(1);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 250 &&
        !_loading &&
        !_loadingMore &&
        _hasMore) {
      _loadMore();
    }
  }

  Future<void> _loadPage(int page) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final list = await _repo.completed(page: page);
      if (!mounted) return;

      setState(() {
        _items = list;
        _currentPage = page;
        _hasMore = list.isNotEmpty && list.length >= 20;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _repo.errorMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);

    try {
      final nextPage = _currentPage + 1;
      final list = await _repo.completed(page: nextPage);
      if (!mounted) return;

      setState(() {
        if (list.isEmpty) {
          _hasMore = false;
        } else {
          _items.addAll(list);
          _currentPage = nextPage;
          _hasMore = list.length >= 20;
        }
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  List<AnimeModel> get _filteredItems {
    if (_searchQuery.isEmpty) return _items;
    return _items.where((a) => a.title.toLowerCase().contains(_searchQuery.toLowerCase())).toList();
  }

  Widget _buildIosActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return Container(
      width: 44,
      height: 44,
      margin: const EdgeInsets.only(right: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
              border: Border.all(
                color: isDark ? AppColors.iosHairlineDark : AppColors.iosHairlineLight,
                width: 1.0,
              ),
            ),
            child: Icon(
              icon,
              size: 20,
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = _filteredItems;

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: RefreshIndicator(
          color: isDark ? AppColors.primary : AppColors.amberDeep,
          edgeOffset: 112,
          onRefresh: () => _loadPage(1),
          child: CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
       // Floating Bubble Top Bar (Matches ComicHomeScreen)
              SliverAppBar(
                toolbarHeight: 62,
                floating: true,
                pinned: true,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                scrolledUnderElevation: 0,
                automaticallyImplyLeading: false,
                leadingWidth: Navigator.canPop(context) ? 58 : null,
                leading: Navigator.canPop(context)
                    ? Padding(
                        padding: const EdgeInsets.only(left: 10),
                        child: Center(
                          child: _buildIosActionButton(
                            icon: CupertinoIcons.chevron_back,
                            onTap: () => Navigator.maybePop(context),
                            isDark: isDark,
                          ),
                        ),
                      )
                    : null,
                titleSpacing: Navigator.canPop(context) ? 4 : 14,
                title: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceRaised.withValues(alpha: 0.92)
                          : Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : AppColors.ink.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Anime Tamat',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            letterSpacing: -0.4,
                          ),
                        ),
                        if (_items.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            '${_items.length}${_hasMore ? '+' : ''}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white60 : AppColors.ink54,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                actions: [
                  _buildIosActionButton(
                    icon: CupertinoIcons.arrow_clockwise,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _loadPage(1);
                    },
                    isDark: isDark,
                  ),
                ],
              ),

       // Capsule Search Bar (50px Bubble Pill)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : AppColors.ink.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Icon(
                          CupertinoIcons.search,
                          size: 18,
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            style: TextStyle(
                              fontSize: 14,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Cari anime tamat...',
                              hintStyle: TextStyle(
                                fontSize: 14,
                                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onChanged: (val) => setState(() => _searchQuery = val.trim()),
                          ),
                        ),
                        if (_searchQuery.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                            child: Icon(
                              CupertinoIcons.clear_thick_circled,
                              size: 18,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

       // Content Area
              if (_loading)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: Responsive.gridColumns(context),
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.70,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, __) => const AnimeCardSkeleton(),
                      childCount: 8,
                    ),
                  ),
                )
              else if (_error != null && _items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: ErrorState(
                      message: _error!,
                      onRetry: () => _loadPage(1),
                    ),
                  ),
                )
              else if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: EmptyState(
                      icon: CupertinoIcons.search,
                      title: 'Anime tidak ditemukan',
                      subtitle: _searchQuery.isNotEmpty
                          ? 'Tidak ada anime tamat yang cocok dengan pencarian.'
                          : 'Belum ada data anime tamat.',
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: Responsive.gridColumns(context),
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.70,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (ctx, i) {
                        if (i >= filtered.length) {
                          return const AnimeCardSkeleton();
                        }
                        final a = filtered[i];
                        return PosterCard(
                          title: a.title,
                          imageUrl: a.thumb,
                          badge: 'Tamat',
                          subtitle: a.status ?? 'Tamat',
                          score: a.score,
                          width: double.infinity,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.push(
                              context,
                              CupertinoPageRoute(
                                builder: (_) => AnimeDetailScreen(
                                  animeId: a.id,
                                  anime: a,
                                ),
                              ),
                            );
                          },
                        );
                      },
                      childCount: filtered.length + (_loadingMore ? 2 : 0),
                    ),
                  ),
                ),

       // Bottom clearance for floating navbar
              SliverToBoxAdapter(
                child: SizedBox(height: Responsive.bottomNavPadding(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
