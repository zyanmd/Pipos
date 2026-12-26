
import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/featured_content_slider.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/shimmer_placeholder.dart';
import '../data/models/pojokmanga_model.dart';
import '../data/pojokmanga_repository.dart';
import 'pojokmanga_browse_screen.dart';
import 'pojokmanga_detail_screen.dart';
import 'pojokmanga_search_screen.dart';
import 'widgets/pojokmanga_card.dart';

/// Beranda Komik (18+) — selaras dengan beranda komik biasa: latar
/// ambient, AppBar gelembung melayang, hero slider, seksi genre kaca,
/// lalu rak Update Terbaru / Manhwa / Doujinshi / Manga.
class PojokmangaHomeScreen extends StatefulWidget {
  const PojokmangaHomeScreen({super.key});

  @override
  State<PojokmangaHomeScreen> createState() => _PojokmangaHomeScreenState();
}

class _PojokmangaHomeScreenState extends State<PojokmangaHomeScreen> {
  final _repo = PojokmangaRepository.instance;
  PojokmangaHome? _home;
  List<PojokmangaGenre> _topGenres = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final home = await _repo.getHome();
    final genres = await _repo.getGenres();
    if (!mounted) return;
    final hasAny =
        home.latest.isNotEmpty ||
        home.manhwa.isNotEmpty ||
        home.doujinshi.isNotEmpty ||
        home.manga.isNotEmpty;
    genres.sort((a, b) => b.count.compareTo(a.count));
    setState(() {
      _home = home;
      _topGenres = genres.take(14).toList();
      _loading = false;
      _error = hasAny ? null : 'Gagal memuat komik. Coba lagi nanti.';
    });
  }

  void _openDetail(PojokmangaCard card) {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => PojokmangaDetailScreen(slug: card.slug, card: card),
      ),
    );
  }

  void _openBrowse({String? type, String? genre, String? order}) {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => PojokmangaBrowseScreen(
          initialType: type,
          initialGenre: genre,
          initialOrder: order,
        ),
      ),
    );
  }

  void _openSearch() {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      CupertinoPageRoute(builder: (_) => const PojokmangaSearchScreen()),
    );
  }

  Widget _buildIosActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Tooltip(
        message: tooltip,
        child: BouncyTap(
          scaleDown: 0.88,
          onTap: onTap,
          child: GlassContainer(
            width: 44,
            height: 44,
            borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
            blur: 10,
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.15)
                  : AppColors.ink.withValues(alpha: 0.08),
              width: 1.0,
            ),
            child: Center(
              child: Icon(
                icon,
                size: 20,
                color: isDark ? AppColors.iosTextPrimaryDark : AppColors.iosTextPrimaryLight,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final sliderItems = (_home?.latest ?? []).take(8).map((c) {
      return FeaturedContentItem(
        title: c.title,
        imageUrl: c.poster.isNotEmpty ? c.poster : null,
        posterUrl: c.poster.isNotEmpty ? c.poster : null,
        eyebrowTag: 'RILISAN TERBARU',
        subtitle: c.chapterLabel.isNotEmpty
            ? '${c.chapterLabel} • ${c.typeLabel}'
            : (c.status.isNotEmpty ? c.status : null),
        actionIcon: CupertinoIcons.book_fill,
        actionLabel: 'Baca',
        secondaryActionLabel: 'Detail',
        onTap: () => _openDetail(c),
        onSecondaryTap: () => _openDetail(c),
      );
    }).toList();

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
              onRefresh: _load,
              child: CustomScrollView(
                scrollCacheExtent: const ScrollCacheExtent.pixels(350.0),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
         // AppBar gelembung melayang (seperti beranda komik biasa)
                  SliverAppBar(
                    toolbarHeight: 62,
                    floating: true,
                    pinned: true,
                    backgroundColor: Colors.transparent,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    automaticallyImplyLeading: false,
                    titleSpacing: 14,
                    title: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildIosActionButton(
                          icon: CupertinoIcons.back,
                          tooltip: 'Kembali',
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 8),
                        GlassContainer(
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
                              Text(
                                'Komik',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? AppColors.iosTextPrimaryDark
                                      : AppColors.iosTextPrimaryLight,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                                ),
                                child: const Text(
                                  '18+',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      _buildIosActionButton(
                        icon: CupertinoIcons.search,
                        tooltip: 'Cari Komik',
                        onTap: _openSearch,
                      ),
                      _buildIosActionButton(
                        icon: CupertinoIcons.square_grid_2x2,
                        tooltip: 'Jelajah',
                        onTap: () => _openBrowse(),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),

         // Hero slider
                  SliverToBoxAdapter(
                    child: FeaturedContentSlider(
                      items: sliderItems,
                      isLoading: _loading,
                    ),
                  ),

                  if (_loading) ...[
                    const SliverToBoxAdapter(
                      child: SectionHeader(title: 'Update Terbaru'),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 250,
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
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverGrid(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: 0.68,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) => const AnimeCardSkeleton(),
                          childCount: 6,
                        ),
                      ),
                    ),
                  ] else if (_error != null)
                    SliverToBoxAdapter(
                      child: ErrorState(message: _error!, onRetry: _load),
                    )
                  else ...[
                    if (_topGenres.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Jelajahi Genre',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.6,
                                      color: isDark
                                          ? AppColors.iosTextPrimaryDark
                                          : AppColors.iosTextPrimaryLight,
                                    ),
                                  ),
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => _openBrowse(),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.08)
                                            : AppColors.ink
                                                .withValues(alpha: 0.05),
                                        borderRadius:
                                            BorderRadius.circular(AppMetrics.pillRadius),
                                        border: Border.all(
                                          color: isDark
                                              ? Colors.white
                                                  .withValues(alpha: 0.10)
                                              : AppColors.ink
                                                  .withValues(alpha: 0.06),
                                          width: 0.7,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Lihat Semua',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: isDark
                                                  ? Colors.white
                                                  : AppColors.ink87,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            CupertinoIcons.chevron_right,
                                            size: 14,
                                            color: isDark
                                                ? Colors.white70
                                                : AppColors.ink87,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                height: 44,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: _topGenres.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 10),
                                  itemBuilder: (ctx, i) {
                                    final g = _topGenres[i];
                                    return BouncyTap(
                                      scaleDown: 0.92,
                                      onTap: () =>
                                          _openBrowse(genre: g.slug),
                                      child: ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(AppMetrics.pillRadius),
                                        child: Container(
                                            padding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 18,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? AppColors.darkSurface
                                                      .withValues(alpha: 0.65,)
                                                  : Colors.white.withValues(
                                                      alpha: 0.75,
                                                    ),
                                              borderRadius:
                                                  BorderRadius.circular(AppMetrics.pillRadius),
                                              border: Border.all(
                                                color: isDark
                                                    ? Colors.white.withValues(
                                                        alpha: 0.15,
                                                      )
                                                    : AppColors.ink.withValues(
                                                        alpha: 0.08,
                                                      ),
                                                width: 0.8,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: AppColors.ink
                                                      .withValues(
                                                    alpha: isDark
                                                        ? 0.20
                                                        : 0.05,
                                                  ),
                                                  blurRadius: 6,
                                                  offset:
                                                      const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: Center(
                                              child: Text(
                                                g.name,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  letterSpacing: -0.2,
                                                  color: isDark
                                                      ? AppColors
                                                          .iosTextPrimaryDark
                                                      : AppColors
                                                          .iosTextPrimaryLight,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    SliverToBoxAdapter(
                      child: SectionHeader(
                        title: 'Update Terbaru',
                        onSeeAll: () => _openBrowse(order: 'latest'),
                      ),
                    ),
                    ..._gridSection(_home!.latest),
                    ..._railSection(
                      title: 'Manhwa',
                      items: _home!.manhwa,
                      onSeeAll: () => _openBrowse(type: 'manhwa'),
                    ),
                    ..._railSection(
                      title: 'Doujinshi',
                      items: _home!.doujinshi,
                      onSeeAll: () => _openBrowse(type: 'doujinshi'),
                    ),
                    ..._railSection(
                      title: 'Manga',
                      items: _home!.manga,
                      onSeeAll: () => _openBrowse(type: 'manga'),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: Responsive.bottomNavPadding(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _gridSection(List<PojokmangaCard> items) {
    if (items.isEmpty) return const [];
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: Responsive.gridColumns(context),
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 0.68,
          ),
          delegate: SliverChildBuilderDelegate(
            (ctx, i) => PojokmangaCardWidget(
              card: items[i],
              width: double.infinity,
            ),
            childCount: items.length,
          ),
        ),
      ),
    ];
  }

  List<Widget> _railSection({
    required String title,
    required List<PojokmangaCard> items,
    required VoidCallback onSeeAll,
  }) {
    if (items.isEmpty) return const [];
    return [
      SliverToBoxAdapter(
        child: SectionHeader(title: title, onSeeAll: onSeeAll),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 260,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (ctx, i) => PojokmangaCardWidget(card: items[i]),
          ),
        ),
      ),
    ];
  }
}
