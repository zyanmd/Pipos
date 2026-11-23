import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/network/api_client.dart';
import '../../community/data/forum_repository.dart';
import 'models/reel_model.dart';

class ReelsRepository {
  ReelsRepository._();
  static final ReelsRepository instance = ReelsRepository._();

  final Dio _fallbackDio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.apiBase,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
    ),
  );

  Dio get _client {
    try {
      return ApiClient.instance;
    } catch (_) {
      return _fallbackDio;
    }
  }

  /// Fetch list of reels from backend Go API (/api/ylnime/reels)
  Future<ReelPagination> getReels({int page = 1, int limit = 10}) async {
    final endpoint = ApiEndpoints.ylnimeReelsPaged(page: page, limit: limit);
    final fullUrl = '${ApiConfig.apiBase}$endpoint';
    try {
      final response = await _client.get(
        fullUrl,
        options: Options(
          headers: {
            'Accept': 'application/json',
          },
        ),
      );

      final dynamic data = response.data;
      ReelPagination? pagination;
      if (data is Map<String, dynamic>) {
        pagination = ReelPagination.fromJson(data);
      } else if (data is Map) {
        pagination = ReelPagination.fromJson(Map<String, dynamic>.from(data));
      } else if (data is String) {
        final decoded = jsonDecode(data);
        if (decoded is Map<String, dynamic>) {
          pagination = ReelPagination.fromJson(decoded);
        } else if (decoded is Map) {
          pagination = ReelPagination.fromJson(Map<String, dynamic>.from(decoded));
        }
      }

      if (pagination != null) {
        // Jika ada video asli buatan user di Forum pada halaman 1, sertakan di awal
        if (page == 1) {
          try {
            final forumVids = await ForumRepository.instance.getVideoThreads();
            if (forumVids.isNotEmpty) {
              final userReels = forumVids.map((t) => t.toReel()).toList();
              final merged = [...userReels, ...pagination.items];
              return ReelPagination(
                items: merged,
                hasMore: pagination.hasMore,
                total: pagination.total + userReels.length,
                page: pagination.page,
                nextPage: pagination.nextPage,
              );
            }
          } catch (_) {}
        }
        return pagination;
      }
    } catch (e) {
      debugPrint('[ReelsRepository] Reels fetch primary error: $e');
      try {
        final response = await _fallbackDio.get(fullUrl);
        final dynamic data = response.data;
        if (data is Map) {
          return ReelPagination.fromJson(Map<String, dynamic>.from(data));
        }
      } catch (err2) {
        debugPrint('[ReelsRepository] Reels fetch fallback error: $err2');
      }
    }

    // Fallback: Jika backend offline, periksa apakah user punya thread video forum lokal
    try {
      final forumVids = await ForumRepository.instance.getVideoThreads();
      if (forumVids.isNotEmpty) {
        final all = forumVids.map((t) => t.toReel()).toList();
        return ReelPagination(items: all, hasMore: false);
      }
    } catch (_) {}

    return const ReelPagination(items: [], hasMore: false);
  }

  /// Fetch a single random reel from backend Go API (/api/ylnime/reels/random)
  Future<ReelModel?> getRandomReel() async {
    const endpoint = ApiEndpoints.ylnimeReelsRandom;
    try {
      final response = await _client.get(
        endpoint,
        options: Options(
          headers: {
            'Accept': 'application/json',
          },
        ),
      );

      final dynamic data = response.data;
      if (data is Map && data['data'] is Map) {
        return ReelModel.fromJson(Map<String, dynamic>.from(data['data'] as Map));
      } else if (data is String) {
        final decoded = jsonDecode(data);
        if (decoded is Map && decoded['data'] is Map) {
          return ReelModel.fromJson(Map<String, dynamic>.from(decoded['data'] as Map));
        }
      }
    } catch (e) {
      debugPrint('[ReelsRepository] Reels getRandomReel primary error: $e');
      try {
        final fullUrl = '${ApiConfig.apiBase}$endpoint';
        final response = await _fallbackDio.get(fullUrl);
        final dynamic data = response.data;
        if (data is Map && data['data'] is Map) {
          return ReelModel.fromJson(Map<String, dynamic>.from(data['data'] as Map));
        }
      } catch (err2) {
        debugPrint('[ReelsRepository] Reels getRandomReel fallback error: $err2');
      }
    }
    return null;
  }

  /// Like/unlike a reel via backend Go API (/api/ylnime/reels/{id}/like)
  Future<({bool success, bool isLiked, int likes})> toggleLike(String reelId) async {
    if (reelId.startsWith('thread_')) {
      try {
        await ForumRepository.instance.toggleVote(reelId, 1);
        final thread = await ForumRepository.instance.getThreadById(reelId);
        if (thread != null) {
          return (
            success: true,
            isLiked: thread.userVote == 1,
            likes: thread.upvotes,
          );
        }
      } catch (_) {}
    }

    final endpoint = ApiEndpoints.ylnimeReelsLike(reelId);
    try {
      final response = await _client.post(
        endpoint,
        options: Options(
          headers: {
            'Accept': 'application/json',
          },
        ),
      );

      final dynamic data = response.data;
      if (data is Map) {
        final isLiked = data['is_liked'] == true || data['liked'] == true;
        final likes = int.tryParse(data['total_likes']?.toString() ?? data['likes']?.toString() ?? '0') ?? 0;
        return (success: data['success'] == true, isLiked: isLiked, likes: likes);
      }
    } catch (e) {
      debugPrint('[ReelsRepository] Reels toggleLike primary error: $e');
      try {
        final fullUrl = '${ApiConfig.apiBase}$endpoint';
        final response = await _fallbackDio.post(fullUrl);
        final dynamic data = response.data;
        if (data is Map) {
          final isLiked = data['is_liked'] == true || data['liked'] == true;
          final likes = int.tryParse(data['total_likes']?.toString() ?? data['likes']?.toString() ?? '0') ?? 0;
          return (success: data['success'] == true, isLiked: isLiked, likes: likes);
        }
      } catch (err2) {
        debugPrint('[ReelsRepository] Reels toggleLike fallback error: $err2');
      }
    }
    return (success: false, isLiked: false, likes: 0);
  }
}
