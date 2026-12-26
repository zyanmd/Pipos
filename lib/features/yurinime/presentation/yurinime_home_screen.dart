import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/adult_content_service.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/featured_content_slider.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/shimmer_placeholder.dart';
import '../data/models/yurinime_model.dart';
import '../data/yurinime_repository.dart';
import 'widgets/yurinime_card.dart';
import 'yurinime_detail_screen.dart';
import 'yurinime_search_screen.dart';
import 'yurinime_browse_screen.dart';

/// Beranda Hentai (18+): hero slider + genre + Top 10 + Rilisan Terbaru.
///
/// Tampilan mengikuti pola [AnimeHomeScreen] (lib/features/anime/
/// presentation/anime_home_screen.dart): hero [FeaturedContentSlider],
/// [SectionHeader] + [BubbleButton], rak Top 10 bernomor, grid responsif
/// [Responsive.gridColumns], [AmbientBackground], dan [RefreshIndicator].
/// Data live dari `/api/yurinime/home?page=n`, tanpa katalog statis.
/// Tidak muncul di beranda/pencarian anime utama — hanya lewat area 18+.
class YurinimeHomeScreen extends StatefulWidget {
  const YurinimeHomeScreen({super.key});

  @override
  State<YurinimeHomeScreen> createState() => _YurinimeHomeScreenState();
}

class _YurinimeHomeScreenState extends State<YurinimeHomeScreen> {
  final _repo = YurinimeRepository.instance;
  final ScrollController _scrollController = ScrollController();

  List<YurinimeCard> _popular = [];
  List<YurinimeCard> _latest = [];
  List<YurinimeTaxonomyItem> _topGenres = [];

  bool _isLoading = true;
  bool _isLoadingMore = false;
  int _currentPage = 1;
  bool _hasMore = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    AdultContentService.instance.addListener(_onAdultStatusChanged);
    if (AdultContentService.instance.is18Unlocked) _loadInitial();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    AdultContentService.instance.removeListener(_onAdultStatusChanged);
    _scrollController.dispose();
    super.dispose();
  }

  void _onAdultStatusChanged() {
    if (!mounted) return;
    if (!AdultContentService.instance.is18Unlocked) {
      setState(() {
        _popular.clear();
        _latest.clear();
        _topGenres.clear();
      });
    } else {
      _loadInitial();
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 350 &&
        !_isLoadingMore &&
        _hasMore &&
        !_isLoading) {
      _loadMore();
    }
  }

  Future<void> _loadInitial() async {
    if (!AdultContentService.instance.is18Unlocked) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentPage = 1;
    });
    try {
      final results = await Future.wait([
        _repo.getHome(page: 1),
        _repo.getGenres(),
      ]);
      if (!mounted) return;
      final home = results[0]
          as ({
            List<YurinimeCard> popular,
            List<YurinimeCard> latest,
            bool hasNext,
          });
      final genres = results[1] as List<YurinimeTaxonomyItem>;
      setState(() {
        _popular = home.popular;
        _latest = home.latest;
        _hasMore = home.hasNext;
        _topGenres = genres.take(12).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat. Coba lagi.';
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    final nextPage = _currentPage + 1;
    try {
      final home = await _repo.getHome(page: nextPage);
      if (!mounted) return;
      setState(() {
        _isLoadingMore = false;
        if (home.latest.isNotEmpty) {
          _latest.addAll(home.latest);
          _currentPage = nextPage;
          _hasMore = home.hasNext;
        } else {
          _hasMore = false;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
    }
  }

  void _openDetail(YurinimeCard card) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => YurinimeDetailScreen(seriesSlug: card.seriesSlug),
      ),
    );
  }

  void _openBrowse({String? genreSlug, String? genreName}) {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => YurinimeBrowseScreen(
          initialGenreSlug: genreSlug,
          initialGenreName: genreName,
        ),
      ),
    );
  }

 /// Item hero (pola anime home: carousel/today/ongoing -> slider).
 /// Hentai tidak punya carousel khusus, jadi hero memakai 8 judul
 /// terpopuler; kalau popular kosong, pakai rilisan terbaru.
  List<FeaturedContentItem> _buildSliderItems() {
    final featured = _popular.isNotEmpty ? _popular : _latest;
    return featured.take(8).map((card) {
      final meta = [card.type, card.sub]
          .where((s) => s.isNotEmpty)
          .join(' • ');
      final subtitle = card.synopsis.isNotEmpty ? card.synopsis : meta;
      return FeaturedContentItem(
        title: card.displayTitle,
        imageUrl: card.poster,
        posterUrl: card.poster,
        eyebrowTag: card.status.isNotEmpty
            ? card.status.toUpperCase()
            : 'TERPOPULER',
        subtitle: subtitle.isNotEmpty ? subtitle : null,
        badge: card.rating > 0
            ? '★ ${card.rating.toStringAsFixed(1)}'
            : null,
        actionIcon: CupertinoIcons.play_fill,
        actionLabel: 'Tonton',
        secondaryActionLabel: 'Detail',
        accentColor: AppColors.primary,
        onTap: () => _openDetail(card),
        onSecondaryTap: () => _openDetail(card),
      );
    }).toList();
  }

 /// Rak "Top 10 Terpopuler" (pola `_buildNetflixTopShelf` anime home):
 /// kartu [PosterCard] yang sama dengan badge peringkat `TOP #N`.
  Widget _buildTop10Shelf() {
    final top10 = _popular.take(10).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Top 10 Terpopuler',
          subtitle: 'Paling banyak ditonton hari ini',
          seeAllLabel: 'Lihat Semua',
          onSeeAll: () => _openBrowse(),
        ),
        SizedBox(
          height: 204,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: top10.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => YurinimeCardTile(
              card: top10[i],
              width: 140,
              heroSection: 'top10',
              badgeOverride: 'TOP #${i + 1}',
              onTap: () => _openDetail(top10[i]),
            ),
          ),
        ),
      ],
    );
  }

 /// Baris genre ala anime home ("Jelajahi Genre"): judul besar + pill
 /// "Lihat Semua", lalu pill genre horizontal ([BubbleButton] secondary,
 /// tinggi [AppMetrics.compactHeight]) — pengganti [ActionChip] lama.
  Widget _buildGenreSection(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Jelajahi Genre',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: isDark
                        ? AppColors.iosTextPrimaryDark
                        : AppColors.iosTextPrimaryLight,
                  ),
                ),
              ),
              BubbleButton(
                label: 'Lihat Semua',
                onPressed: () => _openBrowse(),
                variant: BubbleButtonVariant.secondary,
                height: 36,
                fontSize: 13,
                trailingIcon: CupertinoIcons.chevron_right,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _topGenres.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final g = _topGenres[i];
                return BubbleButton(
                  label: '${g.name} (${g.count})',
                  onPressed: () => _openBrowse(
                    genreSlug: g.slug,
                    genreName: g.name,
                  ),
                  variant: BubbleButtonVariant.secondary,
                  height: AppMetrics.compactHeight,
                  fontSize: 13,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (!AdultContentService.instance.is18Unlocked) {
      final bg = isDark ? AppColors.darkSurfaceRaised : AppColors.lightBackground;
      final textPrimary = isDark ? Colors.white : AppColors.darkCard;
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(context).pop(),
            child: Icon(CupertinoIcons.back, color: textPrimary),
          ),
          title: const Text('Hentai'),
        ),
        body: const YurinimeLockedView(),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AmbientBackground(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.isDesktop(context)
                  ? Responsive.maxContentWidth
                  : double.infinity,
            ),
            child: RefreshIndicator(
              color: isDark ? AppColors.primary : AppColors.amberDeep,
              edgeOffset: 112,
              onRefresh: _loadInitial,
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
         // AppBar ala anime home: pill kaca mengambang berisi
         // badge 18+ + "Hentai", tombol aksi bulat (search/filter).
         // Bedanya dengan anime: ada tombol back (halaman ini
         // di-push, bukan tab utama).
                  SliverAppBar(
                    toolbarHeight: 62,
                    floating: true,
                    pinned: true,
                    backgroundColor: Colors.transparent,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    titleSpacing: 8,
                    leading: BubbleIconButton(
                      icon: CupertinoIcons.back,
                      tooltip: 'Kembali',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    title: Align(
                      alignment: Alignment.centerLeft,
                      child: GlassContainer(
                        height: 44,
                        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                        blur: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        color: isDark
                            ? AppColors.darkSurfaceRaised.withValues(alpha: 0.90)
                            : Colors.white.withValues(alpha: 0.92),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.14)
                              : AppColors.ink.withValues(alpha: 0.08),
                          width: 1.0,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                              ),
                              child: const Text(
                                '18+',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Hentai',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? AppColors.iosTextPrimaryDark
                                    : AppColors.iosTextPrimaryLight,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    actions: [
                      BubbleIconButton(
                        icon: CupertinoIcons.search,
                        tooltip: 'Cari Hentai',
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          Navigator.push(
                            context,
                            CupertinoPageRoute(
                              builder: (_) => const YurinimeSearchScreen(),
                            ),
                          );
                        },
                      ),
                      BubbleIconButton(
                        icon: CupertinoIcons.slider_horizontal_3,
                        tooltip: 'Jelajah & Filter',
                        onPressed: () => _openBrowse(),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),
                  if (_isLoading) ...[
          // Skeleton ala anime home: hero shimmer + 2 rak kartu.
                    const SliverToBoxAdapter(
                      child: FeaturedContentSlider(
                        items: [],
                        isLoading: true,
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SectionHeader(
                        title: 'Top 10 Terpopuler',
                        subtitle: 'Memuat judul terpopuler...',
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 220,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: 5,
                          itemBuilder: (c, i) => const Padding(
                            padding: EdgeInsets.only(right: 12),
                            child: AnimeCardSkeleton(),
                          ),
cacheExtent: 400,
),
                      ),
                    ),
                    const SliverToBoxAdapter(
                      child: SectionHeader(
                        title: 'Rilisan Terbaru',
                        subtitle: 'Memuat rilisan terbaru...',
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 220,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: 5,
                          itemBuilder: (c, i) => const Padding(
                            padding: EdgeInsets.only(right: 12),
                            child: AnimeCardSkeleton(),
                          ),
cacheExtent: 400,
),
                      ),
                    ),
                  ] else if (_errorMessage != null)
                    SliverToBoxAdapter(
                      child: ErrorState(
                        message: _errorMessage!,
                        onRetry: _loadInitial,
                      ),
                    )
                  else ...[
          // ── Hero slider (dari Terpopuler) ──
                    SliverToBoxAdapter(
                      child: FeaturedContentSlider(
                        items: _buildSliderItems(),
                      ),
                    ),
          // ── Genre populer (pill) ──
                    if (_topGenres.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _buildGenreSection(isDark),
                      ),
          // ── Top 10 Terpopuler ──
                    if (_popular.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _buildTop10Shelf(),
                      ),
          // ── Rilisan Terbaru (grid responsif ala anime) ──
                    SliverToBoxAdapter(
                      child: SectionHeader(
                        title: 'Rilisan Terbaru',
                        subtitle: 'Judul terbaru yang baru masuk',
                        onSeeAll: () => _openBrowse(),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverGrid(
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: Responsive.gridColumns(context),
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: 0.7,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) => YurinimeCardTile(
                            card: _latest[i],
                            heroSection: 'latest',
                            onTap: () => _openDetail(_latest[i]),
                          ),
                          childCount: _latest.length,
                        ),
                      ),
                    ),
                    if (_isLoadingMore)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: CupertinoActivityIndicator(radius: 12),
                          ),
                        ),
                      ),
                    if (!_hasMore && _latest.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: Text(
                              'Sudah semua rilisan terbaru',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? Colors.white60
                                    : AppColors.lightTextMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
