import 'dart:async';
import '../../../core/constants/app_colors.dart';

import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_metrics.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/ios_capsule_search_bar.dart';
import '../../../shared/widgets/shimmer_placeholder.dart';
import '../data/models/pojokmanga_model.dart';
import '../data/pojokmanga_repository.dart';
import 'widgets/pojokmanga_card.dart';

/// Pencarian Komik — selaras dengan pencarian komik biasa: capsule
/// search bar, riwayat pencarian, genre populer, skeleton loading,
/// pill ringkasan hasil. Debounce 500 ms, min 2 huruf, request lama
/// dibatalkan (CancelToken), hasil basi diabaikan (sequence guard),
/// hasil dideduplikasi per slug.
class PojokmangaSearchScreen extends StatefulWidget {
  const PojokmangaSearchScreen({super.key});

  @override
  State<PojokmangaSearchScreen> createState() => _PojokmangaSearchScreenState();
}

class _PojokmangaSearchScreenState extends State<PojokmangaSearchScreen> {
  final _repo = PojokmangaRepository.instance;
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  List<PojokmangaCard> _results = [];
  List<PojokmangaGenre> _genres = [];
  List<String> _history = [];
  bool _loading = false;
  bool _hasSearched = false;
  bool _hasMore = false;
  int _page = 1;
  int _total = 0;
  String? _error;

  Timer? _debounce;
  CancelToken? _cancelToken;
  int _searchSeq = 0;

  static const String _historyKey = 'recent_pojokmanga_searches';
  static const Color _accent = AppColors.primary;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadHistory();
    _loadGenres();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _cancelToken?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadGenres() async {
    final g = await _repo.getGenres();
    if (!mounted) return;
    g.sort((a, b) => b.count.compareTo(a.count));
    setState(() {
      _genres = g.take(10).toList();
    });
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _history = prefs.getStringList(_historyKey) ?? [];
    });
  }

  Future<void> _addToHistory(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    _history.remove(trimmed);
    _history.insert(0, trimmed);
    if (_history.length > 10) {
      _history = _history.sublist(0, 10);
    }
    await prefs.setStringList(_historyKey, _history);
    if (mounted) setState(() {});
  }

  Future<void> _removeFromHistory(String item) async {
    HapticFeedback.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    _history.remove(item);
    await prefs.setStringList(_historyKey, _history);
    if (mounted) setState(() {});
  }

  Future<void> _clearHistory() async {
    HapticFeedback.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
    if (mounted) {
      setState(() {
        _history.clear();
      });
    }
  }

  void _onQueryChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _search(q);
    });
  }

  Future<void> _search(String query, {bool loadMore = false}) async {
    final q = query.trim();
    if (q.length < 2) {
      _cancelToken?.cancel();
      setState(() {
        _results = [];
        _hasSearched = false;
        _loading = false;
        _error = null;
        _hasMore = false;
        _page = 1;
        _total = 0;
      });
      return;
    }

    if (!loadMore) _addToHistory(q);

    final seq = ++_searchSeq;
    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;
    final page = loadMore ? _page + 1 : 1;

    if (!loadMore) {
      setState(() {
        _loading = true;
        _error = null;
        _hasSearched = true;
      });
    }

    final res = await _repo.search(q, page: page, cancelToken: token);
    if (!mounted || seq != _searchSeq) return;
    if (token.isCancelled) return;

    final seen = <String>{};
    final merged = loadMore ? List<PojokmangaCard>.from(_results) : <PojokmangaCard>[];
    for (final c in res.results) {
      if (seen.add(c.slug)) merged.add(c);
    }
    setState(() {
      _results = merged;
      _total = res.total;
      _hasMore = res.hasNext;
      _page = page;
      _loading = false;
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _loading || !_hasMore) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 400) {
      _search(_controller.text, loadMore: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.isDesktop(context)
                    ? Responsive.maxContentWidth
                    : double.infinity,
              ),
              child: Column(
                children: [
         // Capsule Search Bar (seperti pencarian komik biasa)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: IosCapsuleSearchBar(
                      controller: _controller,
                      hintText: 'Cari judul komik...',
                      autoFocus: true,
                      onSubmitted: (val) => _search(val),
                      onChanged: _onQueryChanged,
                      onClear: () {
                        _controller.clear();
                        setState(() {
                          _results.clear();
                          _hasSearched = false;
                        });
                      },
                    ),
                  ),

         // Content Body: Suggestions / History OR Search Results
                  Expanded(
                    child: _loading && _results.isEmpty
                        ? GridView.builder(
                            padding: const EdgeInsets.all(16),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: Responsive.gridColumns(context),
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.60,
                            ),
                            itemCount: 6,
                            itemBuilder: (c, i) => const AnimeCardSkeleton(),
cacheExtent: 400,
)
                        : _error != null
                            ? ErrorState(
                                message: _error!,
                                onRetry: () => _search(_controller.text),
                              )
                            : _hasSearched
                                ? _results.isEmpty
                                    ? EmptyState(
                                        icon: CupertinoIcons.search,
                                        title: 'Komik tidak ditemukan',
                                        subtitle:
                                            'Coba gunakan kata kunci lain atau pilih rekomendasi kategori.',
                                      )
                                    : _buildResultsList(isDark)
                                : _buildSearchSuggestions(isDark),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchSuggestions(bool isDark) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: [
    // Recent Searches Section
        if (_history.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      CupertinoIcons.clock_fill,
                      size: 16,
                      color: _accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Riwayat Pencarian',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: isDark ? Colors.white : AppColors.ink87,
                    ),
                  ),
                ],
              ),
              BouncyTap(
                onTap: _clearHistory,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : AppColors.ink)
                        .withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  ),
                  child: Text(
                    'Hapus Semua',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white60 : AppColors.ink54,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _history.map((item) {
              return BouncyTap(
                scaleDown: 0.94,
                onTap: () {
                  HapticFeedback.selectionClick();
                  _controller.text = item;
                  _search(item);
                },
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : AppColors.ink.withValues(alpha: 0.08),
                      width: AppMetrics.borderWidth,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.search,
                        size: 14,
                        color: isDark ? Colors.white54 : AppColors.ink45,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        item,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : AppColors.ink87,
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => _removeFromHistory(item),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            CupertinoIcons.xmark,
                            size: 14,
                            color: isDark ? Colors.white38 : AppColors.ink45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
        ],

    // Popular Genres
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: _accent.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                CupertinoIcons.flame_fill,
                size: 16,
                color: _accent,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Kategori & Genre Populer',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: isDark ? Colors.white : AppColors.ink87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _genres.map((genre) {
            return BouncyTap(
              scaleDown: 0.94,
              onTap: () {
                HapticFeedback.selectionClick();
                _controller.text = genre.name;
                _search(genre.name);
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: isDark ? 0.14 : 0.09),
                  borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  border: Border.all(
                    color: _accent.withValues(alpha: isDark ? 0.30 : 0.22),
                    width: AppMetrics.borderWidth,
                  ),
                ),
                child: Text(
                  genre.name,
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.ink87,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 24),
    // Spotlight Discovery Card
        BubbleCard(
          padding: const EdgeInsets.all(18),
          radius: AppMetrics.cardRadius,
          borderColor:
              isDark ? _accent.withValues(alpha: 0.22) : null,
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_accent, AppColors.primary],
                  ),
                  borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                  boxShadow: [
                    BoxShadow(
                      color: _accent.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  CupertinoIcons.book_fill,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Koleksi Komik Lengkap',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: isDark ? Colors.white : AppColors.ink87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Temukan ribuan judul komik terbaru setiap hari.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: isDark ? Colors.white60 : AppColors.ink54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResultsList(bool isDark) {
    final total = _total > 0 ? _total : _results.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
    // Result summary pill
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  border: Border.all(
                    color: _accent.withValues(alpha: 0.30),
                    width: AppMetrics.borderWidth,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      CupertinoIcons.sparkles,
                      size: 14,
                      color: _accent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$total Komik Ditemukan',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: _accent,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'untuk "${_controller.text.trim()}"',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white60 : AppColors.ink54,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: Responsive.gridColumns(context),
              mainAxisSpacing: 14,
              crossAxisSpacing: 12,
              childAspectRatio: 0.60,
            ),
            itemCount: _results.length + (_hasMore ? 1 : 0),
            itemBuilder: (ctx, i) {
              if (i >= _results.length) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CupertinoActivityIndicator(radius: 12),
                  ),
                );
              }
              return PojokmangaCardWidget(
                card: _results[i],
                width: double.infinity,
              );
            },
cacheExtent: 400,
),
        ),
      ],
    );
  }
}
