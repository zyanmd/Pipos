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
import '../../anime/data/anime_repository.dart';
import '../../anime/data/models/anime_model.dart';
import '../../anime/presentation/anime_detail_screen.dart';
import '../../comic/data/comic_repository.dart';
import '../../comic/data/models/comic_model.dart';
import '../../comic/presentation/comic_detail_screen.dart';

class GenreDetailScreen extends StatefulWidget {
  final GenreModel genre;
  final bool isAnime;

  const GenreDetailScreen({
    super.key,
    required this.genre,
    this.isAnime = true,
  });

  @override
  State<GenreDetailScreen> createState() => _GenreDetailScreenState();
}

class _GenreDetailScreenState extends State<GenreDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  List<AnimeModel> _animeItems = [];
  List<ComicModel> _comicItems = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _loadInitial();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _loading || _loadingMore || !_hasMore) {
      return;
    }
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (currentScroll >= maxScroll - 300) {
      _loadMore();
    }
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
      _hasMore = true;
    });

    try {
      if (widget.isAnime) {
        var list = await AnimeRepository.instance.byGenre(widget.genre.slug, page: 1);
        if (list.isEmpty && widget.genre.name.isNotEmpty) {
          list = await AnimeRepository.instance.search(widget.genre.name);
        }
        if (!mounted) return;
        setState(() {
          _animeItems = list;
          _hasMore = list.isNotEmpty;
          _loading = false;
        });
      } else {
        var list = await ComicRepository.instance.byGenre(widget.genre.slug, page: 1);
        if (list.isEmpty && widget.genre.name.isNotEmpty) {
          list = await ComicRepository.instance.search(widget.genre.name);
        }
        if (!mounted) return;
        setState(() {
          _comicItems = list;
          _hasMore = list.isNotEmpty;
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = widget.isAnime
            ? AnimeRepository.instance.errorMessage(e)
            : ComicRepository.instance.errorMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);

    try {
      final nextPage = _page + 1;
      if (widget.isAnime) {
        final list = await AnimeRepository.instance.byGenre(widget.genre.slug, page: nextPage);
        if (!mounted) return;
        setState(() {
          if (list.isEmpty) {
            _hasMore = false;
          } else {
            _page = nextPage;
            _animeItems.addAll(list);
          }
          _loadingMore = false;
        });
      } else {
        final list = await ComicRepository.instance.byGenre(widget.genre.slug, page: nextPage);
        if (!mounted) return;
        setState(() {
          if (list.isEmpty) {
            _hasMore = false;
          } else {
            _page = nextPage;
            _comicItems.addAll(list);
          }
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _hasMore = false;
      });
    }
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
    final totalCount = widget.isAnime ? _animeItems.length : _comicItems.length;

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.isDesktop(context)
                  ? Responsive.maxContentWidth
                  : double.infinity,
            ),
            child: RefreshIndicator(
              color: isDark ? Colors.white : Colors.black,
              edgeOffset: 112,
              onRefresh: _loadInitial,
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
                            : Colors.black.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            widget.genre.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: widget.isAnime
                                ? (isDark ? Colors.white : Colors.black).withValues(alpha: 0.14)
                                : AppColors.primary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                          ),
                          child: Text(
                            widget.isAnime ? 'Anime' : 'Komik',
                            style: TextStyle(
                              color: widget.isAnime
                                  ? (isDark ? Colors.white : Colors.black)
                                  : AppColors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  _buildIosActionButton(
                    icon: CupertinoIcons.arrow_clockwise,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _loadInitial();
                    },
                    isDark: isDark,
                  ),
                ],
              ),

       // Content Area
              if (_loading)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: Responsive.gridColumns(context),
                      childAspectRatio: 0.70,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, __) => const ShimmerPlaceholder(
                        width: double.infinity,
                        height: double.infinity,
                        borderRadius: 14,
                      ),
                      childCount: 8,
                    ),
                  ),
                )
              else if (_error != null && totalCount == 0)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: ErrorState(
                      message: _error!,
                      onRetry: _loadInitial,
                    ),
                  ),
                )
              else if (totalCount == 0)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: EmptyState(
                      icon: CupertinoIcons.film,
                      title: 'Tidak ada konten',
                      subtitle: 'Belum ada ${widget.isAnime ? "anime" : "komik"} untuk genre ini.',
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: Responsive.gridColumns(context),
                      childAspectRatio: 0.70,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        if (widget.isAnime) {
                          final item = _animeItems[index];
                          return PosterCard(
                            width: double.infinity,
                            title: item.title,
                            imageUrl: item.thumb,
                            badge: item.episode != null && item.episode!.isNotEmpty
                                ? 'Ep ${item.episode}'
                                : (item.status ?? 'Anime'),
                            score: item.score,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (_) => AnimeDetailScreen(
                                    animeId: item.id,
                                    anime: item,
                                  ),
                                ),
                              );
                            },
                          );
                        } else {
                          final item = _comicItems[index];
                          return PosterCard(
                            width: double.infinity,
                            title: item.title,
                            imageUrl: item.thumb,
                            badge: item.latestChapter ?? item.type,
                            score: item.rating,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (_) => ComicDetailScreen(
                                    slug: ComicModel.extractCleanSlug(item.slug),
                                    comic: item,
                                  ),
                                ),
                              );
                            },
                          );
                        }
                      },
                      childCount: totalCount,
                    ),
                  ),
                ),

              if (_loadingMore)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: CupertinoActivityIndicator(radius: 12),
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
    ),
    ),
    );
  }
}
