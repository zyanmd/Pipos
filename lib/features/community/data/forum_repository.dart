import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/forum_thread_model.dart';

class ForumRepository {
  ForumRepository._();
  static final ForumRepository instance = ForumRepository._();

  static const String _kForumThreadsKey = 'forum_threads_cache_v3';
  List<ForumThreadModel> _threads = [];
  bool _initialized = false;

  static bool _isDummyThread(ForumThreadModel t) {
    final id = t.id.toLowerCase();
    final author = t.authorId.toLowerCase();
    final video = (t.videoUrl ?? '').toLowerCase();
    if (id.startsWith('t_reel_') ||
        id == 't_onepiece_elbaf' ||
        id == 't_frieren_rekomendasi' ||
        id == 't_jjk_discussion' ||
        id == 't_fanart_demon_slayer' ||
        id == 't_sololeveling_ragnarok') {
      return true;
    }
    if (author == 'u_frieren' ||
        author == 'u_sakuga' ||
        author == 'u_nakama' ||
        author == 'u_jjk' ||
        author == 'u_artist' ||
        author == 'u_hunter') {
      return true;
    }
    if (video.contains('commondatastorage.googleapis.com') ||
        video.contains('forbiggerblazes') ||
        video.contains('forbiggerescapes')) {
      return true;
    }
    return false;
  }

  Future<void> _init() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      // Bersihkan cache dummy lama
      await prefs.remove('forum_threads_cache_v2');
      await prefs.remove('forum_threads_cache_v1');
      await prefs.remove('forum_threads_cache');

      final raw = prefs.getString(_kForumThreadsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _threads = decoded
              .map((e) => ForumThreadModel.fromJson(e as Map<String, dynamic>))
              .where((t) => !_isDummyThread(t))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('[ForumRepository] Error loading threads: $e');
    }

    _initialized = true;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(_threads.map((t) => t.toJson()).toList());
      await prefs.setString(_kForumThreadsKey, data);
    } catch (e) {
      debugPrint('[ForumRepository] Error persisting threads: $e');
    }
  }

  Future<List<ForumThreadModel>> getThreads({
    String? category,
    String? query,
    String? sort, // 'trending', 'latest', 'top'
  }) async {
    await _init();
    var list = List<ForumThreadModel>.from(_threads);

    if (category != null && category.isNotEmpty && category != 'Semua') {
      list = list.where((t) => t.category.toLowerCase() == category.toLowerCase()).toList();
    }

    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      list = list.where((t) {
        final titleMatch = t.title.toLowerCase().contains(q);
        final contentMatch = t.content.toLowerCase().contains(q);
        final animeMatch = t.relatedTitle?.toLowerCase().contains(q) ?? false;
        final authorMatch = t.authorName.toLowerCase().contains(q);
        return titleMatch || contentMatch || animeMatch || authorMatch;
      }).toList();
    }

    if (sort == 'top') {
      list.sort((a, b) => b.upvotes.compareTo(a.upvotes));
    } else if (sort == 'latest') {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } else {
      // Default: Trending (upvotes + comment weight + recency)
      list.sort((a, b) {
        final scoreA = a.upvotes * 2 + a.commentCount * 3;
        final scoreB = b.upvotes * 2 + b.commentCount * 3;
        return scoreB.compareTo(scoreA);
      });
    }

    return list;
  }

  Future<ForumThreadModel?> getThreadById(String id) async {
    await _init();
    try {
      return _threads.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<List<ForumThreadModel>> getVideoThreads() async {
    await _init();
    return _threads.where((t) => t.hasVideo && !_isDummyThread(t)).toList();
  }

  Future<ForumThreadModel> createThread({
    required String title,
    required String content,
    required String category,
    String? relatedTitle,
    String? relatedType,
    String? relatedSlug,
    String? relatedPoster,
    String? imageUrl,
    String? videoUrl,
    int? videoDuration,
    required String authorName,
    String? authorAvatar,
    int authorLevel = 1,
  }) async {
    await _init();
    final newThread = ForumThreadModel(
      id: 'thread_${DateTime.now().millisecondsSinceEpoch}',
      title: title.trim(),
      content: content.trim(),
      authorId: 'user_local',
      authorName: authorName,
      authorAvatar: authorAvatar,
      authorLevel: authorLevel,
      category: category,
      relatedTitle: relatedTitle?.trim().isNotEmpty == true ? relatedTitle!.trim() : null,
      relatedType: relatedType?.trim().isNotEmpty == true ? relatedType!.trim() : null,
      relatedSlug: relatedSlug?.trim().isNotEmpty == true ? relatedSlug!.trim() : null,
      relatedPoster: relatedPoster?.trim().isNotEmpty == true ? relatedPoster!.trim() : null,
      imageUrl: imageUrl?.trim().isNotEmpty == true ? imageUrl!.trim() : null,
      videoUrl: videoUrl?.trim().isNotEmpty == true ? videoUrl!.trim() : null,
      videoDuration: videoDuration,
      upvotes: 1,
      userVote: 1,
      commentCount: 0,
      createdAt: DateTime.now(),
      comments: [],
    );

    _threads.insert(0, newThread);
    await _persist();
    return newThread;
  }

  Future<ForumCommentModel> addComment({
    required String threadId,
    required String content,
    required String authorName,
    String? authorAvatar,
    int authorLevel = 1,
    String? imageUrl,
  }) async {
    await _init();
    final index = _threads.indexWhere((t) => t.id == threadId);
    if (index == -1) {
      throw Exception('Thread tidak ditemukan');
    }

    final newComment = ForumCommentModel(
      id: 'comment_${DateTime.now().millisecondsSinceEpoch}',
      threadId: threadId,
      authorName: authorName,
      authorAvatar: authorAvatar,
      authorLevel: authorLevel,
      content: content.trim(),
      imageUrl: imageUrl,
      likes: 0,
      userLiked: false,
      createdAt: DateTime.now(),
    );

    final thread = _threads[index];
    final updatedComments = List<ForumCommentModel>.from(thread.comments)..add(newComment);
    _threads[index] = thread.copyWith(
      comments: updatedComments,
      commentCount: updatedComments.length,
    );

    await _persist();
    return newComment;
  }

  Future<void> toggleVote(String threadId, int direction) async {
    await _init();
    final index = _threads.indexWhere((t) => t.id == threadId);
    if (index == -1) return;

    final thread = _threads[index];
    int currentVote = thread.userVote;
    int upvotes = thread.upvotes;

    if (currentVote == direction) {
      // Batal vote
      upvotes -= direction;
      currentVote = 0;
    } else {
      // Ganti vote (misal dari downvote ke upvote atau netral ke upvote)
      upvotes = upvotes - currentVote + direction;
      currentVote = direction;
    }

    _threads[index] = thread.copyWith(
      upvotes: upvotes < 0 ? 0 : upvotes,
      userVote: currentVote,
    );
    await _persist();
  }

  Future<void> toggleCommentLike(String threadId, String commentId) async {
    await _init();
    final threadIndex = _threads.indexWhere((t) => t.id == threadId);
    if (threadIndex == -1) return;

    final thread = _threads[threadIndex];
    final commentIndex = thread.comments.indexWhere((c) => c.id == commentId);
    if (commentIndex == -1) return;

    final comment = thread.comments[commentIndex];
    final newLiked = !comment.userLiked;
    final newLikes = newLiked ? comment.likes + 1 : (comment.likes > 0 ? comment.likes - 1 : 0);

    final updatedComments = List<ForumCommentModel>.from(thread.comments);
    updatedComments[commentIndex] = ForumCommentModel(
      id: comment.id,
      threadId: comment.threadId,
      authorName: comment.authorName,
      authorAvatar: comment.authorAvatar,
      authorLevel: comment.authorLevel,
      content: comment.content,
      likes: newLikes,
      userLiked: newLiked,
      createdAt: comment.createdAt,
    );

    _threads[threadIndex] = thread.copyWith(comments: updatedComments);
    await _persist();
  }
}
