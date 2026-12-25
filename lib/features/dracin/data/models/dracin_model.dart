/// Models for the Nartodrama (Dracin / short drama) API.
/// All endpoints return `{ "data": {...}, "success": true }`.

String _str(dynamic v) => v is String ? v : (v == null ? '' : v.toString());
int _int(dynamic v) => v is num ? v.toInt() : int.tryParse(_str(v)) ?? 0;
bool _bool(dynamic v) => v == true || _str(v) == 'true';
List<String> _strList(dynamic v) => v is List
    ? v.map((e) => _str(e)).where((e) => e.isNotEmpty).toList()
    : const [];

String _prettyTitle(String raw) {
  var s = raw.trim();
  if (s.startsWith('&quot;') || s.startsWith('"')) {
    s = s.replaceFirst(RegExp(r'^&quot;|^"'), '');
  }
  if (s.endsWith('&quot;') || s.endsWith('"')) {
    s = s.replaceFirst(RegExp(r'&quot;$|"$'), '');
  }
  return s.replaceAll('&quot;', '"').replaceAll('&#039;', "'").trim();
}

/// A drama card: from home sections/catalog or search results.
class DracinCardModel {
  final String slug;
  final String title;
  final String url;
  final String poster;
  final String provider;
  final String bookId;
  final List<String> genres;
  final int episodeCount;

  const DracinCardModel({
    required this.slug,
    required this.title,
    this.url = '',
    this.poster = '',
    this.provider = '',
    this.bookId = '',
    this.genres = const [],
    this.episodeCount = 0,
  });

  factory DracinCardModel.fromJson(Map<String, dynamic> j) {
    final tags = _strList(j['tags']);
    return DracinCardModel(
      slug: _str(j['slug']),
      title: _prettyTitle(_str(j['title'])),
      url: _str(j['url']),
      poster: _str(j['poster']),
      provider: _str(j['provider']),
      bookId: _str(j['book_id']),
      genres: tags.isNotEmpty ? tags : _strList(j['genres']),
      episodeCount: _int(j['episode_count']),
    );
  }

  String get displayTitle => title.isEmpty ? slug.replaceAll('-', ' ') : title;
}

/// Hero banner item on the home screen.
class DracinHeroModel {
  final String slug;
  final String title;
  final String url;
  final String poster;
  final String description;
  final List<String> facts;
  final String provider;
  final String bookId;

  const DracinHeroModel({
    required this.slug,
    required this.title,
    this.url = '',
    this.poster = '',
    this.description = '',
    this.facts = const [],
    this.provider = '',
    this.bookId = '',
  });

  factory DracinHeroModel.fromJson(Map<String, dynamic> j) {
    return DracinHeroModel(
      slug: _str(j['slug']),
      title: _prettyTitle(_str(j['title'])),
      url: _str(j['url']),
      poster: _str(j['poster']),
      description: _str(j['description']),
      facts: _strList(j['facts']),
      provider: _str(j['provider']),
      bookId: _str(j['book_id']),
    );
  }

  String get displayTitle => title.isEmpty ? slug.replaceAll('-', ' ') : title;
}

/// One horizontal rail on the home screen (e.g. "Hot", "New", "Romance").
class DracinSectionModel {
  final String tabKey;
  final String title;
  final List<DracinCardModel> items;

  const DracinSectionModel({
    required this.tabKey,
    required this.title,
    this.items = const [],
  });

  factory DracinSectionModel.fromJson(Map<String, dynamic> j) {
    final rawItems = j['items'];
    return DracinSectionModel(
      tabKey: _str(j['tab_key']),
      title: _prettyTitle(_str(j['title'])),
      items: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map(
                  (e) => DracinCardModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

/// Full home payload: hero banners, rails and the full catalog.
class DracinHomeModel {
  final List<DracinHeroModel> hero;
  final List<DracinSectionModel> sections;
  final List<DracinCardModel> catalog;

  const DracinHomeModel({
    this.hero = const [],
    this.sections = const [],
    this.catalog = const [],
  });

  factory DracinHomeModel.fromJson(Map<String, dynamic> j) {
    List<T> parse<T>(
            dynamic raw, T Function(Map<String, dynamic>) f) =>
        raw is List
            ? raw
                .whereType<Map>()
                .map((e) => f(Map<String, dynamic>.from(e)))
                .toList()
            : <T>[];
    return DracinHomeModel(
      hero: parse(j['hero'], DracinHeroModel.fromJson),
      sections: parse(j['sections'], DracinSectionModel.fromJson),
      catalog: parse(j['catalog'], DracinCardModel.fromJson),
    );
  }
}

/// A stream provider option (e.g. AnyReel, CubeTV).
class DracinProviderModel {
  final String key;
  final String name;
  final String initials;
  final bool isDefault;

  const DracinProviderModel({
    required this.key,
    required this.name,
    this.initials = '',
    this.isDefault = false,
  });

  factory DracinProviderModel.fromJson(Map<String, dynamic> j) {
    return DracinProviderModel(
      key: _str(j['key']),
      name: _str(j['name']),
      initials: _str(j['initials']),
      isDefault: _bool(j['is_default']),
    );
  }
}

class DracinEpisodeRefModel {
  final int episode;
  final String label;
  final String url;

  const DracinEpisodeRefModel({
    required this.episode,
    this.label = '',
    this.url = '',
  });

  factory DracinEpisodeRefModel.fromJson(Map<String, dynamic> j) {
    return DracinEpisodeRefModel(
      episode: _int(j['episode']),
      label: _str(j['label']),
      url: _str(j['url']),
    );
  }

  String get displayLabel => label.isNotEmpty ? label : 'EP $episode';
}

class DracinRelatedModel {
  final String title;
  final String url;
  final String poster;

  const DracinRelatedModel(
      {required this.title, this.url = '', this.poster = ''});

  factory DracinRelatedModel.fromJson(Map<String, dynamic> j) {
    return DracinRelatedModel(
      title: _prettyTitle(_str(j['title'])),
      url: _str(j['url']),
      poster: _str(j['poster']),
    );
  }

  /// Derives the detail slug from a watch URL: /detail/watch/<slug>[/ep]
  String get slug {
    final m = RegExp(r'/detail/watch/([^/?#]+)').firstMatch(url);
    return m?.group(1) ?? '';
  }
}

class DracinDetailModel {
  final String slug;
  final String provider;
  final String bookId;
  final String movieId;
  final String title;
  final String poster;
  final int episodeCount;
  final String description;
  final List<String> tags;
  final List<DracinEpisodeRefModel> episodes;
  final List<DracinRelatedModel> related;

  const DracinDetailModel({
    required this.slug,
    this.provider = '',
    this.bookId = '',
    this.movieId = '',
    this.title = '',
    this.poster = '',
    this.episodeCount = 0,
    this.description = '',
    this.tags = const [],
    this.episodes = const [],
    this.related = const [],
  });

  factory DracinDetailModel.fromJson(Map<String, dynamic> j) {
    final rawEpisodes = j['episodes'];
    final rawRelated = j['related'];
    return DracinDetailModel(
      slug: _str(j['slug']),
      provider: _str(j['provider']),
      bookId: _str(j['book_id']),
      movieId: _str(j['movie_id']),
      title: _prettyTitle(_str(j['title'])),
      poster: _str(j['poster']),
      episodeCount: _int(j['episode_count']),
      description: _str(j['description']),
      tags: _strList(j['tags']),
      episodes: rawEpisodes is List
          ? rawEpisodes
              .whereType<Map>()
              .map((e) =>
                  DracinEpisodeRefModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      related: rawRelated is List
          ? rawRelated
              .whereType<Map>()
              .map((e) =>
                  DracinRelatedModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }

  String get displayTitle => title.isEmpty ? slug.replaceAll('-', ' ') : title;
}

class DracinSubtitleModel {
  final String label;
  final String url;
  final String lang;

  const DracinSubtitleModel({this.label = '', this.url = '', this.lang = ''});

  factory DracinSubtitleModel.fromJson(Map<String, dynamic> j) {
    return DracinSubtitleModel(
      label: _str(j['label'] ?? j['name'] ?? j['language']),
      url: _str(j['url'] ?? j['src'] ?? j['file']),
      lang: _str(j['lang'] ?? j['srclang']),
    );
  }
}

/// Playable episode payload.
class DracinEpisodeModel {
  final String slug;
  final int episode;
  final String title;
  final String streamUrl;
  final bool isHls;
  final String poster;
  final String provider;
  final int totalEpisodes;
  final List<String> resolutions;
  final String subtitleUrl;
  final List<DracinSubtitleModel> subtitles;

  const DracinEpisodeModel({
    required this.slug,
    required this.episode,
    this.title = '',
    this.streamUrl = '',
    this.isHls = false,
    this.poster = '',
    this.provider = '',
    this.totalEpisodes = 0,
    this.resolutions = const [],
    this.subtitleUrl = '',
    this.subtitles = const [],
  });

  factory DracinEpisodeModel.fromJson(Map<String, dynamic> j) {
    final rawSubs = j['subtitles'];
    return DracinEpisodeModel(
      slug: _str(j['slug']),
      episode: _int(j['episode']),
      title: _prettyTitle(_str(j['title'])),
      streamUrl: _str(j['stream_url']),
      isHls: _bool(j['is_hls']),
      poster: _str(j['poster']),
      provider: _str(j['provider']),
      totalEpisodes: _int(j['total_episodes']),
      resolutions: _strList(j['resolutions']),
      subtitleUrl: _str(j['subtitle_url']),
      subtitles: rawSubs is List
          ? rawSubs
              .whereType<Map>()
              .map((e) =>
                  DracinSubtitleModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

/// Genre atau tag drama.
class DracinTaxonomyModel {
  final String slug;
  final String name;
  const DracinTaxonomyModel({required this.slug, required this.name});
  factory DracinTaxonomyModel.fromJson(Map<String, dynamic> j) =>
      DracinTaxonomyModel(slug: _str(j['slug']), name: _str(j['name']));
}

/// Hasil daftar berpaging: genre, unggulan, katalog, tag.
class DracinPagedModel {
  final List<DracinCardModel> items;
  final int page;
  final int totalPages;
  final bool hasNext;
  final String name;
  const DracinPagedModel({
    this.items = const [],
    this.page = 1,
    this.totalPages = 1,
    this.hasNext = false,
    this.name = '',
  });
  factory DracinPagedModel.fromJson(Map<String, dynamic> j) {
    final raw = j['items'];
    return DracinPagedModel(
      items: raw is List
          ? raw
              .whereType<Map>()
              .map(
                  (e) => DracinCardModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      page: _int(j['page']) == 0 ? 1 : _int(j['page']),
      totalPages: _int(j['total_pages']) == 0 ? 1 : _int(j['total_pages']),
      hasNext: _bool(j['has_next']),
      name: _str(j['name']),
    );
  }
}

/// Riwayat nonton satu judul drama.
class DracinHistoryModel {
  final String slug;
  final String provider;
  final String bookId;
  final String title;
  final String poster;
  final int episode;
  final int positionSeconds;
  final int durationSeconds;
  final int totalEpisodes;
  final int updatedAtMillis;

  const DracinHistoryModel({
    required this.slug,
    this.provider = '',
    this.bookId = '',
    this.title = '',
    this.poster = '',
    required this.episode,
    this.positionSeconds = 0,
    this.durationSeconds = 0,
    this.totalEpisodes = 0,
    required this.updatedAtMillis,
  });

  String get key => '$provider|$bookId|$slug';

  double get progress => durationSeconds > 0
      ? (positionSeconds / durationSeconds).clamp(0.0, 1.0)
      : 0.0;

  bool get isFinished =>
      durationSeconds > 0 && positionSeconds >= durationSeconds - 15;

  Map<String, dynamic> toJson() => {
        'slug': slug,
        'provider': provider,
        'bookId': bookId,
        'title': title,
        'poster': poster,
        'episode': episode,
        'positionSeconds': positionSeconds,
        'durationSeconds': durationSeconds,
        'totalEpisodes': totalEpisodes,
        'updatedAtMillis': updatedAtMillis,
      };

  factory DracinHistoryModel.fromJson(Map<String, dynamic> j) =>
      DracinHistoryModel(
        slug: _str(j['slug']),
        provider: _str(j['provider']),
        bookId: _str(j['bookId']),
        title: _str(j['title']),
        poster: _str(j['poster']),
        episode: _int(j['episode']) == 0 ? 1 : _int(j['episode']),
        positionSeconds: _int(j['positionSeconds']),
        durationSeconds: _int(j['durationSeconds']),
        totalEpisodes: _int(j['totalEpisodes']),
        updatedAtMillis: _int(j['updatedAtMillis']),
      );
}
