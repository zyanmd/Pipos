import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/poster_card.dart';
import '../data/dracin_repository.dart';
import '../data/models/dracin_model.dart';
import 'dracin_detail_screen.dart';

/// Daftar drama berpaging untuk genre, unggulan, katalog, dan tag.
/// Gulir ke bawah memuat halaman berikutnya.
class DracinBrowseScreen extends StatefulWidget {
  final String title;
  final Future<DracinPagedModel> Function(int page) loader;

  const DracinBrowseScreen({
    super.key,
    required this.title,
    required this.loader,
  });

  @override
  State<DracinBrowseScreen> createState() => _DracinBrowseScreenState();
}

class _DracinBrowseScreenState extends State<DracinBrowseScreen> {
  final ScrollController _scrollController = ScrollController();
  final List<DracinCardModel> _items = [];
  int _page = 0;
  bool _hasNext = true;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadNext();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 600) _loadNext();
  }

  Future<void> _loadNext() async {
    if (_loadingMore || !_hasNext) return;
    final generation = _loadGeneration;
    setState(() {
      _loadingMore = true;
      if (_page == 0) _loading = true;
    });
    try {
      final next = await widget.loader(_page + 1);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _page = next.page > _page ? next.page : _page + 1;
        _hasNext = next.hasNext && next.items.isNotEmpty;
    // Backend kadang mengulang item antar halaman, jangan dobel.
        final seen = _items
            .map((e) => '${e.provider}|${e.bookId}|${e.slug}')
            .toSet();
        _items.addAll(next.items.where(
            (e) => seen.add('${e.provider}|${e.bookId}|${e.slug}')));
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (_items.isEmpty) _error = 'Gagal memuat drama. Coba lagi nanti.';
      });
    }
  }

  Future<void> _refresh() async {
  // Batalkan hasil load yang sedang jalan supaya tidak menimpa refresh,
  // dan jangan sampai refresh tertahan flag loadingMore lama.
    _loadGeneration++;
    _loadingMore = false;
    setState(() {
      _items.clear();
      _page = 0;
      _hasNext = true;
      _error = null;
    });
    await _loadNext();
  }

  void _openDetail(DracinCardModel item) {
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => DracinDetailScreen(
          slug: item.slug,
          provider: item.provider,
          bookId: item.bookId,
          initialTitle: item.displayTitle,
          initialPoster: item.poster,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: CupertinoButton(
          padding: const EdgeInsets.all(8),
          onPressed: () => Navigator.pop(context),
          child: Icon(
            CupertinoIcons.back,
            size: 22,
            color: isDark ? Colors.white : AppColors.ink,
          ),
        ),
        title: Text(
          widget.title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: isDark
                ? AppColors.iosTextPrimaryDark
                : AppColors.iosTextPrimaryLight,
          ),
        ),
      ),
      body: _buildBody(isDark),
    );
  }

  Widget _buildBody(bool isDark) {
    if (_loading && _items.isEmpty) {
      return const Center(child: CupertinoActivityIndicator(radius: 14));
    }
    if (_error != null && _items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.exclamationmark_triangle,
                size: 44,
                color: AppColors.primary,
              ),
              const SizedBox(height: 14),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white : AppColors.ink,
                ),
              ),
              const SizedBox(height: 16),
              CupertinoButton(
                color: isDark ? Colors.white : AppColors.ink,
                borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                onPressed: _refresh,
                child: Text(
                  'Coba Lagi',
                  style: TextStyle(
                    color: isDark ? AppColors.ink : Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.film,
              size: 40,
              color: isDark ? Colors.white24 : AppColors.ink26,
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada drama di sini',
              style: TextStyle(
                fontSize: 15,
                color: isDark ? Colors.white54 : AppColors.ink45,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      color: isDark ? AppColors.primary : AppColors.amberDeep,
      onRefresh: _refresh,
      child: GridView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          24 + Responsive.bottomNavPadding(context),
        ),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 160,
          mainAxisSpacing: 14,
          crossAxisSpacing: 12,
          childAspectRatio: 0.58,
        ),
        itemCount: _items.length + (_loadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _items.length) {
            return const Center(
              child: CupertinoActivityIndicator(radius: 12),
            );
          }
          final item = _items[index];
          return PosterCard(
            title: item.displayTitle,
            imageUrl: item.poster,
            subtitle: item.episodeCount > 0
                ? '${item.episodeCount} Episode'
                : (item.genres.isNotEmpty ? item.genres.first : null),
            onTap: () => _openDetail(item),
          );
        },
cacheExtent: 400,
),
    );
  }
}

/// Daftar genre atau tag drama, ketuk untuk membuka judulnya.
class DracinTaxonomyScreen extends StatefulWidget {
  final String title;
  final bool isGenre;

  const DracinTaxonomyScreen({
    super.key,
    required this.title,
    required this.isGenre,
  });

  @override
  State<DracinTaxonomyScreen> createState() => _DracinTaxonomyScreenState();
}

class _DracinTaxonomyScreenState extends State<DracinTaxonomyScreen> {
  final _repo = DracinRepository.instance;
  List<DracinTaxonomyModel> _items = const [];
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
    try {
      final items =
          widget.isGenre ? await _repo.getGenres() : await _repo.getTags();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat daftar. Coba lagi nanti.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: CupertinoButton(
          padding: const EdgeInsets.all(8),
          onPressed: () => Navigator.pop(context),
          child: Icon(
            CupertinoIcons.back,
            size: 22,
            color: isDark ? Colors.white : AppColors.ink,
          ),
        ),
        title: Text(
          widget.title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: isDark
                ? AppColors.iosTextPrimaryDark
                : AppColors.iosTextPrimaryLight,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CupertinoActivityIndicator(radius: 14))
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error!,
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark ? Colors.white : AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 16),
                      CupertinoButton(
                        color: isDark ? Colors.white : AppColors.ink,
                        borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                        onPressed: _load,
                        child: Text(
                          'Coba Lagi',
                          style: TextStyle(
                            color: isDark ? AppColors.ink : Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    24 + Responsive.bottomNavPadding(context),
                  ),
                  itemCount: _items.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        CupertinoPageRoute(
                          builder: (_) => DracinBrowseScreen(
                            title: item.name,
                            loader: (page) => widget.isGenre
                                ? _repo.getGenrePage(item.slug, page: page)
                                : _repo.getTagPage(item.slug, page: page),
                          ),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                          border: Border.all(
                            color: isDark
                                ? AppColors.iosHairlineDark
                                : AppColors.iosHairlineLight,
                            width: 0.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? AppColors.iosTextPrimaryDark
                                      : AppColors.iosTextPrimaryLight,
                                ),
                              ),
                            ),
                            Icon(
                              CupertinoIcons.chevron_right,
                              size: 16,
                              color: isDark
                                  ? AppColors.iosTextTertiaryDark
                                  : AppColors.iosTextTertiaryLight,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
