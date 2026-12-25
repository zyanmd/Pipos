import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/ios_capsule_search_bar.dart';
import '../../../shared/widgets/poster_card.dart';
import '../data/anime_repository.dart';
import '../data/models/anime_model.dart';
import 'anime_detail_screen.dart';

class AnimeSearchScreen extends StatefulWidget {
  final String? initialQuery;
  final bool initialAiMode;
  const AnimeSearchScreen({
    super.key,
    this.initialQuery,
    this.initialAiMode = false,
  });

  @override
  State<AnimeSearchScreen> createState() => _AnimeSearchScreenState();
}

class _AnimeSearchScreenState extends State<AnimeSearchScreen> {
  final _controller = TextEditingController();
  final _repo = AnimeRepository.instance;
  List<AnimeModel> _results = [];
  bool _loading = false;
  bool _hasSearched = false;
  String? _error;
  List<String> _history = [];
  Timer? _debounceTimer;
 // Anti-spam: token untuk membatalkan request pencarian yang masih jalan
 // saat query berubah, nomor urut untuk mengabaikan respons basi, dan
 // query terakhir yang sudah ditembak (dedupe).
  CancelToken? _searchCancelToken;
  int _searchSeq = 0;
  String? _lastFiredQuery;

  static const String _historyKey = 'recent_anime_searches';
  static const List<Map<String, dynamic>> _popularGenres = [
    {'name': 'Action', 'icon': CupertinoIcons.flame_fill, 'color': Color(0xFFEF4444)},
    {'name': 'Romance', 'icon': CupertinoIcons.heart_fill, 'color': Color(0xFFEC4899)},
    {'name': 'Fantasy', 'icon': CupertinoIcons.sparkles, 'color': Color(0xFFFFB43A)},
    {'name': 'Comedy', 'icon': CupertinoIcons.smiley_fill, 'color': Color(0xFFF59E0B)},
    {'name': 'Isekai', 'icon': CupertinoIcons.arrow_2_circlepath, 'color': Color(0xFFFFB43A)},
    {'name': 'Slice of Life', 'icon': CupertinoIcons.leaf_arrow_circlepath, 'color': Color(0xFFFFB43A)},
    {'name': 'Supernatural', 'icon': CupertinoIcons.bolt_fill, 'color': Color(0xFFFFB43A)},
    {'name': 'Adventure', 'icon': CupertinoIcons.compass_fill, 'color': Color(0xFFF0A030)},
    {'name': 'Drama', 'icon': CupertinoIcons.film_fill, 'color': Color(0xFFF97316)},
    {'name': 'Sci-Fi', 'icon': CupertinoIcons.rocket_fill, 'color': Color(0xFF3B82F6)},
  ];

  @override
  void initState() {
    super.initState();
    _loadHistory();
    if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _search(widget.initialQuery);
      });
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchCancelToken?.cancel();
    _controller.dispose();
    super.dispose();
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

  Future<void> _search([String? query, bool fromDebounce = false]) async {
    _debounceTimer?.cancel();
    final q = (query ?? _controller.text).trim();
    if (q.isEmpty) {
      if (mounted) {
        setState(() {
          _results = [];
          _hasSearched = false;
          _loading = false;
          _error = null;
        });
      }
      return;
    }

    if (query != null && _controller.text != query) {
      _controller.text = query;
    }

    if (!fromDebounce) {
      _addToHistory(q);
      FocusScope.of(context).unfocus();
    }

  // Anti-spam: batalkan request pencarian sebelumnya yang masih jalan
  // (mis. request huruf lama saat user terus mengetik), dan abaikan
  // respons basi supaya hasil query lama tidak menimpa hasil terbaru.
    _searchCancelToken?.cancel();
    final cancelToken = CancelToken();
    _searchCancelToken = cancelToken;
    final seq = ++_searchSeq;
    _lastFiredQuery = q;

    setState(() {
      _loading = true;
      _hasSearched = true;
      _error = null;
    });

    try {
      final res = await _repo.search(q, cancelToken: cancelToken);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _results = res;
        _loading = false;
      });
    } catch (e) {
   // Request yang dibatalkan karena query berubah: diam, bukan error.
      if (e is DioException && e.type == DioExceptionType.cancel) return;
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _error = _repo.errorMessage(e);
        _loading = false;
      });
    }
  }

  void _onSearchChanged(String val) {
    _debounceTimer?.cancel();
    final trimmed = val.trim();
    if (trimmed.isEmpty) {
      _lastFiredQuery = null;
      setState(() {
        _results = [];
        _hasSearched = false;
        _loading = false;
        _error = null;
      });
      return;
    }

    if (trimmed.length >= 2) {
   // Dedupe: query yang sama dengan yang sudah dicari dan hasilnya
   // sudah tampil tidak ditembak ulang.
      if (trimmed != _lastFiredQuery || _results.isEmpty) {
        _debounceTimer = Timer(const Duration(milliseconds: 500), () {
          if (mounted) {
            _search(trimmed, true);
          }
        });
      }
    }
    setState(() {});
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
         // Modern Capsule Search Bar Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: IosCapsuleSearchBar(
                      controller: _controller,
                      hintText: 'Cari anime, karakter, genre...',
                      autoFocus:
                          widget.initialQuery == null ||
                          widget.initialQuery!.isEmpty,
                      onSubmitted: (val) => _search(val),
                      onChanged: _onSearchChanged,
                      onClear: () {
                        _debounceTimer?.cancel();
                        _searchCancelToken?.cancel();
                        _lastFiredQuery = null;
                        _controller.clear();
                        setState(() {
                          _results.clear();
                          _hasSearched = false;
                          _loading = false;
                          _error = null;
                        });
                      },
                    ),
                  ),

      // Content Body: Suggestions / History OR Search Results
            Expanded(
              child: _loading
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CupertinoActivityIndicator(radius: 14),
                          const SizedBox(height: 12),
                          Text(
                            'Mencari anime...',
                            style: TextStyle(
                              fontSize: 14,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _error != null
                      ? ErrorState(message: _error!, onRetry: () => _search())
                      : _hasSearched
                          ? _results.isEmpty
                              ? const EmptyState(
                                  icon: CupertinoIcons.search,
                                  title: 'Anime tidak ditemukan',
                                  subtitle: 'Coba gunakan kata kunci pencarian yang lain.',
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
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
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
                      color: const Color(0xFFFFB43A).withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      CupertinoIcons.clock_fill,
                      size: 15,
                      color: Color(0xFFFFB43A),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Riwayat Pencarian',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ],
              ),
              BouncyTap(
                onTap: _clearHistory,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  ),
                  child: Text(
                    'Hapus Semua',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white60 : Colors.black54,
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
                  _search(item);
                },
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF181822) : Colors.white,
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.08),
                      width: AppMetrics.borderWidth,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.search,
                        size: 13,
                        color: isDark ? Colors.white54 : Colors.black45,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        item,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => _removeFromHistory(item),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            CupertinoIcons.xmark,
                            size: 13,
                            color: isDark ? Colors.white38 : Colors.black45,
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

    // Popular Anime Genres
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: const Color(0xFFF97316).withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                CupertinoIcons.flame_fill,
                size: 15,
                color: Color(0xFFF97316),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Genre Populer',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _popularGenres.map((genre) {
            final name = genre['name'] as String;
            final icon = genre['icon'] as IconData;
            final color = genre['color'] as Color;

            return BouncyTap(
              scaleDown: 0.94,
              onTap: () {
                HapticFeedback.selectionClick();
                _search(name);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isDark ? 0.14 : 0.09),
                  borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  border: Border.all(
                    color: color.withValues(alpha: isDark ? 0.30 : 0.22),
                    width: AppMetrics.borderWidth,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 15, color: color),
                    const SizedBox(width: 7),
                    Text(
                      name,
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 24),
    // Modern Spotlight Discovery Card
        BubbleCard(
          padding: const EdgeInsets.all(18),
          radius: AppMetrics.cardRadius,
          borderColor: isDark
              ? const Color(0xFFFFB43A).withValues(alpha: 0.22)
              : null,
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFB43A), Color(0xFFFFB43A)],
                  ),
                  borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFB43A).withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  CupertinoIcons.sparkles,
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
                      'Pencarian Cerdas & Cepat',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ketik judul anime bahasa Jepang/Inggris, nama karakter, atau klik tag genre populer di atas.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: isDark ? Colors.white60 : Colors.black54,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
    // Result summary pill
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFB43A).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  border: Border.all(
                    color: const Color(0xFFFFB43A).withValues(alpha: 0.30),
                    width: AppMetrics.borderWidth,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      CupertinoIcons.sparkles,
                      size: 14,
                      color: Color(0xFFFFB43A),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_results.length} Anime Ditemukan',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFFFB43A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'untuk "${_controller.text}"',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_results.isEmpty)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                BubbleCard(
                  padding: const EdgeInsets.all(24),
                  radius: AppMetrics.cardRadius,
                  child: Column(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFB43A).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.search,
                          size: 28,
                          color: Color(0xFFFFB43A),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Tidak Ada Anime Ditemukan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Coba cari dengan ejaan judul alternatif atau ketuk salah satu genre populer.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: Responsive.gridColumns(context),
                mainAxisSpacing: 14,
                crossAxisSpacing: 12,
                childAspectRatio: 0.60,
              ),
              itemCount: _results.length,
              itemBuilder: (ctx, i) {
                final a = _results[i];
                return PosterCard(
                  title: a.title,
                  imageUrl: a.thumb,
                  subtitle: a.episode != null && a.episode!.isNotEmpty ? 'Ep ${a.episode}' : a.status,
                  badge: a.score != null ? '★ ${a.score}' : null,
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
cacheExtent: 400,
),
          ),
      ],
    );
  }
}
