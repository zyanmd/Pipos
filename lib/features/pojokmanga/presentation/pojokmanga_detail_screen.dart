
import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/count_up_text.dart';
import '../data/models/pojokmanga_model.dart';
import '../data/pojokmanga_repository.dart';
import 'pojokmanga_browse_screen.dart';
import 'pojokmanga_reader_screen.dart';
import 'widgets/pojokmanga_card.dart';
import '../../../shared/widgets/moko_dialogs.dart';

/// Detail komik — selaras dengan detail komik biasa: backdrop blur
/// parallax, poster squircle + kapsul genre, CTA baca, kartu statistik,
/// sinopsis expandable, kartu info berikon, daftar chapter ala Apple
/// Podcasts dengan lazy-load. Sumber tidak punya sinopsis, jadi seksi
/// sinopsis tidak ditampilkan.
class PojokmangaDetailScreen extends StatefulWidget {
  const PojokmangaDetailScreen({super.key, required this.slug, this.card});

  final String slug;
  final PojokmangaCard? card;

  @override
  State<PojokmangaDetailScreen> createState() => _PojokmangaDetailScreenState();
}

class _PojokmangaDetailScreenState extends State<PojokmangaDetailScreen> {
  static const int _pageSize = 30;

  final _repo = PojokmangaRepository.instance;
  PojokmangaSeriesDetail? _detail;
  bool _loading = true;
  String? _error;
  bool _newestFirst = true;
  int _displayCount = _pageSize;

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
    final d = await _repo.getSeries(widget.slug);
    if (!mounted) return;
    setState(() {
      _detail = d;
      _loading = false;
      _error = d == null ? 'Gagal memuat detail komik. Coba lagi nanti.' : null;
    });
  }

  List<PojokmangaChapter> get _visibleChapters {
    final list = List<PojokmangaChapter>.from(_detail?.chapters ?? const []);
    return _newestFirst ? list : list.reversed.toList();
  }

  void _openReader(PojokmangaChapter ch) {
    final d = _detail;
    if (d == null) return;
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => PojokmangaReaderScreen(
          chapterKey: ch.key,
          chapterLabel: ch.label,
          seriesSlug: d.slug,
          seriesTitle: d.title,
          seriesCover: d.cover,
          chapters: d.chapters,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.isDesktop(context)
                ? Responsive.maxContentWidth
                : double.infinity,
          ),
          child: _loading
              ? const Center(child: CupertinoActivityIndicator(radius: 16))
              : _error != null || _detail == null
                  ? Center(
                      child: ErrorState(
                        message: _error ?? 'Gagal memuat.',
                        onRetry: _load,
                      ),
                    )
                  : _buildContent(_detail!, isDark),
        ),
      ),
    );
  }

  Widget _buildContent(PojokmangaSeriesDetail d, bool isDark) {
    final chapters = _visibleChapters;
    final visibleChapters = chapters.take(_displayCount).toList();
    final coverUrl = d.cover.isNotEmpty ? d.cover : widget.card?.poster;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
    // ── 1. PARALLAX BLUR BACKDROP APP BAR ─────────────────────────
        SliverAppBar(
          expandedHeight: 240,
          pinned: true,
          stretch: true,
          automaticallyImplyLeading: false,
          backgroundColor: (isDark ? AppColors.darkBackground : AppColors.lightBackground)
              .withValues(alpha: 0.85),
          surfaceTintColor: Colors.transparent,
          leading: Padding(
            padding: const EdgeInsets.only(left: 12.0),
            child: Center(
              child: _circleGlassIcon(
                icon: CupertinoIcons.chevron_back,
                onTap: () => Navigator.pop(context),
              ),
            ),
          ),
          flexibleSpace: LayoutBuilder(
            builder: (ctx, constraints) {
              final currentH = constraints.maxHeight;
              const minH = kToolbarHeight + 40;
              const maxH = 240.0;
              final t = (1 - ((currentH - minH) / (maxH - minH))).clamp(0.0, 1.0);
              final isCollapsed = t > 0.65;

              return FlexibleSpaceBar(
                stretchModes: const [
                  StretchMode.zoomBackground,
                  StretchMode.blurBackground,
                ],
                centerTitle: true,
                titlePadding: const EdgeInsets.only(left: 56, right: 16, bottom: 14),
                title: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: isCollapsed ? 1.0 : 0.0,
                  child: Text(
                    d.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: isDark ? Colors.white : AppColors.lightTextPrimary,
                    ),
                  ),
                ),
                background: Stack(
                  fit: StackFit.expand,
                  children: [
          // Ambient backdrop image
                    if (coverUrl != null && coverUrl.isNotEmpty)
                      AppNetworkImage(
                        url: coverUrl,
                        fit: BoxFit.cover,
                      )
                    else
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(colors: AppColors.darkHeroGradient),
                        ),
                      ),

          // Multi-layer frosted glass blur
                    RepaintBoundary(
                      child: ClipRect(
                        child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  AppColors.ink.withValues(alpha: 0.35),
                                  AppColors.ink.withValues(alpha: 0.60),
                                  (isDark ? AppColors.darkBackground : AppColors.lightBackground)
                                      .withValues(alpha: 0.95),
                                  isDark ? AppColors.darkBackground : AppColors.lightBackground,
                                ],
                                stops: const [0.0, 0.45, 0.80, 1.0],
                              ),
                            ),
                          ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),

    // ── 2. HERO POSTER & IDENTITY CARD ───────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
          // Floating Squircle Poster
                    Hero(
                      tag: 'pojokmanga_${widget.slug}',
                      child: Container(
                        width: 114,
                        height: 164,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.20)
                                : AppColors.ink.withValues(alpha: 0.10),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.ink.withValues(alpha: isDark ? 0.45 : 0.16),
                              blurRadius: 8,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                          child: coverUrl != null && coverUrl.isNotEmpty
                              ? AppNetworkImage(
                                  url: coverUrl,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  color: isDark ? AppColors.darkCard : Colors.white12,
                                  child: const Icon(CupertinoIcons.book_fill, color: Colors.white38),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),

          // Title & Essential Metadata Column
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 2),

             // Genre Capsules
                          if (d.genres.isNotEmpty)
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: d.genres.take(4).map((g) {
                                return GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    Navigator.push(
                                      context,
                                      CupertinoPageRoute(
                                        builder: (_) => PojokmangaBrowseScreen(
                                          initialGenre: g.slug,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                                      border: Border.all(
                                        color: isDark
                                            ? Colors.white.withValues(alpha: 0.14)
                                            : AppColors.ink.withValues(alpha: 0.08),
                                        width: 1.0,
                                      ),
                                    ),
                                    child: Text(
                                      g.name,
                                      style: TextStyle(
                                        color: isDark ? Colors.white : AppColors.ink,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),

                          const SizedBox(height: 8),

             // Large Title
                          Text(
                            d.title,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : AppColors.lightTextPrimary,
                              letterSpacing: -0.4,
                              height: 1.22,
                            ),
                          ),

                          if (d.alternativeTitle.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              d.alternativeTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],

                          const SizedBox(height: 8),

             // Metadata Subtitle Dot-Separated
                          Text(
                            [
                              if (d.type.isNotEmpty) d.typeLabel,
                              if (d.chapters.isNotEmpty) '${d.chapters.length} Chapter',
                              if (d.status.isNotEmpty) d.status,
                            ].join(' • '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                          ),

                          const SizedBox(height: 8),

             // Rating Pill with Star
                          if (d.rating > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                                border: Border.all(
                                  color: AppColors.primary.withValues(alpha: 0.35),
                                  width: 0.7,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(CupertinoIcons.star_fill, size: 12, color: AppColors.primary),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${_formatRating(d.rating)} / 10',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

        // ── 3. PRIMARY READ CTA BUTTON ───────────────────────
                if (d.firstChapter != null)
                  BubbleCta(
                    icon: CupertinoIcons.book_fill,
                    label: d.firstChapter!.label.isNotEmpty
                        ? 'Mulai Membaca (${d.firstChapter!.label})'
                        : 'Mulai Baca',
                    onTap: () => _openReader(d.firstChapter!),
                  ),

                if (d.latestChapter != null &&
                    d.latestChapter!.key != d.firstChapter?.key) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(
                          color: isDark ? Colors.white70 : AppColors.ink54,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
                        ),
                      ),
                      onPressed: () => _openReader(d.latestChapter!),
                      child: Text(
                        d.latestChapter!.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : AppColors.ink87,
                        ),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 14),

        // ── 4. STATS CARD ────────────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      width: 0.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: isDark ? 0.20 : 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      _buildStatsCol(
                        top: d.rating > 0 ? '★ ${_formatRating(d.rating)}' : '-',
                        label: 'SKOR',
                        topColor: AppColors.primary,
                        isDark: isDark,
                      ),
                      _buildVerticalHairline(isDark),
                      _buildStatsCol(
                        top: '${d.chapters.length}',
                        label: 'TOTAL CHAPTER',
                        isDark: isDark,
                      ),
                      _buildVerticalHairline(isDark),
                      _buildStatsCol(
                        top: d.status.isNotEmpty ? d.status : 'Ongoing',
                        label: 'STATUS',
                        topColor: (d.status.toLowerCase().contains('selesai') ||
                                d.status.toLowerCase().contains('completed') ||
                                d.status.toLowerCase().contains('finished'))
                            ? AppColors.primary
                            : (isDark ? Colors.white : AppColors.ink),
                        isDark: isDark,
                      ),
                      _buildVerticalHairline(isDark),
                      _buildStatsCol(
                        top: d.type.isNotEmpty ? d.typeLabel : 'Komik',
                        label: 'TIPE',
                        isDark: isDark,
                      ),
                    ],
                  ),
                ),

        // ── 5. SYNOPSIS SECTION ──────────────────────────────
                if (d.synopsis.trim().isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _buildSectionHeader('Sinopsis', isDark),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCard : Colors.white,
                      borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        width: 0.6,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.ink.withValues(alpha: isDark ? 0.20 : 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: _ExpandableText(text: d.synopsis.trim()),
                  ),
                ],

        // ── 6. METADATA DETAILS ──────────────────────────────
                const SizedBox(height: 22),
                _buildSectionHeader('Informasi Detail', isDark),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      width: 0.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: isDark ? 0.20 : 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      if (d.status.isNotEmpty)
                        _buildInfoRow(
                          icon: CupertinoIcons.flag,
                          label: 'Status',
                          value: d.status,
                          isDark: isDark,
                          showDivider: true,
                        ),
                      if (d.type.isNotEmpty)
                        _buildInfoRow(
                          icon: CupertinoIcons.square_grid_2x2,
                          label: 'Tipe',
                          value: d.typeLabel,
                          isDark: isDark,
                          showDivider: true,
                        ),
                      if (d.author.isNotEmpty)
                        _buildInfoRow(
                          icon: CupertinoIcons.pen,
                          label: 'Penulis',
                          value: d.author,
                          isDark: isDark,
                          showDivider: true,
                        ),
                      if (d.parody.isNotEmpty)
                        _buildInfoRow(
                          icon: CupertinoIcons.at,
                          label: 'Parodi',
                          value: d.parody,
                          isDark: isDark,
                          showDivider: true,
                        ),
                      if (d.released.isNotEmpty)
                        _buildInfoRow(
                          icon: CupertinoIcons.calendar,
                          label: 'Rilis',
                          value: d.released,
                          isDark: isDark,
                          showDivider: true,
                        ),
                      if (d.readers.isNotEmpty)
                        _buildInfoRow(
                          icon: CupertinoIcons.person_2,
                          label: 'Pembaca',
                          value: d.readers,
                          isDark: isDark,
                          showDivider: true,
                        ),
                      if (d.views.isNotEmpty)
                        _buildInfoRow(
                          icon: CupertinoIcons.eye,
                          label: 'Dilihat',
                          value: d.views,
                          isDark: isDark,
                          showDivider: true,
                        ),
                      _buildInfoRow(
                        icon: CupertinoIcons.book,
                        label: 'Total Chapter',
                        value: '${d.chapterCount > 0 ? d.chapterCount : d.chapters.length}',
                        isDark: isDark,
                        showDivider: false,
                      ),
                    ],
                  ),
                ),

        // ── 7. CHAPTERS LIST ─────────────────────────────────
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildSectionHeader('Daftar Chapter', isDark),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : AppColors.ink.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                          ),
                          child: Text(
                            '${d.chapters.length}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    _buildSortFilterPill(isDark),
                  ],
                ),
                const SizedBox(height: 10),

        // Unified Inset Grouped Card for all chapters
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      width: 0.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: isDark ? 0.20 : 0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                    child: chapters.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(28.0),
                            child: Center(
                              child: Text(
                                'Belum ada chapter tersedia',
                                style: TextStyle(
                                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          )
                        : Column(
                            children: [
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                padding: EdgeInsets.zero,
                                itemCount: visibleChapters.length,
                                separatorBuilder: (ctx, i) => Divider(
                                  height: 1,
                                  thickness: 0.5,
                                  indent: 68,
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : AppColors.ink.withValues(alpha: 0.06),
                                ),
                                itemBuilder: (ctx, i) {
                                  final ch = visibleChapters[i];
                                  final realIndex = chapters.indexOf(ch) + 1;
                                  return RepaintBoundary(
                                    child: _PojokChapterTile(
                                      chapter: ch,
                                      index: realIndex,
                                      isDark: isDark,
                                      onTap: () => _openReader(ch),
                                    ),
                                  );
                                },
                              ),
                              if (visibleChapters.length < chapters.length)
                                _buildLazyLoadFooter(
                                  currentCount: visibleChapters.length,
                                  totalCount: chapters.length,
                                  itemLabel: 'chapter',
                                  isDark: isDark,
                                  onLoadMore: () {
                                    HapticFeedback.lightImpact();
                                    setState(() {
                                      _displayCount += _pageSize;
                                    });
                                  },
                                  onShowAll: () {
                                    HapticFeedback.lightImpact();
                                    setState(() {
                                      _displayCount = chapters.length;
                                    });
                                  },
                                ),
                            ],
                          ),
                  ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        if (d.recommendations.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: _buildSectionHeader('Rekomendasi Terkait', isDark),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: Responsive.gridColumns(context),
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 0.68,
              ),
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => PojokmangaCardWidget(
                  card: d.recommendations[i],
                  width: double.infinity,
                ),
                childCount: d.recommendations.length,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: 16 + MediaQuery.paddingOf(context).bottom),
          ),
        ] else
          SliverToBoxAdapter(
            child: SizedBox(height: 32 + MediaQuery.paddingOf(context).bottom),
          ),
      ],
    );
  }

  String _formatRating(double rating) {
    if (rating % 1 == 0) return rating.toInt().toString();
    return rating.toStringAsFixed(1);
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: isDark ? Colors.white : AppColors.lightTextPrimary,
      ),
    );
  }

  Widget _buildSortFilterPill(bool isDark) {
    final label = _newestFirst ? 'Terbaru ke Terlama' : 'Terlama ke Terbaru';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
        onTap: () => _showSortActionSheet(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : AppColors.ink.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : AppColors.ink.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.arrow_up_arrow_down,
                size: 14,
                color: isDark ? Colors.white : AppColors.ink,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : AppColors.lightTextPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                CupertinoIcons.chevron_down,
                size: 12,
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSortActionSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return MokoActionSheet(
          title: const Text(
            'Urutkan Chapter',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          message: const Text('Pilih urutan daftar chapter'),
          actions: <MokoActionSheetAction>[
            MokoActionSheetAction(
              isDefaultAction: _newestFirst,
              onPressed: () {
                Navigator.pop(ctx);
                if (!_newestFirst) {
                  HapticFeedback.lightImpact();
                  setState(() {
                    _newestFirst = true;
                    _displayCount = _pageSize;
                  });
                }
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_newestFirst) ...[
                    Icon(CupertinoIcons.checkmark_alt, size: 18, color: isDark ? Colors.white : AppColors.ink),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    'Terbaru ke Terlama',
                    style: TextStyle(
                      fontWeight: _newestFirst ? FontWeight.w700 : FontWeight.w500,
                      color: _newestFirst ? (isDark ? Colors.white : AppColors.ink) : null,
                    ),
                  ),
                ],
              ),
            ),
            MokoActionSheetAction(
              isDefaultAction: !_newestFirst,
              onPressed: () {
                Navigator.pop(ctx);
                if (_newestFirst) {
                  HapticFeedback.lightImpact();
                  setState(() {
                    _newestFirst = false;
                    _displayCount = _pageSize;
                  });
                }
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (!_newestFirst) ...[
                    Icon(CupertinoIcons.checkmark_alt, size: 18, color: isDark ? Colors.white : AppColors.ink),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    'Terlama ke Terbaru',
                    style: TextStyle(
                      fontWeight: !_newestFirst ? FontWeight.w700 : FontWeight.w500,
                      color: !_newestFirst ? (isDark ? Colors.white : AppColors.ink) : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
          cancelButton: MokoActionSheetAction(
            isDestructiveAction: false,
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
        );
      },
    );
  }

  Widget _buildLazyLoadFooter({
    required int currentCount,
    required int totalCount,
    required String itemLabel,
    required bool isDark,
    required VoidCallback onLoadMore,
    required VoidCallback onShowAll,
  }) {
    final remaining = totalCount - currentCount;
    final nextBatch = remaining > _pageSize ? _pageSize : remaining;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.02)
            : AppColors.ink.withValues(alpha: 0.015),
        border: Border(
          top: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : AppColors.ink.withValues(alpha: 0.05),
            width: 0.8,
          ),
        ),
      ),
      child: Column(
        children: [
          Text(
            'Menampilkan $currentCount dari $totalCount $itemLabel (sisa $remaining)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                  onTap: onLoadMore,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                      border: Border.all(
                        color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.3),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.arrow_down_circle_fill, size: 14, color: isDark ? Colors.white : AppColors.ink),
                        const SizedBox(width: 6),
                        Text(
                          'Muat $nextBatch Lagi',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                  onTap: onShowAll,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : AppColors.ink.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : AppColors.ink.withValues(alpha: 0.08),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      'Tampilkan Semua',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white70 : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCol({
    required String top,
    required String label,
    Color? topColor,
    required bool isDark,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CountUpText(
            text: top,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: topColor ?? (isDark ? Colors.white : AppColors.darkSurface),
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalHairline(bool isDark) {
    return Container(
      width: 0.5,
      height: 30,
      color: isDark ? Colors.white12 : AppColors.ink12,
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    required bool isDark,
    required bool showDivider,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : AppColors.lightTextPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            thickness: 0.5,
            indent: 44,
            color: isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.ink.withValues(alpha: 0.06),
          ),
      ],
    );
  }

  Widget _circleGlassIcon({
    required IconData icon,
    required VoidCallback onTap,
    Color? iconColor,
    bool loading = false,
  }) {
    return RepaintBoundary(
      child: ClipOval(
        child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.darkSurfaceRaised80,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.20),
                width: 1.0,
              ),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
                child: Center(
                  child: loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Icon(icon, color: iconColor ?? Colors.white, size: 20),
                ),
              ),
            ),
          ),
      ),
    );
  }
}

/// Chapter Tile ala detail komik biasa (tanpa status baca — Komik
/// dewasa tidak punya layanan progres baca).
class _PojokChapterTile extends StatelessWidget {
  const _PojokChapterTile({
    required this.chapter,
    required this.index,
    required this.onTap,
    required this.isDark,
  });

  final PojokmangaChapter chapter;
  final int index;
  final VoidCallback onTap;
  final bool isDark;

  static final RegExp _chRegex1 = RegExp(r'(?:Chapter|Ch|Chap)\.?\s*(\d+(?:\.\d+)?)', caseSensitive: false);
  static final RegExp _chRegexDigits = RegExp(r'\b(\d+(?:\.\d+)?)\b');
  static final RegExp _chTitlePrefixRegex = RegExp(r'^(?:Chapter|Ch|Chap)\.?\s*\d+', caseSensitive: false);

  String get _chapterNumber {
    if (chapter.number > 0) return '${chapter.number}';
    final m = _chRegex1.firstMatch(chapter.label);
    if (m != null) return m.group(1)!;
    final anyDigits = _chRegexDigits.firstMatch(chapter.label);
    if (anyDigits != null) return anyDigits.group(1)!;
    return '$index';
  }

  String get _displayTitle {
    final numStr = _chapterNumber;
    final labelTrimmed = chapter.label.trim();
    if (labelTrimmed.isEmpty) {
      return 'Chapter $numStr';
    } else if (_chTitlePrefixRegex.hasMatch(labelTrimmed)) {
      return labelTrimmed;
    } else {
      return 'Chapter $numStr: $labelTrimmed';
    }
  }

  @override
  Widget build(BuildContext context) {
    final chNum = _chapterNumber;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
       // Chapter Squircle Badge
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : AppColors.ink.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : AppColors.ink.withValues(alpha: 0.10),
                    width: 0.8,
                  ),
                ),
                child: Center(
                  child: Text(
                    chNum,
                    maxLines: 1,
                    style: TextStyle(
                      color: isDark ? Colors.white : AppColors.ink,
                      fontSize: chNum.length >= 4 ? 11 : (chNum.length >= 3 ? 13 : 16),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

       // Title & Date
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : AppColors.lightTextPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      chapter.date.isNotEmpty ? chapter.date : 'Chapter $chNum',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

       // Trailing Read Icon in Circular Glass
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.10)
                      : AppColors.ink.withValues(alpha: 0.06),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.book_fill,
                  size: 12.5,
                  color: isDark ? Colors.white : AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Expandable text with animated crossfade and Cupertino chevron
class _ExpandableText extends StatefulWidget {
  const _ExpandableText({required this.text});
  final String text;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 200),
          crossFadeState: _expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          firstChild: Text(
            widget.text,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.justify,
            style: TextStyle(
              fontSize: 14,
              height: 1.55,
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
          ),
          secondChild: Text(
            widget.text,
            textAlign: TextAlign.justify,
            style: TextStyle(
              fontSize: 14,
              height: 1.55,
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _expanded = !_expanded);
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _expanded ? 'Sembunyikan' : 'Selengkapnya',
                style: TextStyle(
                  color: isDark ? Colors.white : AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                _expanded ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
                size: 12,
                color: isDark ? Colors.white : AppColors.ink,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

extension on PojokmangaSeriesDetail {
  String get typeLabel {
    if (type.isEmpty) return '';
    return type[0].toUpperCase() + type.substring(1);
  }
}
