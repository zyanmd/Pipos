/// Model data Hentai (18+).
/// Semua field dipetakan dari respons live backend `/api/yurinime/*`
/// (envelope `{success, status, source, data}`), tanpa katalog statis.
library;

String _s(dynamic v) => v?.toString() ?? '';
int _i(dynamic v) {
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? 0;
}

double _d(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0;
}

/// Bersihkan judul episode arsip yang mengandung tag `<img .../>`.
String _stripHtml(String raw) {
  if (!raw.contains('<')) return raw;
  return raw
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#039;', "'")
      .replaceAll('&nbsp;', ' ')
      .trim();
}

/// Satu kartu series/episode (home, search, genre, list, rekomendasi).
class YurinimeCard {
  final String id;
  final String slug;
  final String title;
  final String episodeTitle;
  final String url;
  final String seriesUrl;
  final String poster;
  final String status;
  final String type;
  final String episodeLabel;
  final String sub;
  final bool uncensored;
  final double rating;
  final String altTitle;
  final String synopsis;
  final List<YurinimeGenre> genres;
  final String episodeCount;

  const YurinimeCard({
    this.id = '',
    this.slug = '',
    this.title = '',
    this.episodeTitle = '',
    this.url = '',
    this.seriesUrl = '',
    this.poster = '',
    this.status = '',
    this.type = '',
    this.episodeLabel = '',
    this.sub = '',
    this.uncensored = false,
    this.rating = 0,
    this.altTitle = '',
    this.synopsis = '',
    this.genres = const [],
    this.episodeCount = '',
  });

  /// Slug series untuk navigasi ke detail. Kartu home memakai `id` sebagai
  /// slug series; kartu arsip season memakai `slug` (bisa kosong → pakai id).
  String get seriesSlug => slug.isNotEmpty ? slug : id;

  String get displayTitle => title.isNotEmpty ? title : episodeTitle;

  factory YurinimeCard.fromJson(Map<String, dynamic> json) {
    final genresRaw = json['genres'];
    return YurinimeCard(
      id: _s(json['id']),
      slug: _s(json['slug']),
      title: _s(json['title']),
      episodeTitle: _stripHtml(_s(json['episode_title'])),
      url: _s(json['url']),
      seriesUrl: _s(json['series_url']),
      poster: _s(json['poster']),
      status: _s(json['status']),
      type: _s(json['type']),
      episodeLabel: _s(json['episode_label']),
      sub: _s(json['sub']),
      uncensored: json['uncensored'] == true,
      rating: _d(json['rating']),
      altTitle: _s(json['alt_title']),
      synopsis: _s(json['synopsis']),
      genres: genresRaw is List
          ? genresRaw
                .whereType<Map<String, dynamic>>()
                .map(YurinimeGenre.fromJson)
                .toList()
          : const [],
      episodeCount: _s(json['episode_count']),
    );
  }
}

class YurinimeGenre {
  final String name;
  final String slug;

  const YurinimeGenre({this.name = '', this.slug = ''});

  factory YurinimeGenre.fromJson(Map<String, dynamic> json) => YurinimeGenre(
    name: _s(json['name']),
    slug: _s(json['slug']),
  );
}

class YurinimeEpisode {
  final int number;
  final String title;
  final String url;
  final String episodeKey;
  final String sub;
  final String date;

  const YurinimeEpisode({
    this.number = 0,
    this.title = '',
    this.url = '',
    this.episodeKey = '',
    this.sub = '',
    this.date = '',
  });

  factory YurinimeEpisode.fromJson(Map<String, dynamic> json) =>
      YurinimeEpisode(
        number: _i(json['number']),
        title: _stripHtml(_s(json['title'])),
        url: _s(json['url']),
        episodeKey: _s(json['episode_key']),
        sub: _s(json['sub']),
        date: _s(json['date']),
      );

  /// Item batch (satu file berisi banyak episode) dikenali dari judul
  /// yang mengandung kata "Batch" — BUKAN dari nomor 0, supaya episode
  /// nomor 0 asli (bila ada) tidak ikut keliru.
  bool get isBatch => title.toLowerCase().contains('batch');

  /// Label nomor episode untuk chip/kotak/judul: "Batch" untuk item
  /// batch, nomor untuk yang lain (parser nomor batch menghasilkan 0,
  /// jadi tanpa ini tampil "0").
  String get numberLabel => isBatch ? 'Batch' : '$number';
}

class YurinimeSeriesInfo {
  final String title;
  final String altTitle;
  final double rating;
  final String status;
  final String studio;
  final String studioSlug;
  final String releasedYear;
  final String season;
  final String seasonSlug;
  final String country;
  final String countrySlug;
  final String type;
  final String fansub;
  final String censor;
  final String casts;
  final String releasedDate;
  final String updatedDate;

  const YurinimeSeriesInfo({
    this.title = '',
    this.altTitle = '',
    this.rating = 0,
    this.status = '',
    this.studio = '',
    this.studioSlug = '',
    this.releasedYear = '',
    this.season = '',
    this.seasonSlug = '',
    this.country = '',
    this.countrySlug = '',
    this.type = '',
    this.fansub = '',
    this.censor = '',
    this.casts = '',
    this.releasedDate = '',
    this.updatedDate = '',
  });

  factory YurinimeSeriesInfo.fromJson(Map<String, dynamic> json) =>
      YurinimeSeriesInfo(
        title: _s(json['title']),
        altTitle: _s(json['alt_title']),
        rating: _d(json['rating']),
        status: _s(json['status']),
        studio: _s(json['studio']),
        studioSlug: _s(json['studio_slug']),
        releasedYear: _s(json['released_year']),
        season: _s(json['season']),
        seasonSlug: _s(json['season_slug']),
        country: _s(json['country']),
        countrySlug: _s(json['country_slug']),
        type: _s(json['type']),
        fansub: _s(json['fansub']),
        censor: _s(json['censor']),
        casts: _s(json['casts']),
        releasedDate: _s(json['released_date']),
        updatedDate: _s(json['updated_date']),
      );
}

class YurinimeSeriesDetail {
  final String slug;
  final String title;
  final String altTitle;
  final String poster;
  final int followers;
  final double rating;
  final YurinimeSeriesInfo info;
  final List<YurinimeGenre> genres;
  final String synopsis;
  final List<YurinimeEpisode> episodes;
  final int episodeCount;
  final List<YurinimeCard> recommendations;
  final String url;

  const YurinimeSeriesDetail({
    this.slug = '',
    this.title = '',
    this.altTitle = '',
    this.poster = '',
    this.followers = 0,
    this.rating = 0,
    this.info = const YurinimeSeriesInfo(),
    this.genres = const [],
    this.synopsis = '',
    this.episodes = const [],
    this.episodeCount = 0,
    this.recommendations = const [],
    this.url = '',
  });

  factory YurinimeSeriesDetail.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(
      dynamic raw,
      T Function(Map<String, dynamic>) parse,
    ) {
      if (raw is! List) return <T>[];
      return raw.whereType<Map<String, dynamic>>().map(parse).toList();
    }

    return YurinimeSeriesDetail(
      slug: _s(json['slug']),
      title: _s(json['title']),
      altTitle: _s(json['alt_title']),
      poster: _s(json['poster']),
      followers: _i(json['followers']),
      rating: _d(json['rating']),
      info: json['info'] is Map<String, dynamic>
          ? YurinimeSeriesInfo.fromJson(json['info'] as Map<String, dynamic>)
          : const YurinimeSeriesInfo(),
      genres: parseList<YurinimeGenre>(json['genres'], YurinimeGenre.fromJson),
      synopsis: _s(json['synopsis']),
      episodes: parseList<YurinimeEpisode>(json['episodes'], YurinimeEpisode.fromJson),
      episodeCount: _i(json['episode_count']),
      recommendations: parseList<YurinimeCard>(
        json['recommendations'],
        YurinimeCard.fromJson,
      ),
      url: _s(json['url']),
    );
  }
}

class YurinimeDownloadLink {
  final String provider;
  final String url;

  const YurinimeDownloadLink({this.provider = '', this.url = ''});

  factory YurinimeDownloadLink.fromJson(Map<String, dynamic> json) =>
      YurinimeDownloadLink(
        provider: _s(json['provider']),
        url: _s(json['url']),
      );
}

class YurinimeDownloadQuality {
  final String quality;
  final List<YurinimeDownloadLink> links;

  const YurinimeDownloadQuality({this.quality = '', this.links = const []});

  factory YurinimeDownloadQuality.fromJson(Map<String, dynamic> json) {
    final raw = json['links'];
    return YurinimeDownloadQuality(
      quality: _s(json['quality']),
      links: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(YurinimeDownloadLink.fromJson)
                .toList()
          : const [],
    );
  }
}

class YurinimeServer {
  final String name;
  final String embedUrl;

  const YurinimeServer({this.name = '', this.embedUrl = ''});

  factory YurinimeServer.fromJson(Map<String, dynamic> json) =>
      YurinimeServer(
        name: _s(json['name']),
        embedUrl: _s(json['embed_url']),
      );
}

class YurinimeEpisodeDetail {
  final String slug;
  final String title;
  final String type;
  final String sub;
  final String releasedDate;
  final String seriesTitle;
  final String seriesSlug;
  final String seriesUrl;
  final String adultWarning;
  final String embedUrl;
  final List<YurinimeServer> servers;
  final String prevUrl;
  final String nextUrl;
  final List<YurinimeEpisode> episodeList;
  final List<YurinimeDownloadQuality> downloads;
  final List<YurinimeGenre> genres;
  final String synopsis;
  final String poster;
  final List<YurinimeCard> recommendations;
  final String url;

  const YurinimeEpisodeDetail({
    this.slug = '',
    this.title = '',
    this.type = '',
    this.sub = '',
    this.releasedDate = '',
    this.seriesTitle = '',
    this.seriesSlug = '',
    this.seriesUrl = '',
    this.adultWarning = '',
    this.embedUrl = '',
    this.servers = const [],
    this.prevUrl = '',
    this.nextUrl = '',
    this.episodeList = const [],
    this.downloads = const [],
    this.genres = const [],
    this.synopsis = '',
    this.poster = '',
    this.recommendations = const [],
    this.url = '',
  });

  factory YurinimeEpisodeDetail.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(dynamic raw, T Function(Map<String, dynamic>) parse) {
      if (raw is! List) return <T>[];
      return raw.whereType<Map<String, dynamic>>().map(parse).toList();
    }

    // `series_info` di episode bisa berisi info series (poster/genre/dll).
    final seriesInfo = json['series_info'];
    final infoGenres = seriesInfo is Map<String, dynamic>
        ? seriesInfo['genres']
        : null;
    final infoPoster = seriesInfo is Map<String, dynamic>
        ? _s(seriesInfo['poster'])
        : '';

    return YurinimeEpisodeDetail(
      slug: _s(json['slug']),
      title: _s(json['title']),
      type: _s(json['type']),
      sub: _s(json['sub']),
      releasedDate: _s(json['released_date']),
      seriesTitle: _s(json['series_title']),
      seriesSlug: _s(json['series_slug']),
      seriesUrl: _s(json['series_url']),
      adultWarning: _s(json['adult_warning']),
      embedUrl: _s(json['embed_url']),
      servers: parseList<YurinimeServer>(json['servers'], YurinimeServer.fromJson),
      prevUrl: _s(json['prev_url']),
      nextUrl: _s(json['next_url']),
      episodeList: parseList<YurinimeEpisode>(
        json['episode_list'],
        YurinimeEpisode.fromJson,
      ),
      downloads: parseList<YurinimeDownloadQuality>(
        json['downloads'],
        YurinimeDownloadQuality.fromJson,
      ),
      genres: parseList<YurinimeGenre>(json['genres'] ?? infoGenres, YurinimeGenre.fromJson),
      synopsis: _s(json['synopsis']),
      poster: _s(json['poster']).isNotEmpty ? _s(json['poster']) : infoPoster,
      recommendations: parseList<YurinimeCard>(
        json['recommendations'],
        YurinimeCard.fromJson,
      ),
      url: _s(json['url']),
    );
  }
}

/// Satu kualitas stream MP4 langsung dari endpoint streams.
class YurinimeStream {
  final String label;
  final String quality;
  final int size;
  final int resId;
  final String url;
  final String proxyUrl;
  final String type;

  const YurinimeStream({
    this.label = '',
    this.quality = '',
    this.size = 0,
    this.resId = 0,
    this.url = '',
    this.proxyUrl = '',
    this.type = '',
  });

  String get displayQuality => quality.isNotEmpty ? quality : label;

  /// URL lewat server aplikasi (utama). `proxy_url` backend berbentuk
  /// `/api/yurinime/stream-proxy?url=...` (relatif terhadap base URL).
  String get proxyAbsoluteUrl => proxyUrl.isEmpty ? '' : proxyUrl;

  factory YurinimeStream.fromJson(Map<String, dynamic> json) =>
      YurinimeStream(
        label: _s(json['label']),
        quality: _s(json['quality']),
        size: _i(json['size']),
        resId: _i(json['res_id']),
        url: _s(json['url']),
        proxyUrl: _s(json['proxy_url']),
        type: _s(json['type']),
      );
}

/// Satu entri taksonomi (genre / season / producer / studio / country).
class YurinimeTaxonomyItem {
  final String name;
  final String slug;
  final int count;

  const YurinimeTaxonomyItem({
    this.name = '',
    this.slug = '',
    this.count = 0,
  });

  factory YurinimeTaxonomyItem.fromJson(Map<String, dynamic> json) =>
      YurinimeTaxonomyItem(
        name: _s(json['name']),
        slug: _s(json['slug']),
        count: _i(json['count']),
      );
}

/// Satu opsi filter dari `/api/yurinime/filters`.
class YurinimeFilterOption {
  final String value;
  final String label;

  const YurinimeFilterOption({this.value = '', this.label = ''});

  factory YurinimeFilterOption.fromJson(Map<String, dynamic> json) =>
      YurinimeFilterOption(
        value: _s(json['value']),
        label: _s(json['label']),
      );
}

class YurinimeFilters {
  final List<YurinimeFilterOption> genres;
  final List<YurinimeFilterOption> seasons;
  final List<YurinimeFilterOption> studios;
  final List<String> statuses;
  final List<String> types;
  final List<String> orders;

  const YurinimeFilters({
    this.genres = const [],
    this.seasons = const [],
    this.studios = const [],
    this.statuses = const [],
    this.types = const [],
    this.orders = const [],
  });

  static List<YurinimeFilterOption> _opts(dynamic raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map<String, dynamic>>().map(
      (e) {
        // statuses/types/orders backend berupa string polos.
        if (e.containsKey('value') || e.containsKey('label')) {
          return YurinimeFilterOption.fromJson(e);
        }
        return const YurinimeFilterOption();
      },
    ).where((o) => o.value.isNotEmpty || o.label.isNotEmpty).toList();
  }

  static List<String> _strs(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map((e) {
      if (e is String) return e;
      if (e is Map<String, dynamic>) {
        return _s(e['label']).isNotEmpty ? _s(e['label']) : _s(e['value']);
      }
      return '';
    }).where((s) => s.isNotEmpty).toList();
  }

  factory YurinimeFilters.fromJson(Map<String, dynamic> json) {
    // statuses/types/orders bisa berupa list string ATAU list {value,label}.
    List<String> asStrings(dynamic raw) {
      if (raw is! List) return const [];
      if (raw.isEmpty) return const [];
      if (raw.first is Map) {
        return _opts(raw)
            .map((o) => o.value.isNotEmpty ? o.value : o.label)
            .toList();
      }
      return _strs(raw);
    }

    return YurinimeFilters(
      genres: _opts(json['genres']),
      seasons: _opts(json['seasons']),
      studios: _opts(json['studios']),
      statuses: asStrings(json['statuses']),
      types: asStrings(json['types']),
      orders: asStrings(json['orders']),
    );
  }
}

/// Satu grup huruf A-Z dari `/api/yurinime/list` tanpa filter.
class YurinimeLetterGroup {
  final String letter;
  final List<YurinimeCard> items;

  const YurinimeLetterGroup({this.letter = '', this.items = const []});

  factory YurinimeLetterGroup.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    return YurinimeLetterGroup(
      letter: _s(json['letter']),
      items: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(YurinimeCard.fromJson)
                .toList()
          : const [],
    );
  }
}
