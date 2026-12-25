/// Model data Komik (18+).
/// Semua field dipetakan dari respons live backend `/api/pojokmanga/*`
/// (envelope `{success, status, source, data}`), tanpa katalog statis.
/// Nama internal tetap `pojokmanga`; nama tampil di area 18+ adalah "Komik".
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

/// Satu kartu komik (home, search, genre, list, rekomendasi).
class PojokmangaCard {
  final String slug;
  final String title;
  final String poster;
  final String type;
  final String status;
  final String chapterLabel;
  final String updated;
  final String views;
  final String url;

  const PojokmangaCard({
    this.slug = '',
    this.title = '',
    this.poster = '',
    this.type = '',
    this.status = '',
    this.chapterLabel = '',
    this.updated = '',
    this.views = '',
    this.url = '',
  });

  /// Label tipe untuk kartu, mis. "Doujinshi".
  String get typeLabel {
    if (type.isEmpty) return '';
    return type[0].toUpperCase() + type.substring(1);
  }

  factory PojokmangaCard.fromJson(Map<String, dynamic> json) =>
      PojokmangaCard(
        slug: _s(json['slug']),
        title: _s(json['title']),
        poster: _s(json['poster']),
        type: _s(json['type']),
        status: _s(json['status']),
        chapterLabel: _s(json['chapter_label']),
        updated: _s(json['updated']),
        views: _s(json['views']),
        url: _s(json['url']),
      );
}

/// Satu entri genre dari `/api/pojokmanga/genres`.
class PojokmangaGenre {
  final String name;
  final String slug;
  final int count;

  const PojokmangaGenre({this.name = '', this.slug = '', this.count = 0});

  factory PojokmangaGenre.fromJson(Map<String, dynamic> json) =>
      PojokmangaGenre(
        name: _s(json['name']),
        slug: _s(json['slug']),
        count: _i(json['count']),
      );
}

/// Satu chapter dari daftar chapter series.
/// `key` bersifat opaque (mis. `slug/slug-chapter-hen`) — JANGAN parse
/// nomor dari slug; pakai `key` + `label` apa adanya dari API.
class PojokmangaChapter {
  final String key;
  final String slug;
  final String label;
  final int number;
  final String date;
  final String url;

  const PojokmangaChapter({
    this.key = '',
    this.slug = '',
    this.label = '',
    this.number = 0,
    this.date = '',
    this.url = '',
  });

  factory PojokmangaChapter.fromJson(Map<String, dynamic> json) =>
      PojokmangaChapter(
        key: _s(json['key']),
        slug: _s(json['slug']),
        label: _s(json['label']),
        number: _i(json['number']),
        date: _s(json['date']),
        url: _s(json['url']),
      );
}

/// Referensi chapter sebelum/berikutnya dari endpoint chapter.
class PojokmangaChapterRef {
  final String key;
  final String slug;
  final String label;
  final int number;
  final String date;
  final String url;

  const PojokmangaChapterRef({
    this.key = '',
    this.slug = '',
    this.label = '',
    this.number = 0,
    this.date = '',
    this.url = '',
  });

  factory PojokmangaChapterRef.fromJson(Map<String, dynamic> json) =>
      PojokmangaChapterRef(
        key: _s(json['key']),
        slug: _s(json['slug']),
        label: _s(json['label']),
        number: _i(json['number']),
        date: _s(json['date']),
        url: _s(json['url']),
      );
}

/// Detail series dari `/api/pojokmanga/series`.
class PojokmangaSeriesDetail {
  final String slug;
  final String title;
  final String alternativeTitle;
  final String cover;
  final String status;
  final String type;
  final String author;
  final String parody;
  final double rating;
  final String readers;
  final String released;
  final String synopsis;
  final List<PojokmangaGenre> genres;
  final List<PojokmangaChapter> chapters;
  final int chapterCount;
  final List<PojokmangaCard> recommendations;
  final String views;
  final String url;

  const PojokmangaSeriesDetail({
    this.slug = '',
    this.title = '',
    this.alternativeTitle = '',
    this.cover = '',
    this.status = '',
    this.type = '',
    this.author = '',
    this.parody = '',
    this.rating = 0,
    this.readers = '',
    this.released = '',
    this.synopsis = '',
    this.genres = const [],
    this.chapters = const [],
    this.chapterCount = 0,
    this.recommendations = const [],
    this.views = '',
    this.url = '',
  });

  /// Chapter pertama untuk dibaca (nomor terkecil). Daftar API urut
  /// terbaru dulu, jadi chapter awal ada di akhir daftar.
  PojokmangaChapter? get firstChapter {
    if (chapters.isEmpty) return null;
    var first = chapters.first;
    for (final c in chapters) {
      if (c.number > 0 && (first.number <= 0 || c.number < first.number)) {
        first = c;
      }
    }
    return first;
  }

  /// Chapter terbaru (nomor terbesar / pertama di daftar API).
  PojokmangaChapter? get latestChapter =>
      chapters.isEmpty ? null : chapters.first;

  factory PojokmangaSeriesDetail.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(
      dynamic raw,
      T Function(Map<String, dynamic>) parse,
    ) {
      if (raw is! List) return <T>[];
      return raw.whereType<Map<String, dynamic>>().map(parse).toList();
    }

    return PojokmangaSeriesDetail(
      slug: _s(json['slug']),
      title: _s(json['title']),
      alternativeTitle: _s(json['alternative_title']),
      cover: _s(json['cover']),
      status: _s(json['status']),
      type: _s(json['type']),
      author: _s(json['author']),
      parody: _s(json['parody']),
      rating: _d(json['rating']),
      readers: _s(json['readers']),
      released: _s(json['released']),
      synopsis: _s(json['synopsis']),
      genres: parseList<PojokmangaGenre>(json['genres'], PojokmangaGenre.fromJson),
      chapters: parseList<PojokmangaChapter>(
        json['chapters'],
        PojokmangaChapter.fromJson,
      ),
      chapterCount: _i(json['chapter_count']),
      recommendations: parseList<PojokmangaCard>(
        json['recommendations'],
        PojokmangaCard.fromJson,
      ),
      views: _s(json['views']),
      url: _s(json['url']),
    );
  }
}

/// Satu halaman chapter.
class PojokmangaPage {
  final int page;
  final String url;
  final String proxyUrl;

  const PojokmangaPage({this.page = 0, this.url = '', this.proxyUrl = ''});

  factory PojokmangaPage.fromJson(Map<String, dynamic> json) =>
      PojokmangaPage(
        page: _i(json['page']),
        url: _s(json['url']),
        proxyUrl: _s(json['proxy_url']),
      );
}

/// Isi chapter dari `/api/pojokmanga/chapter`.
class PojokmangaChapterDetail {
  final String key;
  final String label;
  final int number;
  final String title;
  final String seriesSlug;
  final String seriesTitle;
  final int totalPages;
  final List<PojokmangaPage> pages;
  final PojokmangaChapterRef? prev;
  final PojokmangaChapterRef? next;
  final String url;

  const PojokmangaChapterDetail({
    this.key = '',
    this.label = '',
    this.number = 0,
    this.title = '',
    this.seriesSlug = '',
    this.seriesTitle = '',
    this.totalPages = 0,
    this.pages = const [],
    this.prev,
    this.next,
    this.url = '',
  });

  factory PojokmangaChapterDetail.fromJson(Map<String, dynamic> json) {
    final pagesRaw = json['pages'];
    return PojokmangaChapterDetail(
      key: _s(json['key']),
      label: _s(json['label']),
      number: _i(json['number']),
      title: _s(json['title']),
      seriesSlug: _s(json['series_slug']),
      seriesTitle: _s(json['series_title']),
      totalPages: _i(json['total_pages']),
      pages: pagesRaw is List
          ? pagesRaw
                .whereType<Map<String, dynamic>>()
                .map(PojokmangaPage.fromJson)
                .toList()
          : const [],
      prev: json['prev'] is Map<String, dynamic>
          ? PojokmangaChapterRef.fromJson(
              json['prev'] as Map<String, dynamic>,
            )
          : null,
      next: json['next'] is Map<String, dynamic>
          ? PojokmangaChapterRef.fromJson(
              json['next'] as Map<String, dynamic>,
            )
          : null,
      url: _s(json['url']),
    );
  }
}

/// Home: 4 seksi dari `/api/pojokmanga/home`.
class PojokmangaHome {
  final List<PojokmangaCard> latest;
  final List<PojokmangaCard> manhwa;
  final List<PojokmangaCard> doujinshi;
  final List<PojokmangaCard> manga;

  const PojokmangaHome({
    this.latest = const [],
    this.manhwa = const [],
    this.doujinshi = const [],
    this.manga = const [],
  });

  factory PojokmangaHome.fromJson(Map<String, dynamic> json) {
    List<PojokmangaCard> parse(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(PojokmangaCard.fromJson)
          .toList();
    }

    return PojokmangaHome(
      latest: parse(json['latest']),
      manhwa: parse(json['manhwa']),
      doujinshi: parse(json['doujinshi']),
      manga: parse(json['manga']),
    );
  }
}

/// Satu opsi filter dari `/api/pojokmanga/filters`.
class PojokmangaFilterOption {
  final String value;
  final String label;

  const PojokmangaFilterOption({this.value = '', this.label = ''});

  factory PojokmangaFilterOption.fromJson(Map<String, dynamic> json) =>
      PojokmangaFilterOption(
        value: _s(json['value']),
        label: _s(json['label']),
      );
}

class PojokmangaFilters {
  final List<PojokmangaFilterOption> orders;
  final List<PojokmangaFilterOption> statuses;
  final List<PojokmangaFilterOption> types;

  const PojokmangaFilters({
    this.orders = const [],
    this.statuses = const [],
    this.types = const [],
  });

  static List<PojokmangaFilterOption> _opts(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(PojokmangaFilterOption.fromJson)
        .where((o) => o.value.isNotEmpty)
        .toList();
  }

  factory PojokmangaFilters.fromJson(Map<String, dynamic> json) =>
      PojokmangaFilters(
        orders: _opts(json['orders']),
        statuses: _opts(json['statuses']),
        types: _opts(json['types']),
      );
}
