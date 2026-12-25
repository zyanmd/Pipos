import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import 'models/pojokmanga_model.dart';

/// Repository Komik — semua data diambil LIVE dari backend
/// `/api/pojokmanga/*` (scrape on-demand + cache server), tanpa katalog statis.
class PojokmangaRepository {
  PojokmangaRepository._();
  static final PojokmangaRepository instance = PojokmangaRepository._();

  Map<String, dynamic> _data(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      final d = raw['data'];
      if (d is Map<String, dynamic>) return d;
      return raw;
    }
    return const {};
  }

  List<Map<String, dynamic>> _list(dynamic raw, String key) {
    final d = _data(raw);
    final v = d[key];
    if (v is List) return v.whereType<Map<String, dynamic>>().toList();
    return const [];
  }

  bool _hasNext(dynamic raw) {
    final d = _data(raw);
    return d['has_next_page'] == true;
  }

  int _total(dynamic raw) {
    final d = _data(raw);
    final v = d['total'];
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  /// URL absolut lewat server aplikasi untuk sebuah `proxy_url` relatif
  /// (`/api/pojokmanga/image-proxy?url=...`). Halaman komik WAJIB lewat
  /// proxy ini — direct ke CDN gambar kena blokir Cloudflare.
  String proxyAbsoluteUrl(String proxyUrl) {
    if (proxyUrl.isEmpty) return '';
    if (proxyUrl.startsWith('http://') || proxyUrl.startsWith('https://')) {
      return proxyUrl;
    }
    return '${ApiConfig.baseUrl}$proxyUrl';
  }

  /// Home: Update Terbaru + Manhwa + Doujinshi + Manga.
  Future<PojokmangaHome> getHome() async {
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.pojokmangaHome);
      return PojokmangaHome.fromJson(_data(resp.data));
    } catch (_) {
      return const PojokmangaHome();
    }
  }

  /// Pencarian. `cancelToken` (opsional) dipakai layar pencarian untuk
  /// membatalkan request lama saat query berubah (pola search 10108).
  Future<({List<PojokmangaCard> results, int total, bool hasNext})> search(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) async {
    if (query.trim().isEmpty) {
      return (results: <PojokmangaCard>[], total: 0, hasNext: false);
    }
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.pojokmangaSearch(query.trim(), page: page),
        cancelToken: cancelToken,
      );
      return (
        results: _list(
          resp.data,
          'items',
        ).map(PojokmangaCard.fromJson).toList(),
        total: _total(resp.data),
        hasNext: _hasNext(resp.data),
      );
    } catch (_) {
      return (results: <PojokmangaCard>[], total: 0, hasNext: false);
    }
  }

  Future<PojokmangaSeriesDetail?> getSeries(String slug) async {
    if (slug.trim().isEmpty) return null;
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.pojokmangaSeries(slug.trim()),
      );
      final d = _data(resp.data);
      if (d.isEmpty) return null;
      return PojokmangaSeriesDetail.fromJson(d);
    } catch (_) {
      return null;
    }
  }

  Future<PojokmangaChapterDetail?> getChapter(String chapterKey) async {
    if (chapterKey.trim().isEmpty) return null;
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.pojokmangaChapter(chapterKey.trim()),
      );
      final d = _data(resp.data);
      if (d.isEmpty) return null;
      return PojokmangaChapterDetail.fromJson(d);
    } catch (_) {
      return null;
    }
  }

  Future<List<PojokmangaGenre>> getGenres() async {
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.pojokmangaGenres);
      return _list(
        resp.data,
        'genres',
      ).map(PojokmangaGenre.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  /// Arsip satu genre. `page` dihitung dari permintaan (respons hanya
  /// membawa `has_next_page`).
  Future<({List<PojokmangaCard> items, bool hasNext})> getGenre(
    String slug, {
    int page = 1,
  }) async {
    if (slug.trim().isEmpty) {
      return (items: <PojokmangaCard>[], hasNext: false);
    }
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.pojokmangaGenre(slug.trim(), page: page),
      );
      return (
        items: _list(
          resp.data,
          'items',
        ).map(PojokmangaCard.fromJson).toList(),
        hasNext: _hasNext(resp.data),
      );
    } catch (_) {
      return (items: <PojokmangaCard>[], hasNext: false);
    }
  }

  Future<PojokmangaFilters?> getFilters() async {
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.pojokmangaFilters);
      final d = _data(resp.data);
      if (d.isEmpty) return null;
      return PojokmangaFilters.fromJson(d);
    } catch (_) {
      return null;
    }
  }

  /// Daftar/browse `/api/pojokmanga/list` dengan filter apa pun.
  /// Filter valid backend: type manga|manhwa|doujinshi,
  /// status publishing|finished, order latest|popular|az|za.
  Future<
    ({
      List<PojokmangaCard> items,
      int total,
      int totalPages,
      bool hasNext,
    })
  >
  getList({
    String? type,
    String? status,
    String? order,
    String? genre,
    String? query,
    int page = 1,
  }) async {
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.pojokmangaList(
          type: type,
          status: status,
          order: order,
          genre: genre,
          query: query,
          page: page,
        ),
      );
      final d = _data(resp.data);
      return (
        items: _list(
          resp.data,
          'items',
        ).map(PojokmangaCard.fromJson).toList(),
        total: _total(resp.data),
        totalPages: d['total_pages'] is num
            ? (d['total_pages'] as num).toInt()
            : 1,
        hasNext: _hasNext(resp.data),
      );
    } catch (_) {
      return (items: <PojokmangaCard>[], total: 0, totalPages: 1, hasNext: false);
    }
  }
}
