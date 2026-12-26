import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/anime_watch_progress_service.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/poster_card.dart';
import '../../../shared/widgets/shimmer_placeholder.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/bubble_decorations.dart';
import '../../anime/data/anime_repository.dart';
import '../../anime/data/models/anime_model.dart';
import '../../anime/presentation/anime_detail_screen.dart';
import '../../anime/presentation/anime_search_screen.dart';
import '../../anime/presentation/anime_schedule_screen.dart';
import '../../anime/presentation/anime_completed_screen.dart';
import '../../anime/presentation/anime_list_screen.dart';
import '../../anime/presentation/anime_new_releases_screen.dart';
import '../../genre/presentation/unified_genre_screen.dart';
import '../../genre/presentation/genre_detail_screen.dart';
import '../../../shared/widgets/featured_content_slider.dart';
import '../data/models/ylnime_extra_models.dart';
import 'anime_hyper_screen.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../../shared/widgets/ad_banner_widget.dart';
import '../../notifications/presentation/widgets/universal_notification_button.dart';
import '../../announcement/presentation/widgets/announcement_banner.dart';
import '../../nobar/presentation/widgets/watch_mode_sheet.dart';
import '../../../core/services/adult_content_service.dart';
import '../../jav/presentation/jav_home_screen.dart';
import '../../gamification/presentation/widgets/daily_xp_streak_banner.dart';

/// Pisahkan genre terakhir yang nempel ke sinopsis dari API.
/// Contoh: "Action • Adventure • ComedyGold Roger..." -> "Action • Adventure • Comedy • Gold Roger..."
String _tidySynopsis(String raw) {
  var s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  s = s.replaceAllMapped(
    RegExp(r'(•\s*[A-Za-z]+)([A-Z][a-z])'),
    (m) => '${m.group(1)} • ${m.group(2)}',
  );
  return s.replaceAll(RegExp(r'•\s*•'), '•').trim();
}


class AnimeHomeScreen extends StatefulWidget {
  const AnimeHomeScreen({super.key});

  @override
  State<AnimeHomeScreen> createState() => _AnimeHomeScreenState();
}

class _AnimeHomeScreenState extends State<AnimeHomeScreen>
    with WidgetsBindingObserver {
  static const List<Map<String, String>> _popularAnimeGenres = [
    {'name': 'Action', 'slug': 'action'},
    {'name': 'Romance', 'slug': 'romance'},
    {'name': 'Fantasy', 'slug': 'fantasy'},
    {'name': 'Isekai', 'slug': 'isekai'},
    {'name': 'Comedy', 'slug': 'comedy'},
    {'name': 'Supernatural', 'slug': 'supernatural'},
    {'name': 'School', 'slug': 'school'},
    {'name': 'Sci-Fi', 'slug': 'sci-fi'},
    {'name': 'Sports', 'slug': 'sports'},
  ];

  final _repo = AnimeRepository.instance;
  List<AnimeModel> _carouselAnime = [];
  List<AnimeModel> _newReleases = [];
  List<AnimeModel> _topAnime = [];
  List<AnimeModel> _todayAnime = [];
  String _todayDay = '';
  List<AnimeModel> _ongoing = [];
  List<AnimeModel> _completed = [];
  List<AnimeModel> _allAnime = [];
  List<ContinueWatchingItem> _continueWatching = [];
  List<AnimeModel> _movieAnime = [];
  List<AnimeModel> _hypeAnime = [];
  bool _loading = true;
  String? _error;
  bool _loadInFlight = false;
  int _emptyRetryToken = 0;
  late final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_repo.hasCachedHome) {
      _applyPrimaryData(
        _repo.cachedHome!,
        _repo.cachedScheduleToday ?? const TodayScheduleModel(),
      );
      _loading = false;
    }
    _load();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Future.delayed(const Duration(milliseconds: 1200), () {
          if (mounted) {
            AnnouncementBanner.checkAndShowNewAnnouncementPopup(context);
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _emptyRetryToken++;
    WidgetsBinding.instance.removeObserver(this);
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
  // Aplikasi kembali ke depan dan katalog sedang kosong -> muat ulang
  // otomatis, user tidak perlu pull-refresh manual.
    if (state == AppLifecycleState.resumed &&
        !_loadInFlight &&
        _carouselAnime.isEmpty &&
        _ongoing.isEmpty &&
        _newReleases.isEmpty) {
      _load();
    }
  }

  String _translateDay(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'monday':
        return 'Senin';
      case 'tuesday':
        return 'Selasa';
      case 'wednesday':
        return 'Rabu';
      case 'thursday':
        return 'Kamis';
      case 'friday':
        return 'Jumat';
      case 'saturday':
        return 'Sabtu';
      case 'sunday':
        return 'Minggu';
      default:
        return raw;
    }
  }

  void _applyPrimaryData(
    Map<String, dynamic> rawHomeData,
    TodayScheduleModel todayData, {
    List<AnimeModel> newReleasesFallback = const [],
  }) {
    final homeData = (rawHomeData['data'] is Map)
        ? Map<String, dynamic>.from(rawHomeData['data'] as Map)
        : rawHomeData;

    var continueList = <ContinueWatchingItem>[];
    final continueRaw = homeData['continue_watching'] ?? rawHomeData['continue_watching'];
    if (continueRaw is List) {
      continueList = continueRaw
          .map((e) => ContinueWatchingItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }

    final carouselList = _extractList(homeData, 'carousel');
    final newReleasesList = _extractList(homeData, 'new_releases');
    final topAnimeList = _extractTopAnime(homeData);

    final ongoing = _extractList(homeData, 'ongoing_anime').isNotEmpty
        ? _extractList(homeData, 'ongoing_anime')
        : _extractList(homeData, 'ongoing');

    final completed = _extractList(homeData, 'completed_anime').isNotEmpty
        ? _extractList(homeData, 'completed_anime')
        : _extractList(homeData, 'completed');

    final todayList = todayData.animeList;
    final todayDay = _translateDay(todayData.today);

    List<AnimeModel> dedupe(List<AnimeModel> list) {
      final seen = <String>{};
      return list.where((a) {
        final key = a.id.isNotEmpty ? a.id : a.title.trim().toLowerCase();
        if (key.isEmpty || seen.contains(key)) return false;
        seen.add(key);
        return true;
      }).toList();
    }

    final carouselAnime = dedupe(carouselList);
    final newReleasesRaw = newReleasesList.isNotEmpty ? newReleasesList : newReleasesFallback;
    final newReleases = dedupe(newReleasesRaw);
    final topAnime = dedupe(topAnimeList);
    final todayAnime = dedupe(todayList);
    final distinctOngoing = dedupe(ongoing);
    final distinctCompleted = dedupe(completed);

    final allMap = <String, AnimeModel>{};
    for (final a in [
      ...carouselList,
      ...newReleasesRaw,
      ...topAnimeList,
      ...todayList,
      ...ongoing,
      ...completed,
    ]) {
      if (a.id.isNotEmpty) {
        allMap[a.id] = a;
      } else if (a.title.isNotEmpty) {
        allMap[a.title] = a;
      }
    }

  // ANTI-HILANG: hasil fetch yang kosong (gagal / rate-limit / respons
  // parsial) TIDAK boleh menimpa section yang sudah berisi data bagus.
  // Section hanya diganti bila data barunya memang tidak kosong.
    if (carouselAnime.isNotEmpty) _carouselAnime = carouselAnime;
    if (newReleases.isNotEmpty) {
      _newReleases = newReleases;
      HomeWidgetService.instance.updateLatestAnimeList(_newReleases).ignore();
    }
    if (topAnime.isNotEmpty) _topAnime = topAnime;
    if (todayAnime.isNotEmpty) {
      _todayAnime = todayAnime;
      _todayDay = todayDay;
    }
    if (distinctOngoing.isNotEmpty) _ongoing = distinctOngoing;
    if (_completed.isEmpty) {
      _completed = distinctCompleted;
    }
    if (allMap.isNotEmpty) _allAnime = allMap.values.toList();
  // Gabungkan history lokal terbaru dan cache backend
    AnimeWatchProgressService.instance.getRecentContinueWatching().then((localList) {
      if (!mounted) return;
      final Map<String, ContinueWatchingItem> m = {};
      for (final item in continueList) {
        final k = AnimeWatchProgressService.cleanAnimeSlug(item.animeId ?? item.title);
        if (k.isNotEmpty) m[k] = item;
      }
      for (final item in localList) {
        final k = AnimeWatchProgressService.cleanAnimeSlug(item.animeId ?? item.title);
        if (k.isNotEmpty) m[k] = item;
      }
      if (m.isNotEmpty) {
        final mergedList = m.values.toList();
        setState(() => _continueWatching = mergedList);
        if (mergedList.isNotEmpty) {
          HomeWidgetService.instance.updateContinueWatchingList(mergedList).ignore();
        }
      }
    });
    if (_hypeAnime.isEmpty && topAnimeList.isNotEmpty) {
      _hypeAnime = topAnimeList;
    }
  }

  Future<void> _load() async {
    if (_loadInFlight) return;
    _loadInFlight = true;
    try {
      await _loadInner();
    } finally {
      _loadInFlight = false;
    }
  }

 /// Satu kali muat ulang otomatis tertunda saat katalog masih kosong,
 /// agar user tidak perlu pull-refresh manual setelah kegagalan sesaat.
  void _scheduleEmptyRetry() {
    final token = ++_emptyRetryToken;
    Future.delayed(const Duration(seconds: 6), () {
      if (!mounted || token != _emptyRetryToken || _loadInFlight) return;
      if (_carouselAnime.isEmpty && _ongoing.isEmpty && _newReleases.isEmpty) {
        _load();
      }
    });
  }

  Future<void> _loadInner() async {
    final hasData = _carouselAnime.isNotEmpty || _ongoing.isNotEmpty;
    if (!hasData) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
   // 1. Tahap 1: konten utama (home & schedule telah di-prefetch saat splash).
   // Error TIDAK lagi ditelan menjadi map kosong: kegagalan dibedakan dari
   // hasil sukses agar data lama tidak tertimpa tampilan kosong.
      Object? primaryError;
      Future<Map<String, dynamic>?> fetchHome() async {
        try {
          return await _repo.home(forceRefresh: !hasData);
        } catch (e) {
          primaryError = e;
          return null;
        }
      }

      Future<TodayScheduleModel> fetchToday() async {
        try {
          return await _repo.scheduleToday();
        } catch (_) {
          return _repo.cachedScheduleToday ?? const TodayScheduleModel();
        }
      }

      final primaryResults = await Future.wait<dynamic>([
        fetchHome(),
        fetchToday(),
      ]);
      if (!mounted) return;

      final homeData = primaryResults[0] as Map<String, dynamic>?;
      final todayData = primaryResults[1] as TodayScheduleModel;

      if (homeData == null || homeData.isEmpty) {
    // Repository sudah retry 3x + fallback cache dan tetap kosong/gagal.
        if (_repo.hasCachedHome && !hasData) {
     // Tampilkan katalog sukses terakhir, bukan layar kosong.
          setState(() {
            _applyPrimaryData(_repo.cachedHome!, todayData);
            _loading = false;
            _error = null;
          });
          return;
        }
        if (!hasData) {
          setState(() {
            _loading = false;
            _error = primaryError != null
                ? _repo.errorMessage(primaryError)
                : 'Gagal memuat katalog anime. Periksa koneksi internet kamu.';
          });
          _scheduleEmptyRetry();
          return;
        }
    // Data lama masih ada di layar: pertahankan apa adanya (stale).
        setState(() => _loading = false);
        return;
      }

      _emptyRetryToken++;
      setState(() {
        _applyPrimaryData(
          homeData,
          todayData,
        );
        _loading = false;
        _error = null;
      });

   // 2. Tahap 2: Muat data sekunder (movies, hyper) secara efisien & ter-cache
      final secondaryResults = await Future.wait<dynamic>([
        _repo.getMovies(page: 1).catchError((_) => <AnimeModel>[]),
        _repo.getContinueWatching().catchError((_) => <ContinueWatchingItem>[]),
        _repo.getHyper().catchError((_) => null),
      ]);
      if (!mounted) return;

      final movieP1 = secondaryResults[0] as List<AnimeModel>;
      final continueList = secondaryResults[1] as List<ContinueWatchingItem>;
      final hyperData = secondaryResults[2] as HyperPageData?;

      final rawMovies = movieP1;
      final movieSeen = <String>{};
      final distinctMovies = rawMovies.where((m) {
        final k = m.id.isNotEmpty ? m.id : m.title.trim().toLowerCase();
        if (k.isEmpty || movieSeen.contains(k)) return false;
        movieSeen.add(k);
        return true;
      }).toList();

      final hypeList = <AnimeModel>[];
      if (hyperData != null) {
        if (hyperData.champion != null) {
          final c = hyperData.champion!;
          hypeList.add(AnimeModel(
            id: c.seriesKey ?? c.url ?? c.title,
            title: c.title,
            thumb: c.cover ?? c.backdrop,
            status: c.views != null ? '${c.views} views' : 'TerHype',
          ),);
        }
        for (final r in hyperData.rankings) {
          hypeList.add(AnimeModel(
            id: r.seriesKey ?? r.url ?? r.title,
            title: r.title,
            thumb: r.cover,
            status: r.views != null ? '${r.views} views' : 'TerHype',
          ),);
        }
      }
      if (hypeList.isEmpty && _topAnime.isNotEmpty) {
        hypeList.addAll(_topAnime);
      }

   // Prioritaskan history lokal terbaru terlebih dahulu, lalu gabungkan dari backend
      final localContinue = await AnimeWatchProgressService.instance.getRecentContinueWatching();
      final Map<String, ContinueWatchingItem> mergedMap = {};

   // 1. Masukkan item dari backend terlebih dahulu
      for (final item in continueList) {
        final key = AnimeWatchProgressService.cleanAnimeSlug(item.animeId ?? item.title);
        if (key.isNotEmpty) {
          mergedMap[key] = item;
        }
      }

   // 2. Timpa dengan item lokal (paling update di perangkat ini)
      for (final item in localContinue) {
        final key = AnimeWatchProgressService.cleanAnimeSlug(item.animeId ?? item.title);
        if (key.isNotEmpty) {
          mergedMap[key] = item;
        }
      }

      final List<ContinueWatchingItem> finalContinue = mergedMap.values.toList();

      setState(() {
        _continueWatching = finalContinue;
        _movieAnime = distinctMovies;
        if (hypeList.isNotEmpty) {
          _hypeAnime = hypeList;
        }
      });
      if (finalContinue.isNotEmpty) {
        HomeWidgetService.instance.updateContinueWatchingList(finalContinue).ignore();
      }
    } catch (e) {
      if (!mounted) return;
      if (_carouselAnime.isEmpty && _ongoing.isEmpty) {
        setState(() {
          _error = _repo.errorMessage(e);
          _loading = false;
        });
      }
    }
  }

  List<AnimeModel> _extractTopAnime(Map<String, dynamic> data) {
    final top = data['top_anime'];
    if (top is Map) {
      for (final period in ['today', 'seven_days', 'yesterday', 'thirty_days']) {
        if (top[period] is List && (top[period] as List).isNotEmpty) {
          return (top[period] as List)
              .map((e) => AnimeModel.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        }
      }
    } else if (top is List) {
      return top
          .map((e) => AnimeModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return [];
  }

  List<AnimeModel> _extractList(Map<String, dynamic> data, String key) {
    var v = data[key];
    if (v == null) {
      if (key == 'ongoing' || key == 'ongoing_anime') {
        v = data['ongoing'] ?? data['ongoing_anime'] ?? (data['data'] is List ? data['data'] : null);
      } else if (key == 'completed' || key == 'completed_anime') {
        v = data['completed'] ?? data['completed_anime'];
      } else if (key == 'latest' || key == 'latest_anime') {
        v = data['latest'] ?? data['latest_anime'] ?? data['latest_episode'] ?? data['latest_update'] ?? (data['data'] is List ? data['data'] : null);
      } else if (key == 'new_releases') {
        v = data['new_releases'] ?? data['latest_episode'] ?? data['latest_update'] ?? data['latest'] ?? (data['data'] is List ? data['data'] : null);
      } else if (key == 'carousel') {
        v = data['carousel'] ?? (data['data'] is List ? (data['data'] as List).take(8).toList() : null);
      }
    }
    if (v is List) {
      return v
          .map((e) => AnimeModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    if (v is Map) {
      for (final k in ['items', 'data', 'list', 'results', 'anime_list']) {
        if (v[k] is List) {
          return (v[k] as List)
              .map((e) => AnimeModel.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        }
      }
      if (v['title'] != null && !v.containsKey('carousel') && !v.containsKey('ongoing')) {
        return [AnimeModel.fromJson(Map<String, dynamic>.from(v))];
      }
    }
    return [];
  }

  void _resumeWatching(ContinueWatchingItem item) {
    HapticFeedback.selectionClick();
    String? seriesSlug;
    if (item.animeId != null && item.animeId!.isNotEmpty && !item.animeId!.contains(' ')) {
      seriesSlug = item.animeId;
    } else if (item.url != null && item.url!.contains('series=')) {
      seriesSlug = AnimeWatchProgressService.cleanAnimeSlug(item.url!);
    } else if (item.episodeUrl != null && item.episodeUrl!.contains('series=')) {
      seriesSlug = AnimeWatchProgressService.cleanAnimeSlug(item.episodeUrl!);
    }

    final rawEpId = item.episodeId ?? item.url;
    final epId = (rawEpId != null && rawEpId != seriesSlug) ? rawEpId : '';

    if (epId.isNotEmpty) {
      showWatchModeSheet(
        context: context,
        animeId: seriesSlug ?? '',
        animeTitle: item.title,
        animeThumb: item.cover ?? '',
        episodeId: epId,
        episodeLabel: item.episode ?? 'Episode',
        episodeUrl: item.episodeUrl ?? item.url,
        startAt: item.currentTime > 0 ? Duration(seconds: item.currentTime) : Duration.zero,
      ).then((_) => _load());
    } else {
      final detailId = seriesSlug ?? (item.animeId != null && item.animeId!.isNotEmpty ? item.animeId! : item.title);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AnimeDetailScreen(
            animeId: detailId,
            anime: AnimeModel(
              id: detailId,
              title: item.title,
              thumb: item.cover,
              episode: item.episode,
            ),
          ),
        ),
      ).then((_) => _load());
    }
  }

  Widget _buildNetflixTopShelf(bool isDark) {
    final list = _hypeAnime.isNotEmpty ? _hypeAnime : _topAnime;
    if (list.isEmpty) return const SizedBox.shrink();

    final top10 = list.take(10).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Top 10 Anime Populer',
          subtitle: 'Paling banyak ditonton minggu ini',
          seeAllLabel: 'Lihat Semua',
          onSeeAll: () => Navigator.push(
            context,
            CupertinoPageRoute(
              builder: (_) => const AnimeHyperScreen(),
            ),
          ),
        ),
        SizedBox(
          height: 204,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: top10.length,
            itemBuilder: (ctx, i) {
              final a = top10[i];
              final rank = i + 1;
              return _buildNetflixTopCard(a, rank, isDark);
            },
cacheExtent: 400,
),
        ),
      ],
    );
  }

  Widget _buildNetflixTopCard(AnimeModel a, int rank, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: PosterCard(
        title: a.title,
        imageUrl: a.thumb,
        badge: 'TOP #$rank',
        subtitle: a.views != null
            ? '${a.views} penonton'
            : (a.status ?? 'Populer'),
        onTap: () {
          HapticFeedback.selectionClick();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AnimeDetailScreen(
                animeId: a.id,
                anime: a,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMovieShelf(bool isDark) {
    if (_movieAnime.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Film & Anime Movie',
          subtitle: 'Koleksi layar lebar berkualitas tinggi',
          seeAllLabel: 'Lihat Semua',
          onSeeAll: () => Navigator.push(
            context,
            CupertinoPageRoute(
              builder: (_) => const AnimeSearchScreen(initialQuery: 'movie'),
            ),
          ),
        ),
        SizedBox(
          height: 220,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _movieAnime.length,
            itemBuilder: (ctx, i) {
              final a = _movieAnime[i];
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: AnimeCard(
                  anime: a,
                  badge: 'Movie',
                  subtitle: a.score != null && a.score!.isNotEmpty ? '★ ${a.score}' : (a.status ?? 'Movie'),
                ),
              );
            },
cacheExtent: 400,
),
        ),
      ],
    );
  }

  Widget _buildIosActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
    Color? iconColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Tooltip(
        message: tooltip,
        child: BouncyTap(
          scaleDown: 0.88,
          onTap: onTap,
          child: Container(
   width: 44,
   height: 44,
   decoration: BoxDecoration(
     color: isDark ? AppColors.darkSurfaceRaised : Colors.white,
     shape: BoxShape.circle,
     border: Border.all(
       color: isDark
           ? Colors.white.withValues(alpha: 0.14)
           : AppColors.ink.withValues(alpha: 0.08),
       width: 1.0,
     ),
     boxShadow: [
       BoxShadow(
         color: AppColors.ink.withValues(alpha: isDark ? 0.28 : 0.06),
         blurRadius: 10,
         offset: const Offset(0, 3),
       ),
     ],
   ),
   child: Center(
     child: Icon(
       icon,
                size: 22,
                color: iconColor ?? (isDark ? Colors.white : AppColors.ink
     ),
   ),
 ),
          ),
        ),
      ),
    );
  }

  Widget _buildCleanNavPill({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isDark,
  }) {
  // One compact, uniform pill for every quick action.
    return BubbleButton(
      label: label,
      icon: icon,
      onPressed: onTap,
      variant: BubbleButtonVariant.secondary,
      height: AppMetrics.controlHeight,
      fontSize: 14,
      expanded: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final featuredAnime = _carouselAnime.isNotEmpty
        ? _carouselAnime
        : (_todayAnime.isNotEmpty ? _todayAnime : _ongoing);
    final sliderItems = featuredAnime.take(8).map((a) {
      final isToday = _todayAnime.contains(a);
      final isCarousel = _carouselAnime.contains(a);
      final tag = isCarousel
          ? (a.status != null && a.status!.isNotEmpty ? a.status!.toUpperCase() : 'UNGGULAN')
          : (isToday
              ? (_todayDay.isNotEmpty ? 'TAYANG HARI INI • $_todayDay' : 'TAYANG HARI INI')
              : 'SEDANG TAYANG');

      Color tagAccent;
      final tagUpper = tag.toUpperCase();
      if (tagUpper.contains('SEDANG TAYANG') || tagUpper.contains('ONGOING')) {
        tagAccent = AppColors.primary; // Apple iOS vibrant emerald green
      } else if (tagUpper.contains('TAYANG HARI INI')) {
        tagAccent = AppColors.primary; // Apple iOS vibrant electric blue
      } else if (tagUpper.contains('UNGGULAN')) {
        tagAccent = AppColors.primary; // Apple iOS vivid gold
      } else {
        tagAccent = AppColors.primary;
      }

      String effectiveId = a.id;
      if (effectiveId.isEmpty || effectiveId == 'None') {
        if (a.url != null && a.url!.isNotEmpty) {
          final m = RegExp(r'series=([^&]+)').firstMatch(a.url!);
          if (m != null) effectiveId = m.group(1)!;
        }
      }
      if (effectiveId.isEmpty || effectiveId == 'None') {
        final match = _ongoing.firstWhere(
          (o) => o.title.toLowerCase().trim() == a.title.toLowerCase().trim(),
          orElse: () => _todayAnime.firstWhere(
            (t) => t.title.toLowerCase().trim() == a.title.toLowerCase().trim(),
            orElse: () => a,
          ),
        );
        if (match.id.isNotEmpty && match.id != 'None') {
          effectiveId = match.id;
        } else if (match.url != null && match.url!.isNotEmpty) {
          effectiveId = match.url!;
        }
      }

      return FeaturedContentItem(
        title: a.title,
        imageUrl: a.thumb,
        posterUrl: a.thumb,
        eyebrowTag: tag,
        subtitle: a.synopsis != null && a.synopsis!.isNotEmpty
            ? _tidySynopsis(a.synopsis!)
            : (a.episode != null ? '${AnimeModel.formatEpisode(a.episode)} • Sub Indo' : (a.status ?? 'Rilis Baru')),
        badge: a.score != null && a.score!.isNotEmpty ? '★ ${a.score}' : null,
        actionIcon: CupertinoIcons.play_fill,
        actionLabel: 'Watch',
        secondaryActionLabel: 'More',
        accentColor: tagAccent,
        onTap: () => Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => AnimeDetailScreen(animeId: effectiveId, anime: a),
          ),
        ),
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
              color: isDark ? AppColors.primary : AppColors.amberDeep,
              edgeOffset: 112,
              onRefresh: _load,
              child: CustomScrollView(
                controller: _scrollCtrl,
                scrollCacheExtent: const ScrollCacheExtent.pixels(350.0),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
         // Telegram-style Floating Bubble Top Bar (Matches ComicHomeScreen)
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
                              : AppColors.ink.withValues(alpha: 0.08),
                          width: 1.0,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Anime',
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
                      const UniversalNotificationButton(),
                      _buildIosActionButton(
                        icon: CupertinoIcons.search,
                        tooltip: 'Cari Anime',
                        onTap: () => Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) => const AnimeSearchScreen(),
                          ),
                        ),
                      ),
                      _buildIosActionButton(
                        icon: CupertinoIcons.calendar,
                        tooltip: 'Jadwal Hari Ini',
                        onTap: () => Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) => const AnimeScheduleScreen(),
                          ),
                        ),
                      ),
                      ListenableBuilder(
                        listenable: AdultContentService.instance,
                        builder: (context, _) {
                          if (!AdultContentService.instance.is18Unlocked) {
                            return const SizedBox.shrink();
                          }
                          return _buildIosActionButton(
                            icon: CupertinoIcons.film_fill,
                            tooltip: 'Javtiful (JAV)',
                            iconColor: AppColors.primary,
                            onTap: () => Navigator.push(
                              context,
                              CupertinoPageRoute(
                                builder: (_) => const JavHomeScreen(),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),

         // Featured Today Anime Hero Slider
                  SliverToBoxAdapter(
                    child: FeaturedContentSlider(
                      items: sliderItems,
                      isLoading: _loading,
                    ),
                  ),

       // Quick Nav Discovery Bar — 2 kolom, ukuran seragam.
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildCleanNavPill(
                              icon: CupertinoIcons.flame_fill,
                              label: 'Top Hype',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AnimeHyperScreen(),
                                ),
                              ),
                              isDark: isDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _buildCleanNavPill(
                              icon: CupertinoIcons.sparkles,
                              label: 'Baru Tayang',
                              onTap: () => Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (_) => const AnimeNewReleasesScreen(),
                                ),
                              ),
                              isDark: isDark,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildCleanNavPill(
                              icon: CupertinoIcons.calendar,
                              label: 'Jadwal Rilis',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AnimeScheduleScreen(),
                                ),
                              ),
                              isDark: isDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _buildCleanNavPill(
                              icon: CupertinoIcons.square_grid_2x2,
                              label: 'Genre',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const UnifiedGenreScreen(
                                    initialType: GenreType.anime,
                                  ),
                                ),
                              ),
                              isDark: isDark,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildCleanNavPill(
                              icon: CupertinoIcons.textformat_abc,
                              label: 'Daftar A-Z',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AnimeListScreen(),
                                ),
                              ),
                              isDark: isDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

       // Pemberitahuan / Announcement Banner (Push Alert jika ada)
              const SliverToBoxAdapter(
                child: AnnouncementBanner(),
              ),

       // Daily XP Claim & 7-Day Streak Banner
              const SliverToBoxAdapter(
                child: DailyXpStreakBanner(),
              ),

       // Lanjut Nonton (Continue Watching Tray with real % progress)
              if (_continueWatching.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SectionHeader(
                    title: 'Lanjut Nonton',
                    subtitle: 'Lanjutkan episode terakhir yang kamu tonton',
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 125,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: _continueWatching.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final item = _continueWatching[index];
                        final progressVal = (item.progress / 100.0).clamp(0.0, 1.0);
                        return BouncyTap(
                          scaleDown: 0.94,
                          onTap: () => _resumeWatching(item),
                          child: GlassContainer(
                            width: 220,
                            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                            blur: 10,
                            clipBehavior: Clip.antiAlias,
                            border: Border.all(
                              color: isDark ? const Color(0x33FFFFFF) : const Color(0x66FFFFFF),
                              width: 0.8,
                            ),
                            child: Stack(
                              children: [
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 85,
                                      height: 125,
                                      child: item.cover != null && item.cover!.isNotEmpty
                                          ? AppNetworkImage(
                                              url: item.cover!,
                                              fit: BoxFit.cover,
                                              borderRadius: 0,
                                              memCacheWidth: 170,
                                              memCacheHeight: 250,
                                            )
                                          : Container(
                                              color: AppColors.darkCard,
                                              child: const Icon(CupertinoIcons.play_fill, color: Colors.white54),
                                            ),
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              item.title,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: isDark ? AppColors.iosTextPrimaryDark : AppColors.iosTextPrimaryLight,
                                                height: 1.2,
                                              ),
                                            ),
                                            const SizedBox(height: 5),
                                            if (item.episode != null && item.episode!.isNotEmpty)
                                              Text(
                                                item.episode!,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: isDark ? Colors.white : AppColors.ink,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                Text(
                                                  item.currentTime > 0
                                                      ? '${AnimeWatchProgressService.formatDuration(item.currentTime)}${item.progress > 0 ? ' • ${item.progress.toStringAsFixed(0)}%' : ''}'
                                                      : (item.progress > 0 ? '${item.progress.toStringAsFixed(0)}%' : 'Lanjut'),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: isDark ? Colors.white60 : AppColors.ink54,
                                                  ),
                                                ),
                                                const Spacer(),
                                                Icon(
                                                  CupertinoIcons.play_circle_fill,
                                                  size: 20,
                                                  color: isDark ? Colors.white : AppColors.ink,
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: LinearProgressIndicator(
                                    value: progressVal,
                                    minHeight: 3.5,
                                    backgroundColor: Colors.white12,
                                    valueColor: AlwaysStoppedAnimation<Color>(isDark ? Colors.white : AppColors.ink),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],

       // Quick Genre Discovery (iOS HIG Horizontal Pills)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Jelajahi Genre',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                                color: isDark
                                    ? AppColors.iosTextPrimaryDark
                                    : AppColors.iosTextPrimaryLight,
                              ),
                            ),
                          ),
                          BubbleButton(
                            label: 'Lihat Semua',
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const UnifiedGenreScreen(initialType: GenreType.anime),
                              ),
                            ),
                            variant: BubbleButtonVariant.secondary,
                            height: 36,
                            fontSize: 13,
                            trailingIcon: CupertinoIcons.chevron_right,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 44,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _popularAnimeGenres.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                          itemBuilder: (context, i) {
                            final g = _popularAnimeGenres[i];
                            return BouncyTap(
                              scaleDown: 0.92,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => GenreDetailScreen(
                                    genre: GenreModel(slug: g['slug']!, name: g['name']!),
                                    isAnime: true,
                                  ),
                                ),
                              ),
                              child: GlassContainer(
                                borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                blur: 10,
                                child: Center(
                                  child: Text(
                                    g['name']!,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.2,
                                      color: isDark
                                          ? AppColors.iosTextPrimaryDark
                                          : AppColors.iosTextPrimaryLight,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),

       // A-Z Anime Directory Quick Card (iOS Inset Grouped Cell)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                  child: GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AnimeListScreen(),
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.iosCardDark : AppColors.iosCardLight,
                        borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                        border: Border.all(
                          color: isDark ? AppColors.iosHairlineDark : AppColors.iosHairlineLight,
                          width: 0.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.ink.withValues(alpha: isDark ? 0.25 : 0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                            ),
                            child: Icon(
                              CupertinoIcons.textformat_abc,
                              color: isDark ? Colors.white : AppColors.ink,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Daftar Anime A-Z',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.3,
                                    color: isDark
                                        ? AppColors.iosTextPrimaryDark
                                        : AppColors.iosTextPrimaryLight,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Jelajahi seluruh katalog anime berdasarkan alfabet',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? AppColors.iosTextSecondaryDark
                                        : AppColors.iosTextSecondaryLight,
                                    letterSpacing: -0.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            CupertinoIcons.chevron_right,
                            size: 14,
                            color: isDark
                                ? AppColors.iosTextTertiaryDark
                                : AppColors.iosTextTertiaryLight,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),



              if (_loading) ...[
                const SliverToBoxAdapter(
                  child: SectionHeader(
                    title: 'Tayang Hari Ini',
                    subtitle: 'Memuat jadwal anime hari ini...',
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 220,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: 5,
                      itemBuilder: (c, i) => const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: AnimeCardSkeleton(),
                      ),
cacheExtent: 400,
),
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SectionHeader(
                    title: 'Sedang Tayang',
                    subtitle: 'Memuat episode ongoing...',
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 220,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: 5,
                      itemBuilder: (c, i) => const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: AnimeCardSkeleton(),
                      ),
cacheExtent: 400,
),
                  ),
                ),
              ] else if (_error != null) ...[
                SliverToBoxAdapter(
                  child: ErrorState(message: _error!, onRetry: _load),
                ),
              ] else ...[
        // 1. Tayang Hari Ini (GET /ylnime/schedule/today)
        // 1. Rilis Terbaru (New Releases)
                if (_newReleases.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Baru Diupload',
                          subtitle: 'Episode & anime paling gres yang baru masuk',
                          onSeeAll: () {
                            HapticFeedback.lightImpact();
                            Navigator.push(
                              context,
                              CupertinoPageRoute(
                                builder: (_) => const AnimeNewReleasesScreen(),
                              ),
                            );
                          },
                        ),
                        SizedBox(
                          height: 220,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            addAutomaticKeepAlives: false,
                            addRepaintBoundaries: true,
                            itemCount: _newReleases.length,
                            itemBuilder: (ctx, i) {
                              final a = _newReleases[i];
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: AnimeCard(
                                  anime: a,
                                  badge: a.episode != null ? AnimeModel.formatEpisode(a.episode) : 'Baru',
                                  subtitle: a.status ?? 'Rilis Baru',
                                ),
                              );
                            },
cacheExtent: 400,
),
                        ),
                      ],
                    ),
                  ),


        // 2. Top 20 Anime TerHype (Trending / Most Viewed)
                if (_hypeAnime.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _buildNetflixTopShelf(isDark),
                  )
                else if (_topAnime.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(
                          title: 'Top Anime Populer',
                          subtitle: 'Paling banyak ditonton',
                        ),
                        SizedBox(
                          height: 220,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            addAutomaticKeepAlives: false,
                            addRepaintBoundaries: true,
                            itemCount: _topAnime.length,
                            itemBuilder: (ctx, i) {
                              final a = _topAnime[i];
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: AnimeCard(
                                  anime: a,
                                  badge: '#${i + 1}',
                                  subtitle: a.score != null ? 'Skor: ${a.score}' : (a.status ?? 'Populer'),
                                ),
                              );
                            },
cacheExtent: 400,
),
                        ),
                      ],
                    ),
                  ),

        // 3. Tayang Hari Ini (GET /ylnime/schedule/today)
                if (_todayAnime.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: _todayDay.isNotEmpty
                              ? 'Tayang Hari Ini ($_todayDay)'
                              : 'Tayang Hari Ini',
                          subtitle: 'Jadwal rilis episode baru hari ini',
                          seeAllLabel: 'Lihat Jadwal',
                          onSeeAll: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AnimeScheduleScreen(),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 220,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            addAutomaticKeepAlives: false,
                            addRepaintBoundaries: true,
                            itemCount: _todayAnime.length,
                            itemBuilder: (ctx, i) {
                              final a = _todayAnime[i];
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: AnimeCard(
                                  anime: a,
                                  badge: _todayDay.isNotEmpty ? _todayDay : 'Hari Ini',
                                  subtitle: a.episode != null ? AnimeModel.formatEpisode(a.episode) : 'Hari Ini',
                                ),
                              );
                            },
cacheExtent: 400,
),
                        ),
                      ],
                    ),
                  ),

        // 4. Sedang Tayang (Ongoing)
                if (_ongoing.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionHeader(
                          title: 'Sedang Tayang',
                          subtitle: 'Update anime ongoing terbaru',
                        ),
                        SizedBox(
                          height: 220,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            addAutomaticKeepAlives: false,
                            addRepaintBoundaries: true,
                            itemCount: _ongoing.length,
                            itemBuilder: (ctx, i) {
                              final a = _ongoing[i];
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: AnimeCard(
                                  anime: a,
                                  badge: a.episode != null ? AnimeModel.formatEpisode(a.episode) : 'Ongoing',
                                  subtitle: a.status ?? 'Ongoing',
                                ),
                              );
                            },
cacheExtent: 400,
),
                        ),
                      ],
                    ),
                  ),

        // Film & Anime Movie (SEBELUM Anime Tamat)
                if (_movieAnime.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _buildMovieShelf(isDark),
                  ),

        // 5. Anime Tamat (GET /ylnime/completed)
                if (_completed.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Anime Tamat',
                          subtitle: 'Enak buat maraton tanpa nunggu episode',
                          seeAllLabel: 'Lihat Semua',
                          onSeeAll: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AnimeCompletedScreen(),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 220,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            addAutomaticKeepAlives: false,
                            addRepaintBoundaries: true,
                            itemCount: _completed.length,
                            itemBuilder: (ctx, i) {
                              final a = _completed[i];
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: AnimeCard(
                                  anime: a,
                                  badge: 'Tamat',
                                  subtitle: a.status ?? 'Tamat',
                                ),
                              );
                            },
cacheExtent: 400,
),
                        ),
                      ],
                    ),
                  ),

                if (_allAnime.isNotEmpty) ...[
                  const SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Semua Anime',
                          subtitle: 'Daftar rilis terbaru',
                        ),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid(
                      gridDelegate:
                          SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: Responsive.gridColumns(context),
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        childAspectRatio: 0.7,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (ctx, i) {
                          final a = _allAnime[i];
                          return AnimeCard(
                            anime: a,
                            width: double.infinity,
                          );
                        },
                        childCount: _allAnime.length,
                      ),
                    ),
                  ),
                ],
              ],

              const SliverToBoxAdapter(
                child: AdBannerWidget(
                  margin: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),

              SliverToBoxAdapter(child: SizedBox(height: Responsive.bottomNavPadding(context))),
            ],
          ),
        ),
      ),
    ),
  ),
);
  }
}

/// Compact anime card matching ComicCard
class AnimeCard extends StatelessWidget {
  const AnimeCard({
    super.key,
    required this.anime,
    this.subtitle,
    this.badge,
    this.width = 140,
  });

  final AnimeModel anime;
  final String? subtitle;
  final String? badge;
  final double width;

  @override
  Widget build(BuildContext context) {
    final epText = AnimeModel.formatEpisode(anime.episode);
    final effectiveBadge = badge != null
        ? AnimeModel.formatEpisode(badge)
        : (anime.score != null && anime.score!.isNotEmpty
            ? '★ ${anime.score}'
            : (epText.isNotEmpty ? epText : null));

    String? effectiveSubtitle = subtitle != null ? AnimeModel.formatEpisode(subtitle) : null;
    if (effectiveSubtitle == null) {
      if (effectiveBadge == epText && epText.isNotEmpty) {
        effectiveSubtitle = (anime.status != null && anime.status!.isNotEmpty)
            ? anime.status
            : (anime.type != null && anime.type!.isNotEmpty ? anime.type : 'Sub Indo');
      } else if (epText.isNotEmpty) {
        effectiveSubtitle = epText;
      } else {
        effectiveSubtitle = anime.status;
      }
    } else if (effectiveBadge != null && effectiveBadge == effectiveSubtitle) {
      effectiveSubtitle = (anime.status != null && anime.status!.isNotEmpty)
          ? anime.status
          : 'Sub Indo';
    }

    return PosterCard(
      title: anime.title,
      imageUrl: anime.thumb,
      subtitle: effectiveSubtitle,
      badge: effectiveBadge,
      width: width,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AnimeDetailScreen(animeId: anime.id, anime: anime),
        ),
      ),
    );
  }
}

