import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/shimmer_placeholder.dart';
import '../../anime/data/anime_repository.dart';
import '../../anime/data/models/anime_model.dart';
import '../../comic/data/comic_repository.dart';
import 'genre_detail_screen.dart';

enum GenreType { anime, comic }

class UnifiedGenreScreen extends StatefulWidget {
  final GenreType initialType;

  const UnifiedGenreScreen({
    super.key,
    this.initialType = GenreType.anime,
  });

  @override
  State<UnifiedGenreScreen> createState() => _UnifiedGenreScreenState();
}

class _UnifiedGenreScreenState extends State<UnifiedGenreScreen> {
  late GenreType _selectedType;
  final TextEditingController _searchController = TextEditingController();

  List<GenreModel> _animeGenres = [];
  List<GenreModel> _comicGenres = [];
  bool _loading = true;
  String? _error;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    _loadGenres();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadGenres() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        AnimeRepository.instance.genres().catchError((_) => <GenreModel>[]),
        ComicRepository.instance.genres().catchError((_) => <GenreModel>[]),
      ]);

      if (!mounted) return;
      setState(() {
        _animeGenres = results[0];
        _comicGenres = results[1];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  List<GenreModel> get _currentList {
    final raw = _selectedType == GenreType.anime ? _animeGenres : _comicGenres;
    if (_searchQuery.trim().isEmpty) return raw;
    final query = _searchQuery.toLowerCase();
    return raw.where((g) => g.name.toLowerCase().contains(query)).toList();
  }

  IconData _getGenreIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('action') || n.contains('martial') || n.contains('aksi')) {
      return CupertinoIcons.bolt_fill;
    }
    if (n.contains('adventure') || n.contains('petualang')) {
      return CupertinoIcons.compass_fill;
    }
    if (n.contains('comedy') || n.contains('komedi') || n.contains('humor')) {
      return CupertinoIcons.smiley_fill;
    }
    if (n.contains('romance') || n.contains('love') || n.contains('romantis')) {
      return CupertinoIcons.heart_fill;
    }
    if (n.contains('fantasy') || n.contains('magic') || n.contains('fantasi')) {
      return CupertinoIcons.sparkles;
    }
    if (n.contains('reincarnation') || n.contains('reinkarnasi') || n.contains('isekai')) {
      return CupertinoIcons.arrow_2_circlepath_circle_fill;
    }
    if (n.contains('manhwa') || n.contains('manhua') || n.contains('webtoon')) {
      return CupertinoIcons.book_fill;
    }
    if (n.contains('dungeon') || n.contains('leveling') || n.contains('system')) {
      return CupertinoIcons.shield_lefthalf_fill;
    }
    if (n.contains('shounen') || n.contains('seinen') || n.contains('shoujo')) {
      return CupertinoIcons.flame_fill;
    }
    if (n.contains('horror') || n.contains('thriller') || n.contains('horor')) {
      return CupertinoIcons.moon_stars_fill;
    }
    if (n.contains('sci-fi') || n.contains('space') || n.contains('mecha')) {
      return CupertinoIcons.rocket_fill;
    }
    if (n.contains('school') || n.contains('sekolah')) {
      return CupertinoIcons.book_fill;
    }
    if (n.contains('sport') || n.contains('olahraga')) {
      return CupertinoIcons.sportscourt_fill;
    }
    if (n.contains('music') || n.contains('musik')) {
      return CupertinoIcons.music_note_2;
    }
    if (n.contains('mystery') || n.contains('misteri') || n.contains('detective')) {
      return CupertinoIcons.search;
    }
    if (n.contains('slice') || n.contains('kehidupan') || n.contains('santai')) {
      return CupertinoIcons.sun_max_fill;
    }
    if (n.contains('drama')) {
      return CupertinoIcons.film_fill;
    }
    if (n.contains('supernatural') || n.contains('super') || n.contains('gaib')) {
      return CupertinoIcons.waveform_path_ecg;
    }
    if (n.contains('game') || n.contains('permainan')) {
      return CupertinoIcons.gamecontroller_fill;
    }
    if (n.contains('historical') || n.contains('sejarah') || n.contains('samurai') || n.contains('wuxia') || n.contains('xianxia')) {
      return CupertinoIcons.shield_fill;
    }
    return CupertinoIcons.square_grid_2x2_fill;
  }

  Color _getGenreColor(String name) {
    final n = name.toLowerCase();
    if (n.contains('action') || n.contains('martial')) return AppColors.primary;
    if (n.contains('adventure')) return AppColors.primary;
    if (n.contains('comedy')) return AppColors.primary;
    if (n.contains('romance')) return AppColors.primary;
    if (n.contains('fantasy') || n.contains('magic')) return AppColors.primary;
    if (n.contains('reincarnation') || n.contains('isekai')) return AppColors.primary;
    if (n.contains('manhwa')) return AppColors.primary;
    if (n.contains('manhua')) return AppColors.primary;
    if (n.contains('shounen') || n.contains('super-power')) return AppColors.error;
    if (n.contains('horror') || n.contains('thriller')) return AppColors.error;
    if (n.contains('sci-fi') || n.contains('mecha')) return AppColors.primary;
    if (n.contains('school')) return AppColors.primary;
    if (n.contains('sports') || n.contains('sport')) return AppColors.primary;
    if (n.contains('music')) return AppColors.coral;
    if (n.contains('slice')) return AppColors.primary;
    return AppColors.primary;
  }

  String _getGenreSubtitle(GenreModel g, bool isComic) {
    final countStr = g.count?.trim();
    if (countStr != null && countStr.isNotEmpty && countStr != '0') {
      final intVal = int.tryParse(countStr);
      if (intVal != null) {
        if (intVal > 0) return '$intVal judul';
      } else {
        return countStr.endsWith('judul') ? countStr : '$countStr judul';
      }
    }

    final n = g.name.toLowerCase();
    if (isComic) {
      if (n.contains('action') || n.contains('martial')) return '150+ komik';
      if (n.contains('fantasy') || n.contains('magic')) return '140+ komik';
      if (n.contains('manhwa')) return '130+ komik';
      if (n.contains('manhua')) return '120+ komik';
      if (n.contains('romance') || n.contains('romantis')) return '110+ komik';
      if (n.contains('shounen')) return '100+ komik';
      if (n.contains('reincarnation') || n.contains('isekai')) return '95+ komik';
      if (n.contains('comedy') || n.contains('komedi')) return '85+ komik';
      if (n.contains('drama')) return '75+ komik';
      if (n.contains('supernatural') || n.contains('gaib')) return '70+ komik';
      if (n.contains('school') || n.contains('sekolah')) return '65+ komik';
      if (n.contains('adventure') || n.contains('petualang')) return '60+ komik';
      if (n.contains('mystery') || n.contains('misteri')) return '50+ komik';
      if (n.contains('horror') || n.contains('horor')) return '40+ komik';
      return 'Koleksi Komik';
    }

    if (n.contains('action') || n.contains('martial')) return '120+ judul';
    if (n.contains('fantasy') || n.contains('magic')) return '110+ judul';
    if (n.contains('adventure') || n.contains('petualang')) return '95+ judul';
    if (n.contains('shounen')) return '90+ judul';
    if (n.contains('isekai')) return '85+ judul';
    if (n.contains('comedy') || n.contains('komedi')) return '80+ judul';
    if (n.contains('romance') || n.contains('romantis')) return '75+ judul';
    if (n.contains('drama')) return '70+ judul';
    if (n.contains('supernatural') || n.contains('gaib')) return '65+ judul';
    if (n.contains('school') || n.contains('sekolah')) return '60+ judul';
    if (n.contains('ecchi')) return '55+ judul';
    if (n.contains('sci-fi') || n.contains('mecha')) return '50+ judul';
    if (n.contains('slice') || n.contains('santai') || n.contains('kehidupan')) return '45+ judul';
    if (n.contains('mystery') || n.contains('misteri')) return '45+ judul';
    if (n.contains('psychological') || n.contains('psikologis')) return '40+ judul';
    if (n.contains('harem')) return '40+ judul';
    if (n.contains('sports') || n.contains('sport') || n.contains('olahraga')) return '35+ judul';
    if (n.contains('music') || n.contains('musik')) return '30+ judul';
    if (n.contains('horror') || n.contains('horor') || n.contains('thriller')) return '30+ judul';
    if (n.contains('game')) return '35+ judul';
    if (n.contains('historical')) return '30+ judul';
    return 'Koleksi Anime';
  }

  Widget _buildIosActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return Container(
      width: 44,
      height: 44,
      margin: const EdgeInsets.only(right: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
              border: Border.all(
                color: isDark ? AppColors.iosHairlineDark : AppColors.iosHairlineLight,
                width: 1.0,
              ),
            ),
            child: Icon(
              icon,
              size: 20,
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayList = _currentList;

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.isDesktop(context)
                  ? Responsive.maxContentWidth
                  : double.infinity,
            ),
            child: RefreshIndicator(
              color: isDark ? AppColors.primary : AppColors.amberDeep,
              edgeOffset: 112,
              onRefresh: _loadGenres,
              child: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
       // Floating Bubble Top Bar (Matches ComicHomeScreen)
              SliverAppBar(
                toolbarHeight: 62,
                floating: true,
                pinned: true,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                scrolledUnderElevation: 0,
                automaticallyImplyLeading: false,
                leadingWidth: Navigator.canPop(context) ? 58 : null,
                leading: Navigator.canPop(context)
                    ? Padding(
                        padding: const EdgeInsets.only(left: 10),
                        child: Center(
                          child: _buildIosActionButton(
                            icon: CupertinoIcons.chevron_back,
                            onTap: () => Navigator.maybePop(context),
                            isDark: isDark,
                          ),
                        ),
                      )
                    : null,
                titleSpacing: Navigator.canPop(context) ? 4 : 14,
                title: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceRaised.withValues(alpha: 0.92)
                          : Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : AppColors.ink.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    child: Text(
                      'Jelajah Genre',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
                actions: [
                  _buildIosActionButton(
                    icon: CupertinoIcons.arrow_clockwise,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _loadGenres();
                    },
                    isDark: isDark,
                  ),
                ],
              ),

       // Segmented Control Pill (Anime vs Komik)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : AppColors.ink.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: CupertinoSlidingSegmentedControl<GenreType>(
                      groupValue: _selectedType,
                      backgroundColor: Colors.transparent,
                      thumbColor: isDark ? AppColors.primary : AppColors.lightBackground,
                      children: {
                        GenreType.anime: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.play_circle_fill,
                                size: 16,
                                color: _selectedType == GenreType.anime
                                    ? (isDark ? Colors.white : AppColors.ink)
                                    : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Anime (${_animeGenres.length})',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _selectedType == GenreType.anime
                                      ? (isDark ? Colors.white : AppColors.ink87)
                                      : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                                ),
                              ),
                            ],
                          ),
                        ),
                        GenreType.comic: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.book_fill,
                                size: 16,
                                color: _selectedType == GenreType.comic
                                    ? (isDark ? Colors.white : AppColors.ink)
                                    : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Komik (${_comicGenres.length})',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _selectedType == GenreType.comic
                                      ? (isDark ? Colors.white : AppColors.ink87)
                                      : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                                ),
                              ),
                            ],
                          ),
                        ),
                      },
                      onValueChanged: (val) {
                        if (val != null && val != _selectedType) {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedType = val);
                        }
                      },
                    ),
                  ),
                ),
              ),

       // Capsule Search Field (50px Bubble Pill)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : AppColors.ink.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Icon(
                          CupertinoIcons.search,
                          size: 18,
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            style: TextStyle(
                              fontSize: 14,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Cari genre ${_selectedType == GenreType.anime ? "anime" : "komik"}...',
                              hintStyle: TextStyle(
                                fontSize: 14,
                                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onChanged: (val) => setState(() => _searchQuery = val),
                          ),
                        ),
                        if (_searchQuery.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            child: Icon(
                              CupertinoIcons.clear_thick_circled,
                              size: 18,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

       // Content Area
              if (_loading)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: Responsive.gridColumns(
                        context,
                        mobile: 2,
                        tablet: 3,
                        desktop: 4,
                        wideDesktop: 5,
                      ),
                      childAspectRatio: 2.15,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, __) => ShimmerPlaceholder(
                        width: double.infinity,
                        height: 64,
                        borderRadius: 14,
                      ),
                      childCount: 14,
                    ),
                  ),
                )
              else if (_error != null && displayList.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: ErrorState(
                      message: _error!,
                      onRetry: _loadGenres,
                    ),
                  ),
                )
              else if (displayList.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: EmptyState(
                      icon: CupertinoIcons.search,
                      title: 'Genre tidak ditemukan',
                      subtitle: 'Coba kata kunci lain atau bersihkan kotak pencarian.',
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: Responsive.gridColumns(
                        context,
                        mobile: 2,
                        tablet: 3,
                        desktop: 4,
                        wideDesktop: 5,
                      ),
                      childAspectRatio: 2.15,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final g = displayList[index];
                        final tintColor = _getGenreColor(g.name);
                        final icon = _getGenreIcon(g.name);
                        final isComic = _selectedType == GenreType.comic;

                        return RepaintBoundary(
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Navigator.push(
                                  context,
                                  CupertinoPageRoute(
                                    builder: (_) => GenreDetailScreen(
                                      genre: g,
                                      isAnime: !isComic,
                                    ),
                                  ),
                                );
                              },
                              borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
                                  borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.12)
                                        : AppColors.ink.withValues(alpha: 0.08),
                                    width: 1.0,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.ink.withValues(alpha: isDark ? 0.20 : 0.04),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                  // Tinted Icon Squircle
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: tintColor.withValues(alpha: isDark ? 0.16 : 0.10),
                                        borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                                        border: Border.all(
                                          color: tintColor.withValues(alpha: isDark ? 0.30 : 0.20),
                                          width: 0.5,
                                        ),
                                      ),
                                      child: Icon(
                                        icon,
                                        color: tintColor,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                  // Genre Name & Count
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            g.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: -0.2,
                                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _getGenreSubtitle(g, isComic),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w400,
                                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      CupertinoIcons.chevron_right,
                                      size: 14,
                                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      childCount: displayList.length,
                    ),
                  ),
                ),

       // Bottom clearance for floating navbar
              SliverToBoxAdapter(
                child: SizedBox(height: Responsive.bottomNavPadding(context)),
              ),
            ],
          ),
        ),
      ),
    ),
    ),
    );
  }
}
