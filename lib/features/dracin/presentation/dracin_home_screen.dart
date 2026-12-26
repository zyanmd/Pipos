import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/featured_content_slider.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/poster_card.dart';
import '../../../shared/widgets/shimmer_placeholder.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../data/dracin_history_service.dart';
import '../data/dracin_repository.dart';
import '../data/models/dracin_model.dart';
import 'dracin_browse_screen.dart';
import 'dracin_detail_screen.dart';
import 'dracin_search_screen.dart';

class DracinHomeScreen extends StatefulWidget {
  const DracinHomeScreen({super.key});

  @override
  State<DracinHomeScreen> createState() => _DracinHomeScreenState();
}

class _DracinHomeScreenState extends State<DracinHomeScreen> {
  final _repo = DracinRepository.instance;
  final ScrollController _scrollController = ScrollController();

  DracinHomeModel? _home;
  List<DracinHistoryModel> _history = const [];
  List<DracinProviderModel> _providers = const [];
  String? _selectedProvider;
  bool _loading = true;
  bool _providerLoading = false;
  String? _providerError;
  int _providerRequestToken = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData({bool forceRefresh = false}) async {
  // Muat ulang penuh membatalkan fetch ganti-provider yang masih jalan
  // supaya hasilnya tidak menimpa data refresh ini.
    final token = ++_providerRequestToken;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
   // Paralel, bukan berurutan: provider, riwayat, dan home tidak
   // saling bergantung.
      final results = await Future.wait<dynamic>([
        _repo.getProviders(),
        DracinHistoryService.instance.getAll(),
        _repo.getHome(
          provider: _selectedProvider,
          forceRefresh: forceRefresh,
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _providers = results[0] as List<DracinProviderModel>;
        _history = results[1] as List<DracinHistoryModel>;
        _home = results[2] as DracinHomeModel;
        _loading = false;
        if (token == _providerRequestToken) {
          _providerLoading = false;
          _providerError = null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat drama: $e';
        _loading = false;
        if (token == _providerRequestToken) {
          _providerLoading = false;
        }
      });
    }
  }

  Future<void> _selectProvider(String key, {bool force = false}) async {
  // Ketuk ulang chip yang sama tidak perlu memuat lagi, kecuali
  // percobaan sebelumnya gagal (force dari tombol Coba Lagi).
    if (_selectedProvider == key && !force && _providerError == null) {
      return;
    }
    HapticFeedback.selectionClick();
    final token = ++_providerRequestToken;
  // Satu ketukan langsung pindah: chip aktif berubah dan konten
  // provider lama diganti shimmer saat itu juga, lalu fetch berjalan.
    setState(() {
      _selectedProvider = key;
      _providerLoading = true;
      _providerError = null;
    });
    try {
      final home = await _repo.getHome(provider: key, forceRefresh: force);
      if (!mounted || token != _providerRequestToken) return;
      setState(() {
        _home = home;
        _providerLoading = false;
      });
    } catch (e) {
      if (!mounted || token != _providerRequestToken) return;
      setState(() {
        _providerLoading = false;
        _providerError = 'Gagal memuat provider ini: $e';
      });
    }
  }

  Future<void> _openDetail(
    String slug, {
    String? title,
    String? poster,
    String? provider,
    String? bookId,
  }) async {
    if (slug.isEmpty) return;
    await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => DracinDetailScreen(
          slug: slug,
          provider: provider,
          bookId: bookId,
          initialTitle: title,
          initialPoster: poster,
        ),
      ),
    );
    final history = await DracinHistoryService.instance.getAll();
    if (mounted) setState(() => _history = history);
  }

  void _openBrowse(
      String title, Future<DracinPagedModel> Function(int) loader,) {
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => DracinBrowseScreen(title: title, loader: loader),
      ),
    );
  }

  Widget _buildIosActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
              border: Border.all(
                color: isDark
                    ? AppColors.iosHairlineDark
                    : AppColors.iosHairlineLight,
                width: 1.0,
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: isDark
                  ? AppColors.iosTextPrimaryDark
                  : AppColors.iosTextPrimaryLight,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final heroItems = (_home?.hero ?? const <DracinHeroModel>[])
        .where((h) => !h.description.startsWith('http'))
        .map((h) {
      return FeaturedContentItem(
        title: h.displayTitle,
        imageUrl: h.poster,
        eyebrowTag: 'DRAMA',
        subtitle: h.description.isNotEmpty
            ? h.description
            : (h.facts.isNotEmpty
                ? h.facts.join(' â€¢ ')
                : 'Drama pendek terbaru'),
        badge: h.facts.isNotEmpty ? h.facts.first : null,
        actionIcon: CupertinoIcons.play_fill,
        actionLabel: 'Tonton',
        secondaryActionLabel: 'Detail',
        onSecondaryTap: () => _openDetail(h.slug,
            title: h.displayTitle,
            poster: h.poster,
            provider: h.provider,
            bookId: h.bookId,),
        accentColor: AppColors.primary,
        onTap: () => _openDetail(h.slug,
            title: h.displayTitle,
            poster: h.poster,
            provider: h.provider,
            bookId: h.bookId,),
      );
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AmbientBackground(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.isDesktop(context)
                  ? Responsive.maxContentWidth
                  : double.infinity,
            ),
            child: RefreshIndicator(
              color: isDark ? Colors.white : Colors.black,
              onRefresh: () => _loadInitialData(forceRefresh: true),
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),),
                slivers: [
                  SliverAppBar(
                    toolbarHeight: 62,
                    floating: true,
                    pinned: true,
                    backgroundColor: Colors.transparent,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    automaticallyImplyLeading: false,
                    titleSpacing: 14,
                    title: Align(
                      alignment: Alignment.centerLeft,
                      child: GlassContainer(
                        height: 44,
                        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                        blur: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        color: isDark
                            ? AppColors.darkSurfaceRaised.withValues(alpha: 0.90)
                            : Colors.white.withValues(alpha: 0.92),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.14)
                              : Colors.black.withValues(alpha: 0.08),
                          width: 1.0,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Drama',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? AppColors.iosTextPrimaryDark
                                    : AppColors.iosTextPrimaryLight,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    actions: [
                      _buildIosActionButton(
                        icon: CupertinoIcons.search,
                        tooltip: 'Cari Drama',
                        onTap: () => Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) =>
                                DracinSearchScreen(provider: _selectedProvider),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),
                  if (_loading && _home == null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12,),
                        child: Column(
                          children: const [
                            ShimmerPlaceholder(height: 220, borderRadius: 20),
                            SizedBox(height: 16),
                            ShimmerPlaceholder(height: 180, borderRadius: 14),
                          ],
                        ),
                      ),
                    )
                  else if (_error != null && _home == null)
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
                                  color: isDark ? Colors.white : Colors.black,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 18),
                              CupertinoButton(
                                color: isDark ? Colors.white : Colors.black,
                                borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                                onPressed: () =>
                                    _loadInitialData(forceRefresh: true),
                                child: Text(
                                  'Coba Lagi',
                                  style: TextStyle(
                                    color: isDark ? Colors.black : Colors.white,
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
                  else ...[
          // Saat ganti provider, hero/seksi/katalog provider lama
          // langsung diganti shimmer (atau pesan error) pada
          // ketukan yang sama; chip, riwayat, dan menu tetap
          // tampil supaya pilihan aktif terlihat dan bisa diganti.
                    if (_providerLoading)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12,),
                          child:
                              ShimmerPlaceholder(height: 220, borderRadius: 20),
                        ),
                      )
                    else if (_providerError == null && heroItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: FeaturedContentSlider(items: heroItems),
                      ),
                    SliverToBoxAdapter(child: _buildProviderChips(isDark)),
                    if (_history.isNotEmpty)
                      SliverToBoxAdapter(child: _buildHistory(isDark)),
                    SliverToBoxAdapter(child: _buildMenuChips(isDark)),
                    if (_providerLoading)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12,),
                          child: Column(
                            children: [
                              ShimmerPlaceholder(height: 180, borderRadius: 14),
                              SizedBox(height: 16),
                              ShimmerPlaceholder(height: 180, borderRadius: 14),
                            ],
                          ),
                        ),
                      )
                    else if (_providerError != null)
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
                                  _providerError!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDark ? Colors.white : Colors.black,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                CupertinoButton(
                                  color: isDark ? Colors.white : Colors.black,
                                  borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                                  onPressed: () {
                                    final key = _selectedProvider;
                                    if (key != null) {
                                      _selectProvider(key, force: true);
                                    }
                                  },
                                  child: Text(
                                    'Coba Lagi',
                                    style: TextStyle(
                                      color:
                                          isDark ? Colors.black : Colors.white,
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
                    else ...[
                      ..._buildSections(isDark),
                      ..._buildCatalog(isDark),
                    ],
                    SliverToBoxAdapter(
                      child: SizedBox(
                          height: Responsive.bottomNavPadding(context),),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProviderChips(bool isDark) {
    if (_providers.isEmpty) return const SizedBox.shrink();
    final effectiveProvider = _selectedProvider ??
        _providers
            .firstWhere((e) => e.isDefault, orElse: () => _providers.first)
            .key;
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        itemCount: _providers.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final p = _providers[index];
          final active = p.key == effectiveProvider;
          return GestureDetector(
            onTap: () => _selectProvider(p.key),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: active
                    ? (isDark ? Colors.white : Colors.black)
                    : (isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.05)),
                borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                border: Border.all(
                  color: isDark
                      ? AppColors.iosHairlineDark
                      : AppColors.iosHairlineLight,
                  width: 0.5,
                ),
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (active && _providerLoading) ...[
                      CupertinoActivityIndicator(
                        radius: 7,
                        color: isDark ? Colors.black : Colors.white,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      p.name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active
                            ? (isDark ? Colors.black : Colors.white)
                            : (isDark
                                ? AppColors.iosTextSecondaryDark
                                : AppColors.iosTextSecondaryLight),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildSections(bool isDark) {
    final sections = _home?.sections ?? const <DracinSectionModel>[];
    final slivers = <Widget>[];
    for (final section in sections) {
      if (section.items.isEmpty) continue;
      slivers.add(
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                child: Text(
                  section.title,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: isDark
                        ? AppColors.iosTextPrimaryDark
                        : AppColors.iosTextPrimaryLight,
                  ),
                ),
              ),
              SizedBox(
                height: 210,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: section.items.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final item = section.items[index];
                    return PosterCard(
                      title: item.displayTitle,
                      imageUrl: item.poster,
                      width: 126,
                      subtitle: item.episodeCount > 0
                          ? '${item.episodeCount} Episode'
                          : (item.genres.isNotEmpty ? item.genres.first : null),
                      onTap: () => _openDetail(
                        item.slug,
                        title: item.displayTitle,
                        poster: item.poster,
                        provider: item.provider,
                        bookId: item.bookId,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }
    return slivers;
  }

  Widget _buildMenuChips(bool isDark) {
    final menus = <(String, IconData, VoidCallback)>[
      (
        'Unggulan',
        CupertinoIcons.star,
        () => _openBrowse(
              'Unggulan',
              (page) => _repo.getFeatured(page: page),
            ),
      ),
      (
        'Film & Serial',
        CupertinoIcons.film,
        () => _openBrowse(
              'Film & Serial',
              (page) => _repo.getCatalog(
                type: 'movie-series',
                page: page,
                provider: _selectedProvider,
              ),
            ),
      ),
      (
        'Anime',
        CupertinoIcons.play_rectangle,
        () => _openBrowse(
              'Anime',
              (page) => _repo.getCatalog(
                type: 'anime',
                page: page,
                provider: _selectedProvider,
              ),
            ),
      ),
      (
        'Genre',
        CupertinoIcons.square_grid_2x2,
        () => Navigator.of(context).push(
              CupertinoPageRoute(
                builder: (_) =>
                    const DracinTaxonomyScreen(title: 'Genre', isGenre: true),
              ),
            ),
      ),
      (
        'Tag',
        CupertinoIcons.tag,
        () => Navigator.of(context).push(
              CupertinoPageRoute(
                builder: (_) =>
                    const DracinTaxonomyScreen(title: 'Tag', isGenre: false),
              ),
            ),
      ),
    ];
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        itemCount: menus.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final menu = menus[index];
          return GestureDetector(
            onTap: menu.$3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                border: Border.all(
                  color: isDark
                      ? AppColors.iosHairlineDark
                      : AppColors.iosHairlineLight,
                  width: 0.5,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    menu.$2,
                    size: 16,
                    color: isDark
                        ? AppColors.iosTextPrimaryDark
                        : AppColors.iosTextPrimaryLight,
                  ),
                  const SizedBox(width: 6),
                  Center(
                    child: Text(
                      menu.$1,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.iosTextPrimaryDark
                            : AppColors.iosTextPrimaryLight,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHistory(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Terakhir Ditonton',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: isDark
                        ? AppColors.iosTextPrimaryDark
                        : AppColors.iosTextPrimaryLight,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () async {
                  await DracinHistoryService.instance.clear();
                  if (mounted) setState(() => _history = const []);
                },
                child: Text(
                  'Hapus Semua',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.iosTextSecondaryDark
                        : AppColors.iosTextSecondaryLight,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 218,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _history.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = _history[index];
              return SizedBox(
                width: 126,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        GestureDetector(
                          onTap: () => _openDetail(
                            item.slug,
                            title: item.title,
                            poster: item.poster,
                            provider: item.provider,
                            bookId: item.bookId,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                            child: AppNetworkImage(
                              url: item.poster,
                              width: 126,
                              height: 150,
                              fit: BoxFit.cover,
                              borderRadius: 14,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 6,
                          right: 6,
                          child: GestureDetector(
                            onTap: () async {
                              await DracinHistoryService.instance.remove(item);
                              final history =
                                  await DracinHistoryService.instance.getAll();
                              if (mounted) {
                                setState(() => _history = history);
                              }
                            },
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.black.withValues(alpha: 0.55),
                              ),
                              child: const Icon(
                                CupertinoIcons.xmark,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(AppMetrics.tileRadius),
                            ),
                            child: LinearProgressIndicator(
                              value: item.progress,
                              minHeight: 4,
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation(
                                AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title.isEmpty
                          ? item.slug.replaceAll('-', ' ')
                          : item.title,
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
                    Text(
                      'Episode ${item.episode}',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark
                            ? AppColors.iosTextSecondaryDark
                            : AppColors.iosTextSecondaryLight,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _buildCatalog(bool isDark) {
    final catalog = _home?.catalog ?? const <DracinCardModel>[];
    if (catalog.isEmpty) return const [];
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Semua Drama',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: isDark
                        ? AppColors.iosTextPrimaryDark
                        : AppColors.iosTextPrimaryLight,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _openBrowse(
                  'Semua Drama',
                  (page) => _repo.getCatalog(
                    type: 'movie-series',
                    page: page,
                    provider: _selectedProvider,
                  ),
                ),
                child: Text(
                  'Lihat Semua',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.iosTextSecondaryDark
                        : AppColors.iosTextSecondaryLight,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 160,
            mainAxisSpacing: 14,
            crossAxisSpacing: 12,
            childAspectRatio: 0.58,
          ),
          itemCount: catalog.length,
          itemBuilder: (context, index) {
            final item = catalog[index];
            return PosterCard(
              title: item.displayTitle,
              imageUrl: item.poster,
              subtitle: item.episodeCount > 0
                  ? '${item.episodeCount} Episode'
                  : (item.genres.isNotEmpty ? item.genres.first : null),
              onTap: () => _openDetail(
                item.slug,
                title: item.displayTitle,
                poster: item.poster,
                provider: item.provider,
                bookId: item.bookId,
              ),
            );
          },
        ),
      ),
    ];
  }
}
