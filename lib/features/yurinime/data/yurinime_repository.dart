import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import 'models/yurinime_model.dart';

/// Repository Yurinime — semua data diambil LIVE dari backend
/// `/api/yurinime/*` (scrape on-demand + cache server), tanpa katalog statis.
class YurinimeRepository {
  YurinimeRepository._();
  static final YurinimeRepository instance = YurinimeRepository._();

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

  /// Home: Terpopuler Hari Ini + Rilisan Terbaru (paginasi).
  Future<({List<YurinimeCard> popular, List<YurinimeCard> latest, bool hasNext})>
  getHome({int page = 1}) async {
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.yurinimeHome(page: page),
      );
      return (
        popular: _list(
          resp.data,
          'popular_today',
        ).map(YurinimeCard.fromJson).toList(),
        latest: _list(
          resp.data,
          'latest_releases',
        ).map(YurinimeCard.fromJson).toList(),
        hasNext: _hasNext(resp.data),
      );
    } catch (_) {
      return (popular: <YurinimeCard>[], latest: <YurinimeCard>[], hasNext: false);
    }
  }

  /// Pencarian. `cancelToken` (opsional) dipakai layar pencarian untuk
  /// membatalkan request lama saat query berubah (pola search ylnime).
  Future<({List<YurinimeCard> results, int total, bool hasNext})> search(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) async {
    if (query.trim().isEmpty) {
      return (results: <YurinimeCard>[], total: 0, hasNext: false);
    }
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.yurinimeSearch(query.trim(), page: page),
        cancelToken: cancelToken,
      );
      final d = _data(resp.data);
      return (
        results: _list(resp.data, 'results').map(YurinimeCard.fromJson).toList(),
        total: d['total'] is num ? (d['total'] as num).toInt() : 0,
        hasNext: _hasNext(resp.data),
      );
    } catch (_) {
      return (results: <YurinimeCard>[], total: 0, hasNext: false);
    }
  }

  Future<YurinimeSeriesDetail?> getSeries(String slug) async {
    if (slug.trim().isEmpty) return null;
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.yurinimeSeries(slug.trim()),
      );
      final d = _data(resp.data);
      if (d.isEmpty) return null;
      return YurinimeSeriesDetail.fromJson(d);
    } catch (_) {
      return null;
    }
  }

  Future<YurinimeEpisodeDetail?> getEpisode(String episodeSlug) async {
    if (episodeSlug.trim().isEmpty) return null;
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.yurinimeEpisode(episodeSlug.trim()),
      );
      final d = _data(resp.data);
      if (d.isEmpty) return null;
      return YurinimeEpisodeDetail.fromJson(d);
    } catch (_) {
      return null;
    }
  }

  /// Stream MP4 per kualitas. Urutan backend: 480p, 720p, 1080p.
  Future<List<YurinimeStream>> getStreams(String episodeSlug) async {
    if (episodeSlug.trim().isEmpty) return [];
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.yurinimeStreams(episodeSlug.trim()),
      );
      return _list(
        resp.data,
        'streams',
      ).map(YurinimeStream.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  /// URL absolut lewat server aplikasi untuk sebuah stream (dipakai player).
  String proxyAbsoluteUrl(YurinimeStream stream) {
    final rel = stream.proxyUrl;
    if (rel.isEmpty) return stream.url;
    if (rel.startsWith('http://') || rel.startsWith('https://')) return rel;
    return '${ApiConfig.baseUrl}$rel';
  }

  Future<List<YurinimeTaxonomyItem>> getGenres() async {
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.yurinimeGenres);
      return _list(
        resp.data,
        'items',
      ).map(YurinimeTaxonomyItem.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<YurinimeTaxonomyItem>> getSeasons() async {
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.yurinimeSeasons);
      return _list(
        resp.data,
        'items',
      ).map(YurinimeTaxonomyItem.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<YurinimeTaxonomyItem>> getProducers() async {
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.yurinimeProducers);
      return _list(
        resp.data,
        'items',
      ).map(YurinimeTaxonomyItem.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<YurinimeTaxonomyItem>> getStudios() async {
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.yurinimeStudios);
      return _list(
        resp.data,
        'items',
      ).map(YurinimeTaxonomyItem.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<YurinimeTaxonomyItem>> getCountries() async {
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.yurinimeCountries);
      return _list(
        resp.data,
        'items',
      ).map(YurinimeTaxonomyItem.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  /// Arsip satu taksonomi (genre/season/producer/studio/country).
  /// Mengembalikan kartu + hasNext. `kind`: genre|season|producer|studio|country.
  Future<({List<YurinimeCard> items, bool hasNext})> getArchive(
    String kind,
    String slug, {
    int page = 1,
  }) async {
    if (slug.trim().isEmpty) {
      return (items: <YurinimeCard>[], hasNext: false);
    }
    try {
      final endpoint = switch (kind) {
        'genre' => ApiEndpoints.yurinimeGenre(slug.trim(), page: page),
        'season' => ApiEndpoints.yurinimeSeason(slug.trim(), page: page),
        'producer' => ApiEndpoints.yurinimeProducer(slug.trim(), page: page),
        'studio' => ApiEndpoints.yurinimeStudio(slug.trim(), page: page),
        'country' => ApiEndpoints.yurinimeCountry(slug.trim(), page: page),
        _ => '',
      };
      if (endpoint.isEmpty) {
        return (items: <YurinimeCard>[], hasNext: false);
      }
      final resp = await ApiClient.instance.get(endpoint);
      return (
        items: _list(resp.data, 'items').map(YurinimeCard.fromJson).toList(),
        hasNext: _hasNext(resp.data),
      );
    } catch (_) {
      return (items: <YurinimeCard>[], hasNext: false);
    }
  }

  Future<YurinimeFilters?> getFilters() async {
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.yurinimeFilters);
      final d = _data(resp.data);
      if (d.isEmpty) return null;
      return YurinimeFilters.fromJson(d);
    } catch (_) {
      return null;
    }
  }

  /// Daftar/browse `/api/yurinime/list` dengan filter apa pun.
  /// Bila tanpa filter, backend mengembalikan `items` paginasi (dan
  /// `groups` A-Z bila tersedia) — keduanya ditangani.
  Future<({List<YurinimeCard> items, List<YurinimeLetterGroup> groups, bool hasNext})>
  getList({
    List<String> genres = const [],
    List<String> seasons = const [],
    List<String> studios = const [],
    String? status,
    String? type,
    String? order,
    String? letter,
    int page = 1,
  }) async {
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.yurinimeList(
          genres: genres,
          seasons: seasons,
          studios: studios,
          status: status,
          type: type,
          order: order,
          letter: letter,
          page: page,
        ),
      );
      final d = _data(resp.data);
      final groupsRaw = d['groups'];
      return (
        items: _list(resp.data, 'items').map(YurinimeCard.fromJson).toList(),
        groups: groupsRaw is List
            ? groupsRaw
                  .whereType<Map<String, dynamic>>()
                  .map(YurinimeLetterGroup.fromJson)
                  .toList()
            : const <YurinimeLetterGroup>[],
        hasNext: _hasNext(resp.data),
      );
    } catch (_) {
      return (
        items: <YurinimeCard>[],
        groups: <YurinimeLetterGroup>[],
        hasNext: false,
      );
    }
  }
}
