import 'package:flutter/foundation.dart';
import '../../../core/network/api_client.dart';
import './models/dracin_model.dart';

/// Repository for the Nartodrama (Dracin) API.
/// Lightweight in-memory caching for home/detail/providers, matching the
/// caching style used by the other feature repositories.
class DracinRepository {
  DracinRepository._();
  static final DracinRepository instance = DracinRepository._();

  static const Duration _cacheTtl = Duration(minutes: 5);

  final Map<String, DracinHomeModel> _homeCache = {};
  final Map<String, DateTime> _homeCacheTime = {};
  final Map<String, DracinDetailModel> _detailCache = {};

  List<DracinProviderModel>? _providersCache;

  Map<String, dynamic> _data(dynamic raw) {
    if (raw is Map) {
      final data = raw['data'];
      if (data is Map) return Map<String, dynamic>.from(data);
      return Map<String, dynamic>.from(raw);
    }
    return <String, dynamic>{};
  }

  Future<List<DracinProviderModel>> getProviders(
      {bool forceRefresh = false}) async {
    if (!forceRefresh && _providersCache != null) return _providersCache!;
    try {
      final resp =
          await ApiClient.instance.get(ApiEndpoints.nartodramaProviders);
      final data = _data(resp.data);
      final raw = data['items'];
      final list = raw is List
          ? raw
              .whereType<Map>()
              .map((e) =>
                  DracinProviderModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : <DracinProviderModel>[];
      _providersCache = list;
      return list;
    } catch (e) {
      debugPrint('[DracinRepository] getProviders error: $e');
      return _providersCache ?? const [];
    }
  }

  Future<DracinHomeModel> getHome(
      {String? provider, bool forceRefresh = false}) async {
    final key = provider ?? 'default';
    final cached = _homeCache[key];
    final cachedAt = _homeCacheTime[key];
    if (!forceRefresh &&
        cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _cacheTtl) {
      return cached;
    }
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.nartodramaHomeQuery(provider: provider),
      );
      final model = DracinHomeModel.fromJson(_data(resp.data));
      _homeCache[key] = model;
      _homeCacheTime[key] = DateTime.now();
      return model;
    } catch (e) {
      debugPrint('[DracinRepository] getHome error: $e');
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<DracinDetailModel> getDetail(
    String slug, {
    String? provider,
    String? bookId,
    String? title,
    bool forceRefresh = false,
  }) async {
    final clean = slug.trim();
    final cacheKey = '$provider|$bookId|$clean';
    if (!forceRefresh && _detailCache.containsKey(cacheKey)) {
      return _detailCache[cacheKey]!;
    }
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.nartodramaDetailQuery(
          clean,
          provider: provider,
          bookId: bookId,
          title: title,
        ),
      );
      final model = DracinDetailModel.fromJson(_data(resp.data));
      if (model.slug.isNotEmpty) _detailCache[cacheKey] = model;
      return model;
    } catch (e) {
      debugPrint('[DracinRepository] getDetail error: $e');
      rethrow;
    }
  }

  Future<DracinEpisodeModel> getEpisode(
    String slug,
    int episode, {
    String? provider,
    String? bookId,
    String? title,
  }) async {
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.nartodramaEpisodeQuery(
          slug,
          episode,
          provider: provider,
          bookId: bookId,
          title: title,
        ),
      );
      return DracinEpisodeModel.fromJson(_data(resp.data));
    } catch (e) {
      debugPrint('[DracinRepository] getEpisode error: $e');
      rethrow;
    }
  }

  Future<List<DracinCardModel>> search(String q, {String? provider}) async {
    final clean = q.trim();
    if (clean.isEmpty) return const [];
    try {
      final resp = await ApiClient.instance.get(
        ApiEndpoints.nartodramaSearchQuery(clean, provider: provider),
      );
      final data = _data(resp.data);
      final raw = data['items'];
      return raw is List
          ? raw
              .whereType<Map>()
              .map(
                  (e) => DracinCardModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [];
    } catch (e) {
      debugPrint('[DracinRepository] search error: $e');
      rethrow;
    }
  }

  List<DracinTaxonomyModel>? _genresCache;
  List<DracinTaxonomyModel>? _tagsCache;

  Future<List<DracinTaxonomyModel>> getGenres() async {
    if (_genresCache != null) return _genresCache!;
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.nartodramaGenres);
      final raw = _data(resp.data)['items'];
      final list = raw is List
          ? raw
              .whereType<Map>()
              .map((e) =>
                  DracinTaxonomyModel.fromJson(Map<String, dynamic>.from(e)))
              .where((e) => e.slug.isNotEmpty && e.name.isNotEmpty)
              .toList()
          : <DracinTaxonomyModel>[];
      _genresCache = list;
      return list;
    } catch (e) {
      debugPrint('[DracinRepository] getGenres error: $e');
      return _genresCache ?? const [];
    }
  }

  Future<List<DracinTaxonomyModel>> getTags() async {
    if (_tagsCache != null) return _tagsCache!;
    try {
      final resp = await ApiClient.instance.get(ApiEndpoints.nartodramaTags);
      final raw = _data(resp.data)['items'];
      final list = raw is List
          ? raw
              .whereType<Map>()
              .map((e) =>
                  DracinTaxonomyModel.fromJson(Map<String, dynamic>.from(e)))
              .where((e) => e.slug.isNotEmpty && e.name.isNotEmpty)
              .toList()
          : <DracinTaxonomyModel>[];
      _tagsCache = list;
      return list;
    } catch (e) {
      debugPrint('[DracinRepository] getTags error: $e');
      return _tagsCache ?? const [];
    }
  }

  Future<DracinPagedModel> _getPaged(String path) async {
    final resp = await ApiClient.instance.get(path);
    return DracinPagedModel.fromJson(_data(resp.data));
  }

  Future<DracinPagedModel> getGenrePage(String slug, {int page = 1}) =>
      _getPaged(ApiEndpoints.nartodramaGenreQuery(slug, page: page));

  Future<DracinPagedModel> getFeatured({int page = 1}) =>
      _getPaged(ApiEndpoints.nartodramaFeaturedQuery(page: page));

  Future<DracinPagedModel> getCatalog({
    required String type,
    int page = 1,
    String? provider,
  }) =>
      _getPaged(
        ApiEndpoints.nartodramaCatalogQuery(
          type: type,
          page: page,
          provider: provider,
        ),
      );

  Future<DracinPagedModel> getTagPage(String slug, {int page = 1}) =>
      _getPaged(ApiEndpoints.nartodramaTagQuery(slug, page: page));
}
