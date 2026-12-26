import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/ios_capsule_search_bar.dart';
import '../data/models/pojokmanga_model.dart';
import '../data/pojokmanga_repository.dart';
import 'pojokmanga_detail_screen.dart';
import 'widgets/pojokmanga_card.dart';

/// Jelajah Komik — selaras dengan Daftar Komik biasa: top bar pil +
/// tombol grid/list, tab tipe, chip filter kaca, capsule search,
/// tampilan grid & list, paginasi infinite-scroll. Filter mengikuti
/// nilai valid backend.
class PojokmangaBrowseScreen extends StatefulWidget {
  const PojokmangaBrowseScreen({
    super.key,
    this.initialType,
    this.initialGenre,
    this.initialOrder,
  });

  final String? initialType;
  final String? initialGenre;
  final String? initialOrder;

  @override
  State<PojokmangaBrowseScreen> createState() => _PojokmangaBrowseScreenState();
}

class _PojokmangaBrowseScreenState extends State<PojokmangaBrowseScreen> {
  final _repo = PojokmangaRepository.instance;
  final _scrollController = ScrollController();
  final _searchCtrl = TextEditingController();

  List<PojokmangaCard> _items = [];
  List<PojokmangaGenre> _genres = [];

  String? _type;
  String? _status;
  String _order = 'latest';
  String? _genre;

  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 1;
  int _total = 0;
  String? _error;
  String _searchQuery = '';
  bool _isGridView = true;

  static const List<Map<String, String?>> _typeOptions = [
    {'label': 'Semua', 'val': null},
    {'label': 'Manga', 'val': 'manga'},
    {'label': 'Manhwa', 'val': 'manhwa'},
    {'label': 'Doujinshi', 'val': 'doujinshi'},
  ];

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _genre = widget.initialGenre;
    if (widget.initialOrder != null && widget.initialOrder!.isNotEmpty) {
      _order = widget.initialOrder!;
    }
    _scrollController.addListener(_onScroll);
    _searchCtrl.addListener(() {
      setState(() {
        _searchQuery = _searchCtrl.text.trim().toLowerCase();
      });
    });
    _loadFilters();
    _load(reset: true);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadFilters() async {
    final g = await _repo.getGenres();
    if (!mounted) return;
    g.sort((a, b) => b.count.compareTo(a.count));
    setState(() {
      _genres = g;
    });
  }

  Future<void> _load({bool reset = false, bool more = false}) async {
    if (more && (_loadingMore || !_hasMore)) return;
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
      });
    } else if (more) {
      setState(() => _loadingMore = true);
    }
    final page = reset ? 1 : _page + 1;
    final res = await _repo.getList(
      type: _type,
      status: _status,
      order: _order,
      genre: _genre,
      page: page,
    );
    if (!mounted) return;
    final seen = <String>{};
    final merged = reset ? <PojokmangaCard>[] : List<PojokmangaCard>.from(_items);
    for (final c in res.items) {
      if (seen.add(c.slug)) merged.add(c);
    }
    setState(() {
      _items = merged;
      _total = res.total;
      _hasMore = res.hasNext;
      _page = page;
      _loading = false;
      _loadingMore = false;
      _error = reset && merged.isEmpty && res.total == 0
          ? 'Tidak ada komik untuk filter ini.'
          : null;
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _loading || _loadingMore || !_hasMore) {
      return;
    }
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 400) {
      _load(more: true);
    }
  }

  void _applyFilter() {
    HapticFeedback.selectionClick();
    _load(reset: true);
  }

  String get _title {
    if (_genre != null && _genre!.isNotEmpty) {
      final g = _genres.where((e) => e.slug == _genre).toList();
      if (g.isNotEmpty) return 'Genre: ${g.first.name}';
      return 'Genre: $_genre';
    }
    if (_type == 'manhwa') return 'Manhwa';
    if (_type == 'doujinshi') return 'Doujinshi';
    if (_type == 'manga') return 'Manga';
    return 'Jelajah Komik';
  }

  List<PojokmangaCard> get _filteredItems {
    if (_searchQuery.isEmpty) return _items;
    return _items.where((c) {
      final titleMatch = c.title.toLowerCase().contains(_searchQuery);
      final typeMatch = c.typeLabel.toLowerCase().contains(_searchQuery);
      final statusMatch = c.status.toLowerCase().contains(_searchQuery);
      return titleMatch || typeMatch || statusMatch;
    }).toList();
  }

  String _formatTotalCount(int count) {
    if (count <= 0) return '';
    final str = count.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  void _onTipeSelected(String? tipe) {
    if (_type == tipe) return;
    HapticFeedback.selectionClick();
    setState(() {
      _type = tipe;
      _page = 1;
    });
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayItems = _filteredItems;

    return Scaffold(
      backgroundColor: isDark ? AppColors.iosBackgroundDark : AppColors.iosBackgroundLight,
      body: AmbientBackground(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.isDesktop(context)
                    ? Responsive.maxContentWidth
                    : double.infinity,
              ),
              child: Column(
                children: [
         // Top Bar (seperti Daftar Komik)
                  _buildTopBar(isDark),

         // Type Tabs (Semua, Manga, Manhwa, Doujinshi)
                  _buildTypeTabs(isDark),

         // Filter Chips (Urut, Status, Genre)
                  _buildFilterChipsRow(isDark),

         // Search & Count
                  _buildSearchBar(isDark, displayItems.length),

         // Content Body
                  Expanded(
                    child: RefreshIndicator(
                      color: isDark ? AppColors.primary : AppColors.amberDeep,
                      onRefresh: () => _load(reset: true),
                      child: _buildContent(isDark, displayItems),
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

  Widget _buildTopBar(bool isDark) {
    final countStr = _formatTotalCount(_total);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.pop(context);
            },
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : AppColors.ink.withValues(alpha: 0.08),
                  width: 1.0,
                ),
              ),
              child: Icon(
                CupertinoIcons.chevron_left,
                size: 20,
                color: isDark ? AppColors.iosTextPrimaryDark : AppColors.iosTextPrimaryLight,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 16),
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
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: isDark ? AppColors.iosTextPrimaryDark : AppColors.iosTextPrimaryLight,
                      ),
                    ),
                  ),
                  if (countStr.isNotEmpty)
                    Text(
                      countStr,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.iosTextSecondaryDark : AppColors.iosTextSecondaryLight,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
     // View Mode Toggle (Grid vs List)
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _isGridView = !_isGridView);
            },
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : AppColors.ink.withValues(alpha: 0.08),
                  width: 1.0,
                ),
              ),
              child: Icon(
                _isGridView ? CupertinoIcons.list_bullet : CupertinoIcons.square_grid_2x2,
                size: 20,
                color: isDark ? Colors.white : AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeTabs(bool isDark) {
    return Container(
      height: 44,
      margin: const EdgeInsets.only(top: 4, bottom: 8),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _typeOptions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final opt = _typeOptions[i];
          final val = opt['val'];
          final isSelected = _type == val;

          return GestureDetector(
            onTap: () => _onTipeSelected(val),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary
                    : (isDark ? AppColors.darkSurfaceRaised : Colors.white),
                borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                border: Border.all(
                  color: isSelected
                      ? (isDark ? Colors.white : AppColors.ink)
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : AppColors.ink.withValues(alpha: 0.08)),
                  width: 1.0,
                ),
              ),
              child: Text(
                opt['label']!,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected
                      ? AppColors.onPrimary
                      : (isDark ? AppColors.iosTextPrimaryDark : AppColors.iosTextPrimaryLight),
                  letterSpacing: -0.2,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterChipsRow(bool isDark) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildFilterChip(
            label: 'Urut: $_orderLabel',
            icon: CupertinoIcons.arrow_up_arrow_down,
            isActive: _order != 'latest',
            isDark: isDark,
            onTap: () => _showOptionSheet(
              title: 'Urutan',
              options: const [
                ('latest', 'Update'),
                ('popular', 'Populer'),
                ('az', 'A-Z'),
                ('za', 'Z-A'),
              ],
              current: _order,
              onPick: (v) => setState(() => _order = v),
            ),
            onClear: _order != 'latest'
                ? () {
                    setState(() => _order = 'latest');
                    _applyFilter();
                  }
                : null,
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Status: $_statusLabel',
            icon: CupertinoIcons.check_mark_circled,
            isActive: _status != null,
            isDark: isDark,
            onTap: () => _showOptionSheet(
              title: 'Status',
              options: const [
                ('', 'Semua'),
                ('publishing', 'Ongoing'),
                ('finished', 'Completed'),
              ],
              current: _status ?? '',
              onPick: (v) => setState(() => _status = v.isEmpty ? null : v),
            ),
            onClear: _status != null
                ? () {
                    setState(() => _status = null);
                    _applyFilter();
                  }
                : null,
          ),
          const SizedBox(width: 8),
          _buildFilterChip(
            label: 'Genre: $_genreLabel',
            icon: CupertinoIcons.slider_horizontal_3,
            isActive: _genre != null,
            isDark: isDark,
            onTap: () => _showGenreSheet(isDark),
            onClear: _genre != null
                ? () {
                    setState(() => _genre = null);
                    _applyFilter();
                  }
                : null,
          ),
        ],
      ),
    );
  }

 // Filter Pill Chip (seperti beranda komik biasa)
  Widget _buildFilterChip({
    required String label,
    required IconData icon,
    required bool isActive,
    required bool isDark,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return BouncyTap(
      scaleDown: 0.94,
      onTap: onTap,
      child: GlassContainer(
        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        color: isActive
            ? (isDark ? Colors.white : AppColors.ink)
            : (isDark ? AppColors.glassShadow : const Color(0xB8FFFFFF)),
        border: Border.all(
          color: isActive
              ? (isDark ? Colors.white : AppColors.ink)
              : (isDark ? const Color(0x33FFFFFF) : const Color(0x66FFFFFF)),
          width: 0.8,
        ),
        blur: 10,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isActive
                  ? (isDark ? AppColors.ink : Colors.white)
                  : (isDark ? AppColors.iosTextSecondaryDark : AppColors.iosTextSecondaryLight),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: isActive
                    ? (isDark ? AppColors.ink : Colors.white)
                    : (isDark ? AppColors.iosTextPrimaryDark : AppColors.iosTextPrimaryLight),
                letterSpacing: -0.2,
              ),
            ),
            if (onClear != null) ...[
              const SizedBox(width: 5),
              GestureDetector(
                onTap: onClear,
                child: Icon(
                  CupertinoIcons.clear_circled_solid,
                  size: 14,
                  color: isActive ? (isDark ? AppColors.ink54 : Colors.white70) : (isDark ? Colors.white54 : AppColors.ink54),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar(bool isDark, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: IosCapsuleSearchBar(
        controller: _searchCtrl,
        showCancelButton: false,
        height: 50,
        hintText: 'Filter komik di halaman ini...',
        trailing: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : AppColors.ink.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
          ),
          child: Text(
            '$count komik',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.iosTextSecondaryDark : AppColors.iosTextSecondaryLight,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(bool isDark, List<PojokmangaCard> items) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CupertinoActivityIndicator(radius: 14),
            const SizedBox(height: 12),
            Text(
              'Memuat katalog komik...',
              style: TextStyle(
                fontSize: 13,
                color: isDark ? AppColors.iosTextSecondaryDark : AppColors.iosTextSecondaryLight,
              ),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(CupertinoIcons.exclamationmark_triangle_fill, size: 48, color: AppColors.primary),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark ? AppColors.iosTextPrimaryDark : AppColors.iosTextPrimaryLight,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _load(reset: true),
                icon: Icon(CupertinoIcons.refresh, size: 16, color: isDark ? AppColors.ink : Colors.white),
                label: Text('Coba Lagi', style: TextStyle(color: isDark ? AppColors.ink : Colors.white, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  elevation: 4,
                  shadowColor: isDark ? Colors.white.withValues(alpha: 0.35) : AppColors.ink.withValues(alpha: 0.25),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppMetrics.sheetRadius)),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.book,
              size: 54,
              color: isDark ? Colors.white24 : AppColors.ink26,
            ),
            const SizedBox(height: 12),
            Text(
              _searchQuery.isNotEmpty
                  ? 'Tidak ada komik yang cocok dengan "$_searchQuery"'
                  : 'Tidak ada komik untuk filter ini',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: isDark ? AppColors.iosTextSecondaryDark : AppColors.iosTextSecondaryLight,
              ),
            ),
            if (_searchQuery.isNotEmpty)
              TextButton(
                onPressed: () => _searchCtrl.clear(),
                child: const Text('Reset Pencarian'),
              ),
          ],
        ),
      );
    }

    return CustomScrollView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        if (_isGridView)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: Responsive.gridColumns(context),
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 0.65,
              ),
              delegate: SliverChildBuilderDelegate(
                (ctx, i) {
                  return PojokmangaCardWidget(
                    card: items[i],
                    width: double.infinity,
                  );
                },
                childCount: items.length,
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildListRow(isDark, items[i]),
                  );
                },
                childCount: items.length,
              ),
            ),
          ),
        if (_loadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: CupertinoActivityIndicator(radius: 12),
              ),
            ),
          )
        else if (!_hasMore && items.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Semua komik telah ditampilkan',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? AppColors.iosTextTertiaryDark : AppColors.iosTextTertiaryLight,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildListRow(bool isDark, PojokmangaCard item) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => PojokmangaDetailScreen(
              slug: item.slug,
              card: item,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? AppColors.iosCardDark : AppColors.iosCardLight,
          borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
          border: Border.all(
            color: isDark ? AppColors.iosHairlineDark : AppColors.iosHairlineLight,
            width: 0.5,
          ),
        ),
        child: Row(
          children: [
      // Cover thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
              child: SizedBox(
                width: 54,
                height: 76,
                child: AppNetworkImage(
                  url: item.poster.isNotEmpty ? item.poster : null,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 12),
      // Title and details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: isDark ? AppColors.iosTextPrimaryDark : AppColors.iosTextPrimaryLight,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (item.type.isNotEmpty)
                        _buildMiniBadge(
                          item.typeLabel,
                          isDark,
                          color: _getTypeColor(item.type, isDark),
                        ),
                      if (item.chapterLabel.isNotEmpty)
                        _buildMiniBadge(
                          item.chapterLabel,
                          isDark,
                          color: isDark ? Colors.white70 : AppColors.ink87,
                        ),
                      if (item.status.isNotEmpty)
                        _buildMiniBadge(
                          item.status,
                          isDark,
                          color: item.status.toLowerCase().contains('end') ||
                                  item.status.toLowerCase().contains('tamat') ||
                                  item.status.toLowerCase().contains('completed') ||
                                  item.status.toLowerCase().contains('finished')
                              ? AppColors.primary
                              : AppColors.primary,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              CupertinoIcons.chevron_right,
              size: 14,
              color: isDark ? AppColors.iosTextSecondaryDark : AppColors.iosTextSecondaryLight,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniBadge(String text, bool isDark, {required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.1),
        borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
          width: 0.5,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Color _getTypeColor(String type, bool isDark) {
    switch (type.toLowerCase()) {
      case 'manga':
        return AppColors.coral;
      case 'manhwa':
        return AppColors.violet;
      case 'doujinshi':
        return AppColors.coral;
      default:
        return isDark ? Colors.white70 : AppColors.ink87;
    }
  }

  String get _orderLabel {
    switch (_order) {
      case 'popular':
        return 'Populer';
      case 'az':
        return 'A-Z';
      case 'za':
        return 'Z-A';
      default:
        return 'Update';
    }
  }

  String get _statusLabel {
    switch (_status) {
      case 'publishing':
        return 'Ongoing';
      case 'finished':
        return 'Completed';
      default:
        return 'Semua';
    }
  }

  String get _genreLabel {
    if (_genre == null || _genre!.isEmpty) return 'Semua';
    final g = _genres.where((e) => e.slug == _genre).toList();
    return g.isNotEmpty ? g.first.name : _genre!;
  }

  void _showOptionSheet({
    required String title,
    required List<(String, String)> options,
    required String current,
    required ValueChanged<String> onPick,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppMetrics.cardRadius)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  width: 40,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: AppColors.lightTextMuted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  ),
                ),
              ),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : AppColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              for (final opt in options)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(opt.$2),
                  trailing: opt.$1 == current
                      ? Icon(
                          CupertinoIcons.checkmark_alt,
                          color: isDark ? Colors.white : AppColors.ink,
                        )
                      : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    onPick(opt.$1);
                    _applyFilter();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  void _showGenreSheet(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.35,
          maxChildSize: 0.90,
          builder: (sheetCtx, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppMetrics.cardRadius),
                ),
              ),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 8),
                      width: 40,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: AppColors.lightTextMuted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Pilih Genre',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(CupertinoIcons.xmark),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: _genres.length + 1,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (itemCtx, index) {
                        if (index == 0) {
                          final isCurrent =
                              _genre == null || _genre!.isEmpty;
                          return ListTile(
                            dense: true,
                            title: const Text('Semua Genre'),
                            trailing: isCurrent
                                ? const Icon(CupertinoIcons.checkmark_alt)
                                : null,
                            onTap: () {
                              Navigator.pop(ctx);
                              setState(() => _genre = null);
                              _applyFilter();
                            },
                          );
                        }
                        final g = _genres[index - 1];
                        final isCurrent = _genre == g.slug;
                        return ListTile(
                          dense: true,
                          title: Text(g.name),
                          subtitle: g.count > 0
                              ? Text('${g.count} judul')
                              : null,
                          trailing: isCurrent
                              ? const Icon(CupertinoIcons.checkmark_alt)
                              : null,
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() => _genre = g.slug);
                            _applyFilter();
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
