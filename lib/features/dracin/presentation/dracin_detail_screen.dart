import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/glass_container.dart';
import '../data/dracin_history_service.dart';
import '../data/dracin_repository.dart';
import '../data/models/dracin_model.dart';
import 'dracin_player_screen.dart';

/// Detail screen for a Nartodrama (Dracin) short drama.
/// Apple TV-style: blurred backdrop, squircle poster, genre pills, synopsis,
/// and a grid of episodes that opens the player.
class DracinDetailScreen extends StatefulWidget {
  final String slug;
  final String? provider;
  final String? bookId;
  final String? initialTitle;
  final String? initialPoster;

  const DracinDetailScreen({
    super.key,
    required this.slug,
    this.provider,
    this.bookId,
    this.initialTitle,
    this.initialPoster,
  });

  @override
  State<DracinDetailScreen> createState() => _DracinDetailScreenState();
}

class _DracinDetailScreenState extends State<DracinDetailScreen> {
  final _repo = DracinRepository.instance;
  final ScrollController _scrollController = ScrollController();

  DracinDetailModel? _detail;
  DracinHistoryModel? _history;
  bool _loading = true;
  String? _error;
  bool _synopsisExpanded = false;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _repo.getDetail(
        widget.slug,
        provider: widget.provider,
        bookId: widget.bookId,
        title: widget.initialTitle,
      );
      final history = await DracinHistoryService.instance.find(
        slug: res.slug.isNotEmpty ? res.slug : widget.slug,
        provider:
            res.provider.isNotEmpty ? res.provider : (widget.provider ?? ''),
        bookId: res.bookId.isNotEmpty ? res.bookId : (widget.bookId ?? ''),
      );
      if (!mounted) return;
      setState(() {
        _detail = res;
        _history = history;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat detail drama: $e';
        _loading = false;
      });
    }
  }

  Future<void> _playEpisode(int episode, {int resumeSeconds = 0}) async {
    final detail = _detail;
    if (detail == null) return;
    HapticFeedback.lightImpact();
    await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => DracinPlayerScreen(
          slug: detail.slug,
          provider: detail.provider.isNotEmpty
              ? detail.provider
              : (widget.provider ?? ''),
          bookId:
              detail.bookId.isNotEmpty ? detail.bookId : (widget.bookId ?? ''),
          initialEpisode: episode,
          resumeSeconds: resumeSeconds,
          title: detail.displayTitle,
          poster: detail.poster,
          totalEpisodes: detail.episodeCount,
          episodes: detail.episodes,
        ),
      ),
    );
    final history = await DracinHistoryService.instance.find(
      slug: detail.slug,
      provider: detail.provider,
      bookId: detail.bookId,
    );
    if (mounted) setState(() => _history = history);
  }

  void _openRelated(DracinRelatedModel related) {
    final slug = related.slug;
    if (slug.isEmpty) return;
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => DracinDetailScreen(
          slug: slug,
          initialTitle: related.title,
          initialPoster: related.poster,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final detail = _detail;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          if (detail != null && detail.poster.isNotEmpty)
            Positioned.fill(
       // Backdrop blur cukup dari gambar kecil, hasil akhirnya sama
       // tapi decode dan blur jauh lebih ringan saat scroll.
              child: RepaintBoundary(
                child: AppNetworkImage(
                    url: detail.poster,
                    fit: BoxFit.cover,
                    borderRadius: 0,
                    memCacheWidth: 360,
                    memCacheHeight: 540,
                    filterQuality: FilterQuality.low,
                ),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? [
                        AppColors.darkBackground.withValues(alpha: 0.78),
                        AppColors.darkBackground
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.82),
                        AppColors.lightBackground
                      ],
              ),
            ),
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverAppBar(
                  pinned: true,
                  floating: true,
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  leadingWidth: 58,
                  leading: Padding(
                    padding: const EdgeInsets.only(left: 10, top: 4),
                    child: Center(
                      child: GlassContainer(
                        height: 40,
                        width: 40,
                        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                        blur: 16,
                        color: isDark
                            ? AppColors.ink.withValues(alpha: 0.35)
                            : Colors.white.withValues(alpha: 0.6),
                        child: GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Icon(
                            CupertinoIcons.back,
                            size: 16,
                            color: isDark ? Colors.white : AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  titleSpacing: 4,
                ),
                if (_loading)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(48),
                      child:
                          Center(child: CupertinoActivityIndicator(radius: 14)),
                    ),
                  )
                else if (_error != null && detail == null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.exclamationmark_triangle,
                              size: 48,
                              color: AppColors.primary,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: isDark ? Colors.white : AppColors.ink,
                                  fontSize: 14),
                            ),
                            const SizedBox(height: 18),
                            CupertinoButton(
                              color: isDark ? Colors.white : AppColors.ink,
                              borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                              onPressed: _loadDetail,
                              child: Text(
                                'Coba Lagi',
                                style: TextStyle(
                                  color: isDark ? AppColors.ink : Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (detail != null)
                  SliverToBoxAdapter(child: _buildContent(detail, isDark)),
                SliverToBoxAdapter(
                  child: SizedBox(height: Responsive.bottomNavPadding(context)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(DracinDetailModel detail, bool isDark) {
    final title = detail.displayTitle;
    final poster =
        detail.poster.isNotEmpty ? detail.poster : (widget.initialPoster ?? '');
    final synopsis = detail.description.trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                child: AppNetworkImage(
                  url: poster,
                  width: 132,
                  height: 190,
                  fit: BoxFit.cover,
                  borderRadius: 20,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: isDark
                            ? AppColors.iosTextPrimaryDark
                            : AppColors.iosTextPrimaryLight,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _Pill(
                          label: '${detail.episodeCount} Episode',
                          color: AppColors.primary,
                          isDark: isDark,
                        ),
                        ...detail.tags.take(4).map(
                              (t) => _Pill(
                                  label: t,
                                  color: AppColors.primary,
                                  isDark: isDark),
                            ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    BouncyTap(
                      onTap: detail.episodes.isNotEmpty
                          ? () => _history != null
                              ? _playEpisode(
                                  _history!.episode,
                                  resumeSeconds: _history!.isFinished
                                      ? 0
                                      : _history!.positionSeconds,
                                )
                              : _playEpisode(detail.episodes.first.episode)
                          : null,
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                          gradient: const LinearGradient(
                            colors: [AppColors.primary, AppColors.primary],
                          ),
                        ),
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(CupertinoIcons.play_fill,
                                  size: 18, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(
                                _history != null
                                    ? 'Lanjut Episode ${_history!.episode}'
                                    : 'Putar Episode 1',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (synopsis.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              'Sinopsis',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: isDark
                    ? AppColors.iosTextPrimaryDark
                    : AppColors.iosTextPrimaryLight,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              synopsis,
              maxLines: _synopsisExpanded ? null : 4,
              overflow: _synopsisExpanded ? null : TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: isDark
                    ? AppColors.iosTextSecondaryDark
                    : AppColors.iosTextSecondaryLight,
              ),
            ),
            if (synopsis.length > 160)
              GestureDetector(
                onTap: () =>
                    setState(() => _synopsisExpanded = !_synopsisExpanded),
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _synopsisExpanded ? 'Tutup' : 'Selengkapnya',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 22),
          Text(
            'Episode',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: isDark
                  ? AppColors.iosTextPrimaryDark
                  : AppColors.iosTextPrimaryLight,
            ),
          ),
          const SizedBox(height: 12),
          if (detail.episodes.isEmpty)
            Text(
              'Belum ada episode.',
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.iosTextTertiaryDark
                    : AppColors.iosTextTertiaryLight,
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 6,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.15,
              ),
              itemCount: detail.episodes.length,
              itemBuilder: (context, index) {
                final ep = detail.episodes[index];
                final isLastWatched = _history?.episode == ep.episode;
                return BouncyTap(
                  onTap: () => _playEpisode(
                    ep.episode,
                    resumeSeconds:
                        isLastWatched && !(_history?.isFinished ?? true)
                            ? _history!.positionSeconds
                            : 0,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isLastWatched
                          ? AppColors.primary.withValues(alpha: 0.22)
                          : isDark
                              ? Colors.white.withValues(alpha: 0.09)
                              : AppColors.ink.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                      border: Border.all(
                        color: isDark
                            ? AppColors.iosHairlineDark
                            : AppColors.iosHairlineLight,
                        width: 0.5,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        ep.displayLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.iosTextPrimaryDark
                              : AppColors.iosTextPrimaryLight,
                        ),
                      ),
                    ),
                  ),
                );
              },
cacheExtent: 400,
),
          if (detail.related.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'Serupa',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: isDark
                    ? AppColors.iosTextPrimaryDark
                    : AppColors.iosTextPrimaryLight,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 200,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: detail.related.length,
                separatorBuilder: (context, index) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final related = detail.related[index];
                  return SizedBox(
                    width: 116,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BouncyTap(
                          onTap: () => _openRelated(related),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                            child: AppNetworkImage(
                              url: related.poster,
                              width: 116,
                              height: 164,
                              fit: BoxFit.cover,
                              borderRadius: 14,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          related.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                            color: isDark
                                ? AppColors.iosTextPrimaryDark
                                : AppColors.iosTextPrimaryLight,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color color;
  final bool isDark;
  const _Pill({required this.label, required this.color, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.25 : 0.14),
        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 0.5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
