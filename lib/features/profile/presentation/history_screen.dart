import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/config/api_config.dart';
import '../../../shared/providers/auth_provider.dart';
import '../../../shared/widgets/app_bars.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../anime/data/anime_repository.dart';
import '../../anime/data/models/anime_model.dart';
import '../../../core/services/anime_watch_progress_service.dart';
import '../../comic/data/comic_repository.dart';
import '../../comic/data/models/comic_model.dart';
import '../../comic/presentation/comic_reader_screen.dart';
import '../../novel/data/novel_repository.dart';
import '../../novel/presentation/novel_detail_screen.dart';
import '../../novel/presentation/novel_reader_screen.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../shared/widgets/ad_banner_widget.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../../shared/widgets/smooth_entrance_transition.dart';
import '../../nobar/presentation/widgets/watch_mode_sheet.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

enum _Mode { anime, comic, novel }

class _HistoryScreenState extends State<HistoryScreen> {
  _Mode _mode = _Mode.anime;
  List<Map<String, dynamic>> _animeHistory = [];
  List<Map<String, dynamic>> _comicHistory = [];
  List<Map<String, dynamic>> _novelHistory = [];
  bool _loading = true;
  String? _error;

 // Pagination riwayat anime (server): 50 baris/halaman, load-more saat
 // scroll mendekati bawah, supaya SEMUA riwayat bisa dilihat.
  final ScrollController _scrollController = ScrollController();
  bool _animeLoadingMore = false;
  bool _animeHasMore = false;
  int _animeNextPage = 1;
  final Map<String, Map<String, dynamic>> _mergedAnimeMap = {};

 // Pencarian riwayat anime (server-side, parameter q + pagination).
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScrollNearBottom);
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _onScrollNearBottom() {
    if (_mode != _Mode.anime || _loading || _animeLoadingMore || !_animeHasMore) {
      return;
    }
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 400) {
      _loadMoreAnime();
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      final q = value.trim();
      if (q == _searchQuery) return;
      setState(() => _searchQuery = q);
      _load();
    });
  }

 /// Gabungkan satu halaman riwayat remote ke peta per-anime (satu baris
 /// per anime, seperti sebelumnya) lalu susun ulang daftar terurut.
  void _applyRemoteAnimePage(List<Map<String, dynamic>> items) {
    for (final item in items) {
      final rawId = (item['anime_id'] ?? item['id'] ?? '').toString();
      final cleanId = AnimeWatchProgressService.cleanAnimeSlug(rawId).isNotEmpty
          ? AnimeWatchProgressService.cleanAnimeSlug(rawId)
          : rawId.trim().toLowerCase();
      if (cleanId.isNotEmpty) {
        _mergedAnimeMap[cleanId] = Map<String, dynamic>.from(item);
      }
    }
    _rebuildAnimeList();
  }

  void _rebuildAnimeList() {
    final finalAnime = _mergedAnimeMap.values.toList();
    finalAnime.sort((a, b) {
      final timeA = a['watched_at'] ?? a['updated_at'] ?? a['created_at'];
      final timeB = b['watched_at'] ?? b['updated_at'] ?? b['created_at'];
      if (timeA == null && timeB == null) return 0;
      if (timeA == null) return 1;
      if (timeB == null) return -1;
      return timeB.toString().compareTo(timeA.toString());
    });
    _animeHistory = finalAnime;
  }

 /// Muat halaman berikutnya riwayat anime (dipanggil saat scroll ke bawah).
  Future<void> _loadMoreAnime() async {
    if (_loading || _animeLoadingMore || !_animeHasMore) return;
    setState(() => _animeLoadingMore = true);
    try {
      final raw = await AnimeRepository.instance.getWatchHistoryRaw(
        page: _animeNextPage,
        limit: 50,
        search: _searchQuery.isNotEmpty ? _searchQuery : null,
      );
      if (!mounted) return;
      final items = (raw?['data'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final pages = (raw?['pagination'] as Map?)?['pages'] as int? ??
          (_animeNextPage + (items.length >= 50 ? 1 : 0));
      setState(() {
        _applyRemoteAnimePage(items);
        _animeNextPage += 1;
        _animeHasMore = _animeNextPage <= pages;
        _animeLoadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _animeLoadingMore = false);
    }
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    setState(() {
      _loading = true;
      _error = null;
      _animeLoadingMore = false;
      _animeHasMore = false;
      _animeNextPage = 1;
      _mergedAnimeMap.clear();
    });
    try {
      final localAnimeHistory =
          await AnimeWatchProgressService.instance.getRecentAnimeHistoryMaps();

      List<Map<String, dynamic>> remoteAnime = [];
      List<Map<String, dynamic>> remoteComic = [];

      if (auth.isAuthenticated) {
    // Halaman pertama riwayat anime (50 baris); halaman berikutnya
    // dimuat otomatis saat scroll (_loadMoreAnime).
        final rawAnime = await AnimeRepository.instance
            .getWatchHistoryRaw(
              page: 1,
              limit: 50,
              search: _searchQuery.isNotEmpty ? _searchQuery : null,
            )
            .catchError((_) => null);
        if (rawAnime != null) {
          remoteAnime = (rawAnime['data'] as List? ?? [])
              .whereType<Map<String, dynamic>>()
              .toList();
          final pages =
              (rawAnime['pagination'] as Map?)?['pages'] as int? ?? 1;
          _animeNextPage = 2;
          _animeHasMore = pages > 1;
        } else {
     // Fallback ke endpoint lama bila raw gagal (tetap 50 pertama).
          remoteAnime = await AnimeRepository.instance
              .watchHistory(search: _searchQuery.isNotEmpty ? _searchQuery : null)
              .catchError((_) => <Map<String, dynamic>>[]);
          _animeHasMore = false;
        }
        remoteComic = await ComicRepository.instance
            .readHistory()
            .catchError((_) => <Map<String, dynamic>>[]);
      }

   // Gabungkan riwayat anime lokal dan remote secara cerdas:
   // 1. Masukkan semua riwayat dari server (katalog lengkap riwayat akun)
      _applyRemoteAnimePage(remoteAnime);

   // 2. Timpa/update dengan riwayat lokal perangkat (progress detik realtime lokal)
      for (final local in localAnimeHistory) {
        final rawId = (local['anime_id'] ?? local['id'] ?? '').toString();
        final cleanId = AnimeWatchProgressService.cleanAnimeSlug(rawId).isNotEmpty
            ? AnimeWatchProgressService.cleanAnimeSlug(rawId)
            : rawId.trim().toLowerCase();
        if (cleanId.isEmpty) continue;

        if (_mergedAnimeMap.containsKey(cleanId)) {
          final existing = _mergedAnimeMap[cleanId]!;
          _mergedAnimeMap[cleanId] = {
            ...existing,
            ...local,
      // Pertahankan thumbnail/title remote jika di lokal belum sempat terisi lengkap
            'thumbnail': (local['thumbnail'] != null && local['thumbnail'].toString().isNotEmpty)
                ? local['thumbnail']
                : existing['thumbnail'],
            'anime_title': (local['anime_title'] != null &&
                    local['anime_title'].toString().isNotEmpty &&
                    local['anime_title'] != cleanId)
                ? local['anime_title']
                : (existing['anime_title'] ?? cleanId),
          };
        } else {
          _mergedAnimeMap[cleanId] = Map<String, dynamic>.from(local);
        }
      }
      _rebuildAnimeList();

      List<Map<String, dynamic>> localNovel = [];
      try {
        localNovel = await NovelRepository.instance.getReadingHistory();
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _comicHistory = remoteComic;
        _novelHistory = localNovel;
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

  bool _historyItemMatchesId(Map<String, dynamic> item, String id) {
    const idKeys = [
      'anime_id',
      'comic_slug',
      'comic_id',
      'novel_slug',
      'slug',
      'id',
    ];
    for (final key in idKeys) {
      final value = item[key]?.toString();
      if (value != null && value.isNotEmpty && value == id) return true;
    }
  // Anime: id tersimpan bisa beda format slug dengan id dari model.
    final cleanId = AnimeWatchProgressService.cleanAnimeSlug(id);
    if (cleanId.isNotEmpty) {
      for (final key in idKeys) {
        final value = item[key]?.toString();
        if (value != null &&
            AnimeWatchProgressService.cleanAnimeSlug(value) == cleanId) {
          return true;
        }
      }
    }
    return false;
  }

  Future<void> _removeItem(String id) async {
    HapticFeedback.lightImpact();
  // Mode ditangkap di awal: user bisa pindah tab selama await, dan item
  // dihapus berdasarkan id (bukan index yang bisa basi setelah reload).
    final mode = _mode;
    try {
      if (mode == _Mode.anime) {
        await AnimeWatchProgressService.instance.removeAnimeHistory(id);
        AnimeRepository.instance.removeFromHistory(id).catchError((_) {});
      } else if (mode == _Mode.comic) {
        await ComicRepository.instance.removeFromHistory(id);
      } else {
        await NovelRepository.instance.removeHistory(id);
      }
      if (!mounted) return;
      setState(() {
        if (mode == _Mode.anime) {
          _mergedAnimeMap.removeWhere(
            (key, item) =>
                key == AnimeWatchProgressService.cleanAnimeSlug(id) ||
                _historyItemMatchesId(item, id),
          );
          _animeHistory.removeWhere((item) => _historyItemMatchesId(item, id));
        } else if (mode == _Mode.comic) {
          _comicHistory.removeWhere((item) => _historyItemMatchesId(item, id));
        } else {
          _novelHistory.removeWhere((item) => _historyItemMatchesId(item, id));
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Riwayat berhasil dihapus'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Gagal menghapus riwayat. Silakan coba lagi.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  String _formatRelativeTime(String? raw) {
    return AppDateUtils.formatTimeAgo(raw);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentList = _mode == _Mode.anime
        ? _animeHistory
        : (_mode == _Mode.comic ? _comicHistory : _novelHistory);

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SmoothEntranceTransition(
          child: Center(
            child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.isDesktop(context)
                  ? Responsive.maxProfileWidth
                  : double.infinity,
            ),
            child: RefreshIndicator(
              color: isDark ? AppColors.primary : AppColors.amberDeep,
              edgeOffset: 112,
              onRefresh: _load,
              child: CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
            slivers: [
       // Floating Bubble Top Bar
              FloatingBubbleSliverAppBar(
                title: 'Riwayat',
                titleTrailing: currentList.isNotEmpty
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : AppColors.ink)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(
                            AppMetrics.pillRadius,
                          ),
                        ),
                        child: Text(
                          '${currentList.length}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : AppColors.ink,
                          ),
                        ),
                      )
                    : null,
                actions: [
                  BubbleIconButton(
                    icon: CupertinoIcons.arrow_clockwise,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      _load();
                    },
                  ),
                ],
              ),

       // Segmented Control (Anime vs Komik vs Novel)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.primary
                          : Colors.white,
                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : AppColors.ink.withValues(alpha: 0.08),
                        width: AppMetrics.borderWidth,
                      ),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: CupertinoSlidingSegmentedControl<_Mode>(
                      groupValue: _mode,
                      backgroundColor: Colors.transparent,
                      thumbColor: isDark ? AppColors.darkSurfaceAlt : Colors.white,
                      children: {
                        _Mode.anime: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.play_circle_fill,
                                size: 14,
                                color: _mode == _Mode.anime
                                    ? (isDark ? Colors.white : AppColors.ink)
                                    : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Anime (${_animeHistory.length})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _mode == _Mode.anime
                                      ? (isDark ? Colors.white : AppColors.ink87)
                                      : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _Mode.comic: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.book_fill,
                                size: 14,
                                color: _mode == _Mode.comic
                                    ? (isDark ? Colors.white : AppColors.ink)
                                    : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Komik (${_comicHistory.length})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _mode == _Mode.comic
                                      ? (isDark ? Colors.white : AppColors.ink87)
                                      : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _Mode.novel: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                CupertinoIcons.text_quote,
                                size: 14,
                                color: _mode == _Mode.novel
                                    ? (isDark ? Colors.white : AppColors.ink)
                                    : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Novel (${_novelHistory.length})',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _mode == _Mode.novel
                                      ? (isDark ? Colors.white : AppColors.ink87)
                                      : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                                ),
                              ),
                            ],
                          ),
                        ),
                      },
                      onValueChanged: (val) {
                        if (val != null && val != _mode) {
                          HapticFeedback.selectionClick();
                          setState(() => _mode = val);
                        }
                      },
                    ),
                  ),
                ),
              ),

       // Kolom pencarian riwayat anime (server-side, ikut pagination)
              if (_mode == _Mode.anime)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : AppColors.ink.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                        border: Border.all(
                          color: isDark ? Colors.white12 : AppColors.ink12,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            CupertinoIcons.search,
                            size: 16,
                            color: AppColors.lightTextMuted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              style: const TextStyle(fontSize: 13),
                              decoration: const InputDecoration(
                                hintText: 'Cari judul anime / nomor episode...',
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: _onSearchChanged,
                            ),
                          ),
                          if (_searchQuery.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _searchDebounce?.cancel();
                                _searchController.clear();
                                if (_searchQuery.isNotEmpty) {
                                  setState(() => _searchQuery = '');
                                  _load();
                                }
                              },
                              child: const Icon(
                                CupertinoIcons.clear_circled_solid,
                                size: 16,
                                color: AppColors.lightTextMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),

       // Banner Ad
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: AdBannerWidget(),
                ),
              ),

       // Content Area
              if (_loading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CupertinoActivityIndicator(radius: 14),
                  ),
                )
              else if (_error != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: ErrorState(message: _error!, onRetry: _load),
                  ),
                )
              else if (currentList.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: EmptyState(
                      icon: CupertinoIcons.clock,
                      title: _mode == _Mode.anime && _searchQuery.isNotEmpty
                          ? 'Tidak ditemukan'
                          : 'Belum ada riwayat',
                      subtitle: _mode == _Mode.anime && _searchQuery.isNotEmpty
                          ? 'Tidak ada riwayat yang cocok dengan "$_searchQuery".'
                          : _mode == _Mode.anime
                              ? 'Tonton episode anime untuk menyimpannya di sini.'
                              : (_mode == _Mode.comic
                                  ? 'Baca chapter komik untuk menyimpannya di sini.'
                                  : 'Baca chapter web novel untuk menyimpannya di sini.'),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (ctx, index) {
                        final item = currentList[index];
                        return _buildHistoryTile(item, index, isDark);
                      },
                      childCount: currentList.length,
                    ),
                  ),
                ),

       // Footer pagination: indikator saat memuat halaman berikut
              if (_mode == _Mode.anime && !_loading && _error == null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Center(
                      child: _animeLoadingMore
                          ? const CupertinoActivityIndicator(radius: 11)
                          : (_animeHasMore
                              ? Text(
                                  'Scroll ke bawah untuk memuat lebih banyak',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark
                                        ? AppColors.darkTextMuted
                                        : AppColors.lightTextMuted,
                                  ),
                                )
                              : (currentList.isNotEmpty
                                  ? Text(
                                      'Semua riwayat sudah dimuat',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isDark
                                            ? AppColors.darkTextMuted
                                            : AppColors.lightTextMuted,
                                      ),
                                    )
                                  : const SizedBox.shrink())),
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
),
    );
  }

  Widget _buildHistoryTile(Map<String, dynamic> item, int index, bool isDark) {
    if (_mode == _Mode.anime) {
      final m = AnimeHistoryModel.fromJson(item);
      final thumb = m.thumbnail;
      final timeStr = _formatRelativeTime(m.watchedAt);
      final hasProgress = m.durationProgressText.isNotEmpty;

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: AppMetrics.borderWidth,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: isDark ? 0.20 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
            onTap: () async {
              HapticFeedback.selectionClick();

       // Clean episodeId: never default to animeId as that breaks URL resolution
              String epId = '';
              if (m.episodeId != null &&
                  m.episodeId!.isNotEmpty &&
                  m.episodeId != m.animeId) {
                epId = m.episodeId!;
              } else if (m.episodeNumber != null &&
                  m.episodeNumber!.isNotEmpty &&
                  m.episodeNumber != '0') {
                epId = m.episodeNumber!;
              }

              if (!mounted) return;
              await showWatchModeSheet(
                context: context,
                animeId: m.animeId,
                animeTitle: m.animeTitle,
                animeThumb: thumb ?? '',
                episodeId: epId,
                episodeLabel: m.formattedEpisode,
                episodeUrl: m.episodeUrl,
                startAt: m.currentTime > 0 ? Duration(seconds: m.currentTime) : Duration.zero,
              );
              _load();
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
         // Poster Thumbnail
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    child: Stack(
                      children: [
                        SizedBox(
                          width: 68,
                          height: 92,
                          child: thumb != null && thumb.isNotEmpty
                              ? Image.network(
                                  thumb.startsWith('http') ? thumb : '${ApiConfig.baseUrl}$thumb',
                                  fit: BoxFit.cover,
                                  cacheWidth: 210,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: isDark ? AppColors.darkCardElevated : AppColors.lightSurfaceAlt,
                                    child: const Icon(CupertinoIcons.film, color: AppColors.lightTextMuted, size: 24),
                                  ),
                                )
                              : Container(
                                  color: isDark ? AppColors.darkCardElevated : AppColors.lightSurfaceAlt,
                                  child: const Icon(CupertinoIcons.film, color: AppColors.lightTextMuted, size: 24),
                                ),
                        ),
                        Positioned(
                          bottom: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.ink.withValues(alpha: 0.65),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(CupertinoIcons.play_arrow_solid, color: Colors.white, size: 10),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),

         // Detail Column
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.animeTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),

            // Episode Pill Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: AppColors.sakuraGradient),
                            borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(CupertinoIcons.play_circle_fill, size: 12, color: Colors.white),
                              const SizedBox(width: 4),
                              Text(
                                m.formattedEpisode,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

            // Progress / Time Info
                        Row(
                          children: [
                            if (hasProgress) ...[
                              Icon(
                                CupertinoIcons.time,
                                size: 12,
                                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                m.durationProgressText,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (timeStr.isNotEmpty)
                              Text(
                                timeStr,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

         // Trailing Action Buttons
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          CupertinoIcons.play_arrow_solid,
                          color: isDark ? Colors.white : AppColors.ink,
                          size: 14,
                        ),
                      ),
                      const SizedBox(height: 18),
                      GestureDetector(
                        onTap: () => _removeItem(m.animeId),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                          ),
                          child: Icon(
                            CupertinoIcons.trash,
                            size: 16,
                            color: isDark ? Colors.white38 : AppColors.ink26,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else if (_mode == _Mode.comic) {
      final m = ComicHistoryModel.fromJson(item);
      final thumb = (m.comicThumbnail != null && m.comicThumbnail!.isNotEmpty)
          ? m.comicThumbnail!
          : (ComicModel.extractThumbnail(item) ?? '');
      final timeStr = _formatRelativeTime(m.readAt);
      final hasPage = m.pageProgress.isNotEmpty;

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: AppMetrics.borderWidth,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: isDark ? 0.20 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
            onTap: () async {
              HapticFeedback.selectionClick();
              await Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (_) => ComicReaderScreen(
                    chapterId: ComicModel.extractCleanSlug(m.chapterSlug ?? ''),
                    chapterLabel: m.formattedChapter,
                    comicSlug: ComicModel.extractCleanSlug(m.comicSlug),
                    comicTitle: m.comicTitle,
                    comicThumb: thumb,
                    initialPage: m.lastPage > 1 ? (m.lastPage - 1) : null,
                  ),
                ),
              );
              _load();
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
         // Poster Thumbnail
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    child: Stack(
                      children: [
                        SizedBox(
                          width: 68,
                          height: 92,
                          child: thumb.isNotEmpty
                              ? AppNetworkImage(
                                  url: thumb,
                                  width: 68,
                                  height: 92,
                                  fit: BoxFit.cover,
                                  borderRadius: 10,
                                )
                              : Container(
                                  color: isDark ? AppColors.darkCardElevated : AppColors.lightSurfaceAlt,
                                  child: const Icon(CupertinoIcons.book, color: AppColors.lightTextMuted, size: 24),
                                ),
                        ),
                        Positioned(
                          bottom: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.ink.withValues(alpha: 0.65),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(CupertinoIcons.book_fill, color: Colors.white, size: 10),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),

         // Detail Column
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.comicTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),

            // Chapter Pill Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.40),
                              width: 0.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(CupertinoIcons.book_fill, size: 12, color: AppColors.primary),
                              const SizedBox(width: 4),
                              Text(
                                m.formattedChapter,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

            // Progress / Time Info
                        Row(
                          children: [
                            if (hasPage) ...[
                              Icon(
                                CupertinoIcons.bookmark,
                                size: 12,
                                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                m.pageProgress,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (timeStr.isNotEmpty)
                              Text(
                                timeStr,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

         // Trailing Action Buttons
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.book_solid,
                          color: AppColors.primary,
                          size: 14,
                        ),
                      ),
                      const SizedBox(height: 18),
                      GestureDetector(
                        onTap: () => _removeItem(m.comicSlug),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                          ),
                          child: Icon(
                            CupertinoIcons.trash,
                            size: 16,
                            color: isDark ? Colors.white38 : AppColors.ink26,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      final novelTitle = item['novel_title']?.toString() ?? 'Web Novel';
      final novelSlug = item['novel_slug']?.toString() ?? '';
      final chapterTitle = item['chapter_title']?.toString() ?? '';
      final chapterSlug = item['chapter_slug']?.toString() ?? '';
      final posterRaw = item['novel_poster']?.toString() ?? '';
      final thumb = ApiEndpoints.novelImageUrl(posterRaw);
      final timeStr = _formatRelativeTime(item['updated_at']?.toString());
      final progress = (item['progress'] as num?)?.toDouble() ?? 0.0;
      final progressPercent = (progress * 100).toInt();

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: AppMetrics.borderWidth,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: isDark ? 0.20 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
            onTap: () async {
              HapticFeedback.selectionClick();
              if (chapterSlug.isNotEmpty) {
                await Navigator.push(
                  context,
                  CupertinoPageRoute(
                    builder: (_) => NovelReaderScreen(
                      chapterSlug: chapterSlug,
                      novelSlug: novelSlug,
                      novelTitle: novelTitle,
                      novelPoster: posterRaw,
                    ),
                  ),
                );
              } else {
                await Navigator.push(
                  context,
                  CupertinoPageRoute(
                    builder: (_) => NovelDetailScreen(
                      slug: novelSlug,
                      initialTitle: novelTitle,
                      initialPoster: posterRaw,
                    ),
                  ),
                );
              }
              _load();
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
         // Poster Thumbnail
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    child: Stack(
                      children: [
                        SizedBox(
                          width: 68,
                          height: 92,
                          child: thumb.isNotEmpty
                              ? AppNetworkImage(
                                  url: thumb,
                                  width: 68,
                                  height: 92,
                                  fit: BoxFit.cover,
                                  borderRadius: 10,
                                )
                              : Container(
                                  color: isDark ? AppColors.darkCardElevated : AppColors.lightSurfaceAlt,
                                  child: const Icon(CupertinoIcons.text_quote, color: AppColors.lightTextMuted, size: 24),
                                ),
                        ),
                        Positioned(
                          bottom: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.ink.withValues(alpha: 0.65),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(CupertinoIcons.book_fill, color: Colors.white, size: 10),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),

         // Detail Column
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          novelTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),

            // Chapter Pill Badge
                        if (chapterTitle.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.35),
                                width: 0.5,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(CupertinoIcons.text_quote, size: 12, color: AppColors.primary),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    chapterTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 8),

            // Progress / Time Info
                        Row(
                          children: [
                            if (progressPercent > 0) ...[
                              Icon(
                                CupertinoIcons.chart_bar_alt_fill,
                                size: 12,
                                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '$progressPercent%',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (timeStr.isNotEmpty)
                              Text(
                                timeStr,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

         // Trailing Action Buttons
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.book_solid,
                          color: AppColors.primary,
                          size: 14,
                        ),
                      ),
                      const SizedBox(height: 18),
                      GestureDetector(
                        onTap: () => _removeItem(novelSlug),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                          ),
                          child: Icon(
                            CupertinoIcons.trash,
                            size: 16,
                            color: isDark ? Colors.white38 : AppColors.ink26,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
  }
}
