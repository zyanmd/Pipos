import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/adult_content_service.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../data/models/yurinime_model.dart';
import '../data/yurinime_repository.dart';
import 'widgets/yurinime_card.dart';
import 'yurinime_detail_screen.dart';

/// Jelajah Yurinime (18+): Daftar dengan filter lengkap + arsip taksonomi.
/// - Daftar: filter genre/season/studio (multi), status, type, order,
///  huruf A-Z — memakai `/api/yurinime/filters` + `/api/yurinime/list`.
/// - Arsip: Genre / Season / Producer / Studio / Country.
class YurinimeBrowseScreen extends StatefulWidget {
  final String? initialGenreSlug;
  final String? initialGenreName;

  const YurinimeBrowseScreen({
    super.key,
    this.initialGenreSlug,
    this.initialGenreName,
  });

  @override
  State<YurinimeBrowseScreen> createState() => _YurinimeBrowseScreenState();
}

class _YurinimeBrowseScreenState extends State<YurinimeBrowseScreen> {
  final _repo = YurinimeRepository.instance;
  final ScrollController _scrollController = ScrollController();

  static const _modes = [
    ('list', 'Daftar'),
    ('genre', 'Genre'),
    ('season', 'Season'),
    ('producer', 'Producer'),
    ('studio', 'Studio'),
    ('country', 'Country'),
  ];

  String _mode = 'list';

 // ── Daftar / filter ──
  YurinimeFilters? _filters;
  final Set<String> _selGenres = {};
  final Set<String> _selSeasons = {};
  final Set<String> _selStudios = {};
  String _status = 'All';
  String _type = 'All';
  String _order = '';
  String _letter = 'Semua';
  bool _filtersLoading = true;

 // ── Hasil (daftar atau arsip) ──
  List<YurinimeCard> _items = [];
  List<YurinimeLetterGroup> _groups = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasSearched = false;
  int _currentPage = 1;
  bool _hasMore = false;
  String? _errorMessage;

 // ── Taksonomi ──
  List<YurinimeTaxonomyItem> _taxonomyItems = [];
  bool _taxonomyLoading = false;
  String? _archiveSlug;
  String _archiveName = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (widget.initialGenreSlug != null &&
        widget.initialGenreSlug!.isNotEmpty) {
      _mode = 'genre';
      _archiveSlug = widget.initialGenreSlug;
      _archiveName = widget.initialGenreName ?? widget.initialGenreSlug!;
      _loadArchive(page: 1);
    } else {
      _loadFilters();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 350 &&
        !_isLoadingMore &&
        _hasMore &&
        !_isLoading &&
        _hasSearched) {
      _loadMore();
    }
  }

  Future<void> _loadFilters() async {
    setState(() => _filtersLoading = true);
    final f = await _repo.getFilters();
    if (!mounted) return;
    setState(() {
      _filters = f;
      _filtersLoading = false;
      if (f != null && f.orders.isNotEmpty) _order = f.orders.first;
    });
  // Muat daftar awal (tanpa filter).
    _applyList(page: 1);
  }

  Future<void> _loadTaxonomy(String kind) async {
    setState(() {
      _taxonomyLoading = true;
      _archiveSlug = null;
      _archiveName = '';
      _items = [];
      _hasSearched = false;
    });
    List<YurinimeTaxonomyItem> items;
    switch (kind) {
      case 'genre':
        items = await _repo.getGenres();
      case 'season':
        items = await _repo.getSeasons();
      case 'producer':
        items = await _repo.getProducers();
      case 'studio':
        items = await _repo.getStudios();
      case 'country':
        items = await _repo.getCountries();
      default:
        items = [];
    }
    if (!mounted) return;
    setState(() {
      _taxonomyItems = items;
      _taxonomyLoading = false;
    });
  }

  Future<void> _loadArchive({required int page}) async {
    final slug = _archiveSlug;
    if (slug == null) return;
    if (page == 1) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _hasSearched = true;
        _currentPage = 1;
        _items = [];
      });
    }
    final res = await _repo.getArchive(_mode, slug, page: page);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (page == 1) {
        _items = res.items;
      } else {
        _items.addAll(res.items);
      }
      _hasMore = res.hasNext;
      if (page > 1) _currentPage = page;
    });
  }

  Future<void> _applyList({required int page}) async {
    if (!AdultContentService.instance.is18Unlocked) return;
    if (page == 1) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _hasSearched = true;
        _currentPage = 1;
        _items = [];
        _groups = [];
      });
    }
    try {
      final res = await _repo.getList(
        genres: _selGenres.toList(),
        seasons: _selSeasons.toList(),
        studios: _selStudios.toList(),
        status: _status == 'All' ? null : _status,
        type: _type == 'All' ? null : _type,
        order: _order.isEmpty ? null : _order,
        letter: _letter == 'Semua' ? null : _letter,
        page: page,
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (page == 1) {
          _items = res.items;
          _groups = res.groups;
        } else {
          _items.addAll(res.items);
        }
        _hasMore = res.hasNext;
        if (page > 1) _currentPage = page;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat daftar.';
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    final next = _currentPage + 1;
    try {
      if (_archiveSlug != null) {
        await _loadArchive(page: next);
      } else {
        await _applyList(page: next);
      }
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  void _switchMode(String mode) {
    if (mode == _mode) return;
    HapticFeedback.selectionClick();
    setState(() {
      _mode = mode;
      _items = [];
      _groups = [];
      _hasSearched = false;
      _hasMore = false;
      _errorMessage = null;
      _archiveSlug = null;
    });
    if (mode == 'list') {
      if (_filters == null) {
        _loadFilters();
      } else if (!_hasSearched) {
        _applyList(page: 1);
      }
    } else {
      _loadTaxonomy(mode);
    }
  }

  void _openDetail(YurinimeCard card) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => YurinimeDetailScreen(seriesSlug: card.seriesSlug),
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
        title: Text(
          _archiveSlug != null ? _archiveName : 'Jelajah Hentai',
          style: TextStyle(fontWeight: FontWeight.w800, color: textPrimary),
        ),
      ),
      body: !AdultContentService.instance.is18Unlocked
          ? const YurinimeLockedView()
          : Column(
              children: [
        // ── Pemilih mode ──
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: _modes.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final m = _modes[i];
                      final selected = _mode == m.$1;
                      return ChoiceChip(
                        label: Text(m.$2),
                        selected: selected,
                        selectedColor: AppColors.primary,
                        backgroundColor: cardBg,
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : textPrimary,
                        ),
                        onSelected: (_) => _switchMode(m.$1),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: _mode == 'list'
                      ? _buildListMode(textPrimary, textMuted, cardBg, isDark)
                      : _archiveSlug != null
                      ? _buildResults(textPrimary, textMuted)
                      : _buildTaxonomyList(textPrimary, textMuted, cardBg),
                ),
              ],
            ),
    );
  }

  Widget _buildListMode(
    Color textPrimary,
    Color textMuted,
    Color cardBg,
    bool isDark,
  ) {
    if (_filtersLoading) {
      return const Center(child: CupertinoActivityIndicator(radius: 16));
    }
    final f = _filters;
    return CustomScrollView(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (f != null) ...[
                  _filterLabel('Genre (boleh pilih banyak)', textMuted),
                  _chipWrap(
                    f.genres.map((o) => o.label).toList(),
                    f.genres.map((o) => o.value).toList(),
                    _selGenres,
                    textPrimary,
                    cardBg,
                    () => setState(() {}),
                  ),
                  _filterLabel('Season (boleh pilih banyak)', textMuted),
                  _chipWrap(
                    f.seasons.map((o) => o.label).toList(),
                    f.seasons.map((o) => o.value).toList(),
                    _selSeasons,
                    textPrimary,
                    cardBg,
                    () => setState(() {}),
                  ),
                  _filterLabel('Studio (boleh pilih banyak)', textMuted),
                  _chipWrap(
                    f.studios.map((o) => o.label).toList(),
                    f.studios.map((o) => o.value).toList(),
                    _selStudios,
                    textPrimary,
                    cardBg,
                    () => setState(() {}),
                  ),
                  _filterLabel('Status', textMuted),
                  _singleChipWrap(
                    ['All', ...f.statuses],
                    _status,
                    textPrimary,
                    cardBg,
                    (v) => setState(() => _status = v),
                  ),
                  _filterLabel('Tipe', textMuted),
                  _singleChipWrap(
                    ['All', ...f.types],
                    _type,
                    textPrimary,
                    cardBg,
                    (v) => setState(() => _type = v),
                  ),
                  _filterLabel('Urutkan', textMuted),
                  _singleChipWrap(
                    f.orders,
                    _order,
                    textPrimary,
                    cardBg,
                    (v) => setState(() => _order = v),
                  ),
                ],
                _filterLabel('Huruf A-Z', textMuted),
                _singleChipWrap(
                  ['Semua', ...'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('')],
                  _letter,
                  textPrimary,
                  cardBg,
                  (v) => setState(() => _letter = v),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton.filled(
                    onPressed: () => _applyList(page: 1),
                    child: const Text('Terapkan Filter'),
                  ),
                ),
                if (_selGenres.isNotEmpty ||
                    _selSeasons.isNotEmpty ||
                    _selStudios.isNotEmpty ||
                    _status != 'All' ||
                    _type != 'All' ||
                    _letter != 'Semua')
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        setState(() {
                          _selGenres.clear();
                          _selSeasons.clear();
                          _selStudios.clear();
                          _status = 'All';
                          _type = 'All';
                          _letter = 'Semua';
                          if (_filters != null && _filters!.orders.isNotEmpty) {
                            _order = _filters!.orders.first;
                          }
                        });
                        _applyList(page: 1);
                      },
                      child: const Text(
                        'Reset filter',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        if (_isLoading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(child: CupertinoActivityIndicator(radius: 16)),
            ),
          )
        else if (_errorMessage != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: textMuted),
              ),
            ),
          )
        else if (_hasSearched && _items.isEmpty && _groups.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: Text(
                'Tidak ada hasil untuk filter ini.',
                textAlign: TextAlign.center,
                style: TextStyle(color: textMuted),
              ),
            ),
          )
        else ...[
          if (_groups.isNotEmpty)
            for (final g in _groups)
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      child: Text(
                        'Huruf ${g.letter} (${g.items.length})',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    YurinimeCardGrid(cards: g.items, onTap: _openDetail),
                  ],
                ),
              )
          else
            SliverToBoxAdapter(
              child: YurinimeCardGrid(
                cards: _items,
                onTap: _openDetail,
                heroSection: 'browse',
              ),
            ),
          if (_isLoadingMore)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CupertinoActivityIndicator(radius: 12)),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ],
    );
  }

  Widget _buildTaxonomyList(
    Color textPrimary,
    Color textMuted,
    Color cardBg,
  ) {
    if (_taxonomyLoading) {
      return const Center(child: CupertinoActivityIndicator(radius: 16));
    }
    if (_taxonomyItems.isEmpty) {
      return Center(
        child: Text('Tidak ada data.', style: TextStyle(color: textMuted)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _taxonomyItems.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final item = _taxonomyItems[i];
        return BouncyTap(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() {
              _archiveSlug = item.slug;
              _archiveName = item.name;
            });
            _loadArchive(page: 1);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                  ),
                  child: Text(
                    '${item.count}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  CupertinoIcons.chevron_right,
                  size: 16,
                  color: textMuted,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildResults(Color textPrimary, Color textMuted) {
    return CustomScrollView(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    setState(() {
                      _archiveSlug = null;
                      _items = [];
                      _hasSearched = false;
                    });
                    _loadTaxonomy(_mode);
                  },
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.back, size: 16),
                      Text('Semua', style: TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  '${_items.length} judul',
                  style: TextStyle(fontSize: 13, color: textMuted),
                ),
              ],
            ),
          ),
        ),
        if (_isLoading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(child: CupertinoActivityIndicator(radius: 16)),
            ),
          )
        else if (_items.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: Text(
                'Tidak ada judul di arsip ini.',
                textAlign: TextAlign.center,
                style: TextStyle(color: textMuted),
              ),
            ),
          )
        else
          SliverToBoxAdapter(
            child: YurinimeCardGrid(
              cards: _items,
              onTap: _openDetail,
              heroSection: 'browse',
            ),
          ),
        if (_isLoadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CupertinoActivityIndicator(radius: 12)),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _filterLabel(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _chipWrap(
    List<String> labels,
    List<String> values,
    Set<String> selected,
    Color textPrimary,
    Color cardBg,
    VoidCallback onChanged,
  ) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: List.generate(labels.length, (i) {
        final value = values[i];
        final isSel = selected.contains(value);
        return FilterChip(
          label: Text(labels[i]),
          selected: isSel,
          selectedColor: AppColors.primary,
          backgroundColor: cardBg,
          labelStyle: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isSel ? AppColors.onPrimary : textPrimary,
          ),
          onSelected: (v) {
            if (v) {
              selected.add(value);
            } else {
              selected.remove(value);
            }
            onChanged();
          },
        );
      }),
    );
  }

  Widget _singleChipWrap(
    List<String> options,
    String current,
    Color textPrimary,
    Color cardBg,
    ValueChanged<String> onSelected,
  ) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: options.map((o) {
        final isSel = o == current;
        return ChoiceChip(
          label: Text(o),
          selected: isSel,
          selectedColor: AppColors.primary,
          backgroundColor: cardBg,
          labelStyle: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isSel ? AppColors.onPrimary : textPrimary,
          ),
          onSelected: (_) => onSelected(o),
        );
      }).toList(),
    );
  }
}
