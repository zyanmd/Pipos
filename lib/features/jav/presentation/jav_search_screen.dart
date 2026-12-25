import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/adult_content_service.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/app_bars.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../../shared/widgets/ios_capsule_search_bar.dart';
import '../data/models/jav_model.dart';
import '../data/jav_repository.dart';
import 'jav_player_screen.dart';

class JavSearchScreen extends StatefulWidget {
  final String? initialQuery;

  const JavSearchScreen({
    super.key,
    this.initialQuery,
  });

  @override
  State<JavSearchScreen> createState() => _JavSearchScreenState();
}

class _JavSearchScreenState extends State<JavSearchScreen> {
  final _repo = JavRepository.instance;
  late final TextEditingController _searchController;
  final ScrollController _scrollController = ScrollController();

  List<JavVideoModel> _results = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasSearched = false;
  int _currentPage = 1;
  bool _hasMore = true;
  String? _errorMessage;

  String _selectedSort = 'relevant';
  final Map<String, String> _sortOptions = {
    'relevant': 'Relevan',
    'views': 'Terpopuler',
    'latest': 'Terbaru',
  };

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery ?? '');
    _scrollController.addListener(_onScroll);

    if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _performSearch(widget.initialQuery!, page: 1);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 300 &&
        !_isLoadingMore &&
        _hasMore &&
        !_isLoading) {
      _loadMore();
    }
  }

  Future<void> _performSearch(String query, {int page = 1}) async {
    if (!AdultContentService.instance.is18Unlocked) {
      setState(() {
        _isLoading = false;
      });
      return;
    }
    final q = query.trim();
    if (q.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _hasSearched = true;
      _errorMessage = null;
      _currentPage = page;
    });

    try {
      final list = await _repo.search(
        q,
        page: page,
        sort: _selectedSort,
      );
      if (mounted) {
        setState(() {
          _results = list;
          _isLoading = false;
          _hasMore = list.isNotEmpty;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Gagal melakukan pencarian: $e';
        });
      }
    }
  }

  Future<void> _loadMore() async {
    final q = _searchController.text.trim();
    if (q.isEmpty || _isLoadingMore || !_hasMore) return;

    setState(() => _isLoadingMore = true);
    final nextPage = _currentPage + 1;

    try {
      final list = await _repo.search(
        q,
        page: nextPage,
        sort: _selectedSort,
      );
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
          if (list.isNotEmpty) {
            _results.addAll(list);
            _currentPage = nextPage;
          } else {
            _hasMore = false;
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  void _onSortChanged(String sort) {
    if (_selectedSort == sort) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedSort = sort);
    if (_searchController.text.trim().isNotEmpty) {
      _performSearch(_searchController.text.trim(), page: 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF15151D) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF221A33);
    final textMuted = isDark ? Colors.white54 : const Color(0xFF8E8E93);

    if (!AdultContentService.instance.is18Unlocked) {
      return AmbientBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: const FloatingBubbleAppBar(title: 'Pencarian JAV'),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: BubbleCard(
                padding: const EdgeInsets.all(24),
                radius: AppMetrics.sheetRadius,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFFB43A).withValues(alpha: 0.14),
                      ),
                      child: const Icon(
                        CupertinoIcons.lock_shield_fill,
                        color: Color(0xFFFFB43A),
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Mode 18+ Terkunci',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Aktifkan Mode 18+ di Profil untuk mencari konten ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textMuted,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 22),
                    BubbleButton(
                      label: 'Tutup',
                      expanded: true,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
       // Modern Capsule Search Bar Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: IosCapsuleSearchBar(
                  controller: _searchController,
                  hintText: 'Cari video JAV, aktris, kode film...',
                  autoFocus:
                      widget.initialQuery == null ||
                      widget.initialQuery!.isEmpty,
                  onSubmitted: (q) => _performSearch(q, page: 1),
                  onChanged: (_) => setState(() {}),
                  onClear: () {
                    _searchController.clear();
                    setState(() {
                      _results.clear();
                      _hasSearched = false;
                    });
                  },
                ),
              ),
       // Filter sort chips
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: _sortOptions.entries.map((e) {
                    final isSelected = _selectedSort == e.key;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: BouncyTap(
                        scaleDown: 0.94,
                        onTap: () => _onSortChanged(e.key),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: AppMetrics.compactHeight,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFFFFB43A)
                                : (isDark ? const Color(0xFF1A1A22) : Colors.white),
                            borderRadius: BorderRadius.circular(
                              AppMetrics.pillRadius,
                            ),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFFFFB43A)
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.12)
                                      : Colors.black.withValues(alpha: 0.08)),
                              width: AppMetrics.borderWidth,
                            ),
                          ),
                          child: Text(
                            e.value,
                            style: TextStyle(
                              color: isSelected ? Colors.white : textMuted,
                              fontSize: AppMetrics.compactFontSize,
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

       // Main Search Content
              Expanded(
                child: _buildContent(isDark, cardBg, textPrimary, textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    bool isDark,
    Color cardBg,
    Color textPrimary,
    Color textMuted,
  ) {
    if (_isLoading) {
      return Center(
        child: CupertinoActivityIndicator(
          color: isDark ? Colors.white : Colors.black,
          radius: 14,
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                CupertinoIcons.exclamationmark_triangle_fill,
                color: Color(0xFFFF453A),
                size: 40,
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: textPrimary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              BubbleButton(
                label: 'Coba Lagi',
                icon: CupertinoIcons.refresh,
                height: 44,
                onPressed: () => _performSearch(_searchController.text, page: 1),
              ),
            ],
          ),
        ),
      );
    }

    if (!_hasSearched) {
      final suggestions = [
        {'title': 'Trending', 'icon': '', 'query': 'trending'},
        {'title': 'Uncensored', 'icon': '', 'query': 'uncensored'},
        {'title': 'Sub Indo', 'icon': '', 'query': 'sub indo'},
        {'title': 'Top Aktris', 'icon': '', 'query': 'actress'},
        {'title': 'HD 1080p', 'icon': '', 'query': '1080p'},
        {'title': 'Terbaru', 'icon': '', 'query': 'latest'},
      ];

      return ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                  CupertinoIcons.flame_fill,
                  size: 15,
                  color: Color(0xFFFFB43A),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Kategori Populer',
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
            children: suggestions.map((s) {
              return BouncyTap(
                scaleDown: 0.94,
                onTap: () {
                  HapticFeedback.selectionClick();
                  _searchController.text = s['query']!;
                  _performSearch(s['query']!, page: 1);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFB43A).withValues(alpha: isDark ? 0.14 : 0.09),
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    border: Border.all(
                      color: const Color(0xFFFFB43A).withValues(alpha: isDark ? 0.30 : 0.22),
                      width: AppMetrics.borderWidth,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(s['icon']!, style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 7),
                      Text(
                        s['title']!,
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
     // Discovery Card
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
                      colors: [Color(0xFFFFB43A), Color(0xFFE11D48)],
                    ),
                    borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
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
                        'Pencarian Video JAV',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ketik kode video, nama aktris, atau judul untuk mencari katalog lengkap.',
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

    if (_results.isEmpty) {
      return Center(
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
                  CupertinoIcons.film,
                  size: 28,
                  color: Color(0xFFFFB43A),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Tidak Ada Video Ditemukan',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Coba gunakan kata kunci kode film atau nama aktris lainnya.',
                textAlign: TextAlign.center,
                style: TextStyle(color: textMuted, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.74,
      ),
      itemCount: _results.length + (_isLoadingMore ? 1 : 0),
      itemBuilder: (ctx, i) {
        if (i == _results.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CupertinoActivityIndicator(),
            ),
          );
        }
        final item = _results[i];
        return _buildVideoCard(item, isDark, cardBg, textPrimary, textMuted);
      },
cacheExtent: 400,
);
  }

  Widget _buildVideoCard(
    JavVideoModel item,
    bool isDark,
    Color cardBg,
    Color textPrimary,
    Color textMuted,
  ) {
    return BouncyTap(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => JavPlayerScreen(video: item),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          border: Border.all(
            color: isDark
                ? AppColors.iosHairlineDark
                : AppColors.iosHairlineLight,
            width: AppMetrics.borderWidth,
          ),
          boxShadow: isDark ? null : AppMetrics.lightSoftShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: item.thumbnail,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      color: isDark
                          ? const Color(0xFF1E1E28)
                          : AppColors.lightSurfaceAlt,
                    ),
                    errorWidget: (_, __, ___) => const Center(
                      child: Icon(CupertinoIcons.film, color: Colors.white24),
                    ),
                  ),
                  if (item.quality.isNotEmpty)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFB43A),
                          borderRadius: BorderRadius.circular(
                            AppMetrics.pillRadius,
                          ),
                        ),
                        child: Text(
                          item.quality,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  if (item.duration.isNotEmpty)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(
                            AppMetrics.pillRadius,
                          ),
                        ),
                        child: Text(
                          item.duration,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      height: 1.28,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (item.views.isNotEmpty)
                        Text(
                          item.views,
                          style: TextStyle(color: textMuted, fontSize: 10.5),
                        ),
                      if (item.timeAgo.isNotEmpty)
                        Text(
                          item.timeAgo,
                          style: TextStyle(color: textMuted, fontSize: 10),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
