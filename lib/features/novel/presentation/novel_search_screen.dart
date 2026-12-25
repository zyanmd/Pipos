import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../../shared/widgets/ios_capsule_search_bar.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../data/models/novel_model.dart';
import '../data/novel_repository.dart';
import 'novel_detail_screen.dart';

class NovelSearchScreen extends StatefulWidget {
  final String? initialGenre;

  const NovelSearchScreen({super.key, this.initialGenre});

  @override
  State<NovelSearchScreen> createState() => _NovelSearchScreenState();
}

class _NovelSearchScreenState extends State<NovelSearchScreen> {
  final _repo = NovelRepository.instance;
  final _searchController = TextEditingController();

  List<NovelItemModel> _results = [];
  List<NovelGenreModel> _genres = [];
  String? _selectedGenre;
  bool _loading = false;
  String? _error;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _selectedGenre = widget.initialGenre;
    _loadGenres();
    if (_selectedGenre != null && _selectedGenre!.isNotEmpty) {
      _fetchByGenre(_selectedGenre!);
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadGenres() async {
    final list = await _repo.getNovelGenres();
    if (mounted) {
      setState(() => _genres = list);
    }
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    if (query.trim().isEmpty) {
      if (_selectedGenre != null) {
        _fetchByGenre(_selectedGenre!);
      } else {
        setState(() {
          _results = [];
          _loading = false;
        });
      }
      return;
    }

    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      _executeSearch(query.trim());
    });
  }

  Future<void> _executeSearch(String query) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await _repo.searchNovels(query);
      if (!mounted) return;
      setState(() {
        _results = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Pencarian gagal: $e';
        _loading = false;
      });
    }
  }

  Future<void> _fetchByGenre(String genreSlug) async {
    setState(() {
      _selectedGenre = genreSlug;
      _loading = true;
      _error = null;
    });

    try {
      final res = await _repo.getNovelsByGenre(genreSlug);
      if (!mounted) return;
      setState(() {
        _results = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat genre: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: AmbientBackground(
        child: SafeArea(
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
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: IosCapsuleSearchBar(
                      controller: _searchController,
                      hintText: 'Cari judul web novel...',
                      autoFocus: widget.initialGenre == null,
                      onChanged: _onSearchChanged,
                      onSubmitted: (val) => _executeSearch(val),
                      onClear: () {
                        _searchController.clear();
                        _onSearchChanged('');
                        setState(() {
                          _selectedGenre = null;
                          _results.clear();
                          _error = null;
                        });
                      },
                    ),
                  ),

         // ── GENRE FILTER CHIPS ──
                  if (_genres.isNotEmpty) ...[
                    Container(
                      height: AppMetrics.compactHeight + 8,
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      child: ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                        itemCount: _genres.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (ctx, idx) {
                          final g = _genres[idx];
                          final isSelected = _selectedGenre == g.slug;
                          return BouncyTap(
                            scaleDown: 0.94,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              if (isSelected) {
                                setState(() {
                                  _selectedGenre = null;
                                  _results = [];
                                });
                              } else {
                                _fetchByGenre(g.slug);
                              }
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFFFFB43A)
                                    : (isDark ? const Color(0xFF181822) : Colors.white),
                                borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFFFFB43A)
                                      : (isDark
                                          ? Colors.white.withValues(alpha: 0.12)
                                          : Colors.black.withValues(alpha: 0.08)),
                                  width: AppMetrics.borderWidth,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: const Color(0xFFFFB43A).withValues(alpha: 0.35),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Text(
                                g.name,
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : (isDark ? Colors.white70 : Colors.black87),
                                  fontSize: AppMetrics.compactFontSize,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],

         // ── RESULTS LIST ──
                  Expanded(
                    child: _loading
                        ? Center(
                            child: CupertinoActivityIndicator(
                              radius: 14,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                          )
                        : _error != null
                            ? Center(
                                child: Text(
                                  _error!,
                                  style: TextStyle(
                                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            : _results.isEmpty
                                ? Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 58,
                                            height: 58,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFFB43A).withValues(alpha: 0.12),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              CupertinoIcons.book_fill,
                                              size: 28,
                                              color: Color(0xFFFFB43A),
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          Text(
                                            _searchController.text.isNotEmpty
                                                ? 'Tidak ada novel yang cocok dengan "${_searchController.text}"'
                                                : 'Cari Ribuan Web Novel & Light Novel',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: isDark ? Colors.white : Colors.black87,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Ketik judul di kotak pencarian atau ketuk salah satu genre di atas.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: isDark ? Colors.white38 : Colors.black45,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    itemCount: _results.length,
                                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                                    itemBuilder: (ctx, idx) {
                                      final item = _results[idx];
                                      return _buildNovelSearchCard(item, isDark);
                                    },
                                  ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNovelSearchCard(
    NovelItemModel item,
    bool isDark,
  ) {
    return BubbleCard(
      padding: EdgeInsets.zero,
      radius: AppMetrics.cardRadius,
      onTap: () {
        Navigator.of(context).push(
          CupertinoPageRoute(
            builder: (_) => NovelDetailScreen(
              slug: item.slug,
              initialTitle: item.title,
              initialPoster: item.poster,
            ),
          ),
        );
      },
      child: Row(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(AppMetrics.cardRadius),
            ),
            child: SizedBox(
              width: 82,
              height: 112,
              child: AppNetworkImage(
                url: item.effectivePosterUrl,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    ),
                    child: Text(
                      item.type,
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (item.latestChapter.isNotEmpty)
                    Text(
                      item.latestChapter,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      ),
                    ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 15, color: Colors.amber),
                      const SizedBox(width: 4),
                      Text(
                        item.rating.toStringAsFixed(1),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        item.status,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: item.status.toLowerCase().contains('ongoing')
                              ? AppColors.brandGreen
                              : Colors.orange,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Icon(
            CupertinoIcons.chevron_right,
            size: 18,
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          ),
          const SizedBox(width: 14),
        ],
      ),
    );
  }
}
