import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/adult_content_service.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../data/models/yurinime_model.dart';
import '../data/yurinime_repository.dart';
import 'widgets/yurinime_card.dart';
import 'yurinime_browse_screen.dart';
import 'yurinime_player_screen.dart';

/// Detail series Yurinime: info lengkap, genre chips, sinopsis,
/// daftar episode, rekomendasi.
class YurinimeDetailScreen extends StatefulWidget {
  final String seriesSlug;

  const YurinimeDetailScreen({super.key, required this.seriesSlug});

  @override
  State<YurinimeDetailScreen> createState() => _YurinimeDetailScreenState();
}

class _YurinimeDetailScreenState extends State<YurinimeDetailScreen> {
  final _repo = YurinimeRepository.instance;
  YurinimeSeriesDetail? _detail;
  bool _isLoading = true;
  String? _errorMessage;
  bool _synopsisExpanded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final detail = await _repo.getSeries(widget.seriesSlug);
    if (!mounted) return;
    setState(() {
      _detail = detail;
      _isLoading = false;
      if (detail == null) {
        _errorMessage = 'Gagal memuat detail series.';
      }
    });
  }

  void _openEpisode(YurinimeEpisode ep) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => YurinimePlayerScreen(
          episodeSlug: ep.episodeKey,
          episodeTitle: ep.title,
          seriesSlug: widget.seriesSlug,
          posterUrl: _detail?.poster ?? '',
     // Teruskan daftar episode series (batch + Ep 01-08) supaya
     // player tidak memakai episode_list halaman episode yang
     // cuma berisi 3 episode.
          seriesEpisodes: _detail?.episodes ?? [],
        ),
      ),
    );
  }

  void _openGenre(YurinimeGenre genre) {
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => YurinimeBrowseScreen(
          initialGenreSlug: genre.slug,
          initialGenreName: genre.name,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurfaceRaised : AppColors.lightBackground;
    final textPrimary = isDark ? Colors.white : AppColors.darkCard;
    final textMuted = isDark ? Colors.white60 : AppColors.lightTextMuted;
    final cardBg = isDark ? AppColors.darkSurface : Colors.white;

    if (!AdultContentService.instance.is18Unlocked) {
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
        ),
        body: const YurinimeLockedView(),
      );
    }

    final d = _detail;
    return Scaffold(
      backgroundColor: bg,
      body: _isLoading
          ? const Center(child: CupertinoActivityIndicator(radius: 16))
          : _errorMessage != null || d == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _errorMessage ?? 'Detail tidak ditemukan.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: textMuted),
                    ),
                    const SizedBox(height: 16),
                    CupertinoButton.filled(
                      onPressed: _load,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            )
          : CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
        // ── 1. APP BAR + AMBIENT BACKDROP ala detail anime biasa ──
                SliverAppBar(
                  expandedHeight: 240,
                  pinned: true,
                  stretch: true,
                  automaticallyImplyLeading: false,
                  backgroundColor: (isDark
                          ? AppColors.darkSurfaceRaised
                          : Colors.white)
                      .withValues(alpha: 0.85),
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  leading: Padding(
                    padding: const EdgeInsets.only(left: 12.0),
                    child: Center(
                      child: _glassCircleButton(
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
                      final t =
                          (1 - ((currentH - minH) / (maxH - minH)))
                              .clamp(0.0, 1.0);
                      final isCollapsed = t > 0.65;
                      return FlexibleSpaceBar(
                        stretchModes: const [
                          StretchMode.zoomBackground,
                          StretchMode.blurBackground,
                        ],
                        centerTitle: true,
                        titlePadding: const EdgeInsets.only(
                          left: 56,
                          right: 16,
                          bottom: 14,
                        ),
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
                              color: textPrimary,
                            ),
                          ),
                        ),
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (d.poster.isNotEmpty)
                              AppNetworkImage(
                                url: d.poster,
                                fit: BoxFit.cover,
                                borderRadius: 0,
                                memCacheWidth: 600,
                              )
                            else
                              Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: AppColors.darkHeroGradient,
                                  ),
                                ),
                              ),
                            RepaintBoundary(
                              child: ClipRect(
                                child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          AppColors.ink
                                              .withValues(alpha: 0.35),
                                          AppColors.ink
                                              .withValues(alpha: 0.60),
                                          bg.withValues(alpha: 0.95),
                                          bg,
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
        // ── 2. HERO POSTER & IDENTITAS ala detail anime biasa ──
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
              // Poster squircle mengambang (114x164 + border + bayangan).
                            Container(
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
                                    color: AppColors.ink.withValues(
                                      alpha: isDark ? 0.45 : 0.16,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                                child: AppNetworkImage(
                                  url: d.poster,
                                  fit: BoxFit.cover,
                                  borderRadius: 0,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                 // Kapsul genre (maks 4) di atas judul.
                                  if (d.genres.isNotEmpty)
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: d.genres.take(4).map((g) {
                                        return BouncyTap(
                                          onTap: () => _openGenre(g),
                                          child: Container(
                                            padding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? AppColors.darkSurfaceRaised
                                                  : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(AppMetrics.pillRadius),
                                              border: Border.all(
                                                color: isDark
                                                    ? Colors.white.withValues(
                                                        alpha: 0.14,
                                                      )
                                                    : AppColors.ink.withValues(
                                                        alpha: 0.08,
                                                      ),
                                                width: 1.0,
                                              ),
                                            ),
                                            child: Text(
                                              g.name,
                                              style: TextStyle(
                                                color: textPrimary,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  if (d.genres.isNotEmpty)
                                    const SizedBox(height: 8),
                                  Text(
                                    d.title,
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                      letterSpacing: -0.4,
                                      height: 1.22,
                                    ),
                                  ),
                                  if (d.altTitle.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      d.altTitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Text(
                                    [
                                      if (d.info.type.isNotEmpty)
                                        d.info.type,
                                      '${d.episodeCount} episode',
                                      if (d.info.status.isNotEmpty)
                                        d.info.status,
                                      if (d.info.season.isNotEmpty)
                                        d.info.season,
                                    ].join(' • '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: textMuted,
                                    ),
                                  ),
                                  if (d.followers > 0) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      '${d.followers} pengikut',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                  if (d.info.censor.toLowerCase() ==
                                      'uncensored') ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.25,
                                          ),
                                          width: 0.7,
                                        ),
                                      ),
                                      child: const Text(
                                        'UNCEN',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
            // Tombol putar utama ala detail anime biasa.
                        if (d.episodes.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          BubbleCta(
                            icon: CupertinoIcons.play_fill,
                            label:
                                'Tonton Sekarang (${d.episodes.first.isBatch ? 'Batch' : 'Episode ${d.episodes.first.number}'})',
                            onTap: () => _openEpisode(d.episodes.first),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        // ── Info lengkap (ala detail anime: header + kartu
        // radius 22 + bayangan + baris berikon + divider) ──
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Informasi Detail',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.lightBorder,
                              width: 0.6,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.ink.withValues(
                                  alpha: isDark ? 0.20 : 0.03,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            children: _infoRows(d, textPrimary, textMuted, isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        // ── Sinopsis ──
                if (d.synopsis.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sinopsis',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                              border: Border.all(
                                color: isDark
                                    ? AppColors.darkBorder
                                    : AppColors.lightBorder,
                                width: 0.6,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.ink.withValues(
                                    alpha: isDark ? 0.20 : 0.03,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  d.synopsis,
                                  maxLines: _synopsisExpanded ? null : 4,
                                  overflow: _synopsisExpanded
                                      ? TextOverflow.visible
                                      : TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.6,
                                    color: isDark ? Colors.white.withValues(alpha: 0.8) : AppColors.darkDivider,
                                  ),
                                ),
                                CupertinoButton(
                                  padding: EdgeInsets.zero,
                                  onPressed: () => setState(
                                    () => _synopsisExpanded = !_synopsisExpanded,
                                  ),
                                  child: Text(
                                    _synopsisExpanded
                                        ? 'Tutup'
                                        : 'Baca selengkapnya',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
        // ── Daftar episode (grouped card ala detail anime) ──
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: Row(
                      children: [
                        Text(
                          'Daftar Episode',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : AppColors.ink.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                          ),
                          child: Text(
                            '${d.episodes.length}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder,
                          width: 0.6,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.ink.withValues(
                              alpha: isDark ? 0.20 : 0.03,
                            ),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                        child: d.episodes.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(28.0),
                                child: Center(
                                  child: Text(
                                    'Belum ada episode tersedia',
                                    style: TextStyle(
                                      color: textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                physics:
                                    const NeverScrollableScrollPhysics(),
                                padding: EdgeInsets.zero,
                                itemCount: d.episodes.length,
                                separatorBuilder: (ctx, i) => Divider(
                                  height: 1,
                                  thickness: 0.5,
                                  indent: 68,
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : AppColors.ink.withValues(alpha: 0.06),
                                ),
                                itemBuilder: (_, i) {
                                  final ep = d.episodes[i];
                                  return BouncyTap(
                                    onTap: () => _openEpisode(ep),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 48,
                                            height: 48,
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.08,
                                                    )
                                                  : AppColors.ink.withValues(
                                                      alpha: 0.05,
                                                    ),
                                              borderRadius:
                                                  BorderRadius.circular(AppMetrics.cardRadius),
                                            ),
                                            child: Center(
                                              child: Text(
                                                ep.numberLabel,
                                                style: TextStyle(
                                                  fontSize:
                                                      ep.isBatch ? 11 : 15,
                                                  fontWeight: FontWeight.w800,
                                                  color: textPrimary,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  ep.title,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: textPrimary,
                                                  ),
                                                ),
                                                if (ep.date.isNotEmpty)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                      top: 2,
                                                    ),
                                                    child: Text(
                                                      '${ep.sub} • ${ep.date}',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: textMuted,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          Icon(
                                            CupertinoIcons.play_circle_fill,
                                            color: const Color(
                                              0xFFFFB43A,
                                            ).withValues(alpha: 0.85),
                                            size: 26,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                  ),
                ),
        // ── Rekomendasi ──
                if (d.recommendations.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                      child: Text(
                        'Rekomendasi Terkait',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: YurinimeCardGrid(
                      cards: d.recommendations,
                      heroSection: 'rec',
                      onTap: (card) {
                        Navigator.pushReplacement(
                          context,
                          CupertinoPageRoute(
                            builder: (_) => YurinimeDetailScreen(
                              seriesSlug: card.seriesSlug,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 28)),
              ],
            ),
    );
  }

  Widget _glassCircleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return BouncyTap(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.ink.withValues(alpha: 0.35),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.25),
          ),
        ),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }

 /// Baris info dengan divider di antara baris yang terisi saja
 /// (pola `_buildInfoRow` detail anime).
  List<Widget> _infoRows(
    YurinimeSeriesDetail d,
    Color textPrimary,
    Color textMuted,
    bool isDark,
  ) {
    final rows = <Widget>[];
    void add(IconData icon, String label, String value) {
      if (value.isEmpty) return;
      if (rows.isNotEmpty) {
        rows.add(
          Divider(
            height: 1,
            thickness: 0.5,
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : AppColors.ink.withValues(alpha: 0.06),
          ),
        );
      }
      rows.add(_infoRow(icon, label, value, textPrimary, textMuted));
    }

    add(CupertinoIcons.film, 'Studio', d.info.studio);
    add(CupertinoIcons.calendar, 'Rilis', d.info.releasedYear);
    add(CupertinoIcons.globe, 'Negara', d.info.country);
    add(CupertinoIcons.person, 'Fansub', d.info.fansub);
    add(CupertinoIcons.calendar, 'Tanggal Rilis', d.info.releasedDate);
    add(CupertinoIcons.clock, 'Terakhir Update', d.info.updatedDate);
    add(CupertinoIcons.person_2_fill, 'Pemeran', d.info.casts);
    return rows;
  }

  Widget _infoRow(
    IconData icon,
    String label,
    String value,
    Color textPrimary,
    Color textMuted,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: textMuted),
          const SizedBox(width: 12),
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
