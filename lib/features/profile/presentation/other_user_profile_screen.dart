import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_view/photo_view.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/providers/auth_provider.dart';
import '../../../shared/widgets/decorated_avatar.dart';
import '../../../shared/widgets/calm_gif.dart';
import '../../../shared/widgets/glass_container.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/user_profile_card_modal.dart';
import '../../../core/services/user_decor_resolver.dart';
import '../../anime/data/anime_repository.dart';
import '../../anime/presentation/anime_detail_screen.dart';
import '../../comic/data/comic_repository.dart';
import '../../comic/presentation/comic_detail_screen.dart';
import '../../chat/presentation/chat_screen.dart';
import '../../auth/data/models/user_model.dart';
import '../data/profile_repository.dart';
import '../data/models/friendship_model.dart';
import '../data/models/user_activity_model.dart';
import '../data/models/profile_font_model.dart';
import 'edit_profile_screen.dart';
import 'friend_requests_screen.dart';
import '../../anime/data/models/genre_role_model.dart';
import '../../anime/presentation/widgets/genre_role_widgets.dart';
import '../../gamification/presentation/widgets/level_xp_card.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../shared/widgets/moko_dialogs.dart';

class OtherUserProfileScreen extends StatefulWidget {
  final String username;
  final UserModel? initialUser;

  const OtherUserProfileScreen({
    super.key,
    required this.username,
    this.initialUser,
  });

  @override
  State<OtherUserProfileScreen> createState() => _OtherUserProfileScreenState();
}

class _OtherUserProfileScreenState extends State<OtherUserProfileScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  UserModel? _user;
  FriendshipInfo? _friendship;
  bool _isLoadingFriendship = true;
  bool _isFriendActionLoading = false;

 // Stats sama seperti di Profile Card sebelumnya
  int _watchCount = 0;
  int _comicReadCount = 0;
  int _bookmarkCount = 0;
  String _watchDuration = '';
  int _friendCount = 0;
  GenreRoleItem? _equippedGenreRole;

 // Filter bookmark / favorit (0: Semua, 1: Anime, 2: Komik)
  int _favoriteFilterIndex = 0;

 // Activities
  List<UserAnimeFavorite> _animeFavorites = [];
  List<UserComicFavorite> _comicFavorites = [];
  bool _isLoadingFavorites = true;

  List<UserCommentItem> _comments = [];
  bool _isLoadingComments = true;

  List<UserChatItem> _chats = [];
  bool _isLoadingChats = true;

  bool get _isMe {
    try {
      final auth = context.read<AuthProvider>();
      return auth.currentUser?.username.toLowerCase() == widget.username.toLowerCase();
    } catch (_) {
      return false;
    }
  }

  Future<void> _removeProfileFavoriteItem({required int id, required String title, required String type}) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => MokoAlertDialog(
        title: Text('Hapus $type Disukai?'),
        content: Text('Yakin ingin menghapus "$title" dari daftar anime/komik favorit di profil kamu?'),
        actions: [
          MokoDialogAction(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          MokoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final ok = await ProfileRepository.instance.deleteProfileLiked(id);
      if (ok) {
        _loadFavorites();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('"$title" dihapus dari profil'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _user = widget.initialUser;
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    _loadUserProfileAndStats();
    _loadFriendshipStatus();
    _loadFavorites();
    _loadComments();
    _loadChats();
    _loadFriendsCount();
    _loadGenreRole();
  }

  static String _formatSecondsToHuman(int seconds) {
    if (seconds <= 0) return '';
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}j ${m}m';
    if (h > 0) return '${h}j';
    return '${m}m';
  }

  Future<void> _loadUserProfileAndStats() async {
    final targetUsername = widget.username;
    try {
      final user = await ProfileRepository.instance.byUsername(targetUsername);
      if (mounted) {
        setState(() => _user = user);
      }
    } catch (_) {}

    int watchCount = 0;
    int bookmarkCount = 0;
    String watchDuration = '';
    int comicReadCount = 0;

  // 1. Fetch public YLnime user stats
    try {
      final ylnimeStatsData = await AnimeRepository.instance.ylnimeUserStats(targetUsername);
      final s = (ylnimeStatsData['stats'] is Map)
          ? ylnimeStatsData['stats'] as Map
          : ylnimeStatsData;

      if (s.isNotEmpty) {
        bookmarkCount = (s['total_bookmarks'] as num?)?.toInt() ??
            (s['bookmarks'] as num?)?.toInt() ??
            0;
        watchCount = (s['total_watched'] as num?)?.toInt() ??
            (s['total_history'] as num?)?.toInt() ??
            (s['total_unique_anime'] as num?)?.toInt() ??
            (s['completed'] as num?)?.toInt() ??
            0;
        final dur = s['total_watch_duration_formatted'] ?? s['total_time_formatted'];
        if (dur != null && dur.toString().isNotEmpty && dur.toString() != '0s') {
          watchDuration = dur.toString();
        } else if (s['total_time'] != null && (s['total_time'] as num) > 0) {
          watchDuration = _formatSecondsToHuman((s['total_time'] as num).toInt());
        } else if (s['total_watch_duration'] != null && (s['total_watch_duration'] as num) > 0) {
          watchDuration = _formatSecondsToHuman((s['total_watch_duration'] as num).toInt());
        }
      }
    } catch (_) {}

  // 2. Fetch public Komik reading stats
    try {
      final comicData = await ComicRepository.instance.publicStats(targetUsername);
      final cd = (comicData.containsKey('data') && comicData['data'] is Map)
          ? comicData['data'] as Map
          : comicData;
      if (cd.isNotEmpty) {
        comicReadCount = (cd['total_history'] as num?)?.toInt() ??
            (cd['unique_comics_read'] as num?)?.toInt() ??
            0;
        final cBm = (cd['total_bookmarks'] as num?)?.toInt() ?? 0;
        bookmarkCount += cBm;
      }
    } catch (_) {}

  // 3. Authenticated self fallback: raw history & bookmarks
    if (_isSelf) {
      try {
        final rawHistory = await AnimeRepository.instance.getWatchHistoryRaw(limit: 100);
        if (rawHistory != null && rawHistory['stats'] is Map) {
          final hs = rawHistory['stats'] as Map;
          final rawCount = (hs['total_unique_anime'] as num?)?.toInt() ??
              (hs['total_entries'] as num?)?.toInt() ??
              0;
          if (rawCount > watchCount) watchCount = rawCount;
          final rawDur = hs['total_watch_time_formatted']?.toString();
          if (rawDur != null && rawDur.isNotEmpty && rawDur != '0s') {
            watchDuration = rawDur;
          }
        }
      } catch (_) {}

      if (comicReadCount == 0) {
        try {
          final cHist = await ComicRepository.instance.readHistory();
          comicReadCount = cHist.length;
        } catch (_) {}
      }

      if (bookmarkCount == 0) {
        try {
          final bms = await AnimeRepository.instance.bookmarks();
          final cBms = await ComicRepository.instance.bookmarks();
          bookmarkCount = bms.length + cBms.length;
        } catch (_) {}
      }
    }

  // 4. Generic stats fallback
    if (watchCount == 0 || comicReadCount == 0 || bookmarkCount == 0) {
      try {
        final genericStats = await ProfileRepository.instance.stats(targetUsername);
        if (watchCount == 0) {
          watchCount = (genericStats['total_anime_watched'] as num?)?.toInt() ??
              (genericStats['total_episodes_watched'] as num?)?.toInt() ??
              (genericStats['anime_watched'] as num?)?.toInt() ??
              (genericStats['total_watched'] as num?)?.toInt() ??
              0;
        }
        if (comicReadCount == 0) {
          comicReadCount = (genericStats['comics_read'] as num?)?.toInt() ??
              (genericStats['total_comic_read'] as num?)?.toInt() ??
              0;
        }
        if (bookmarkCount == 0) {
          bookmarkCount = (genericStats['bookmarks_count'] as num?)?.toInt() ??
              (genericStats['total_bookmarks'] as num?)?.toInt() ??
              0;
        }
        if (watchDuration.isEmpty && genericStats['total_watch_time'] != null && (genericStats['total_watch_time'] as num) > 0) {
          watchDuration = _formatSecondsToHuman((genericStats['total_watch_time'] as num).toInt());
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _watchCount = watchCount;
        _comicReadCount = comicReadCount;
        _bookmarkCount = bookmarkCount;
        _watchDuration = watchDuration;
      });
    }
  }

  Future<void> _loadFriendshipStatus() async {
    if (_isSelf) {
      if (mounted) {
        setState(() {
          _friendship = FriendshipInfo(status: FriendStatus.self);
          _isLoadingFriendship = false;
        });
      }
      return;
    }
    try {
      final info = await ProfileRepository.instance.getFriendStatus(widget.username);
      if (mounted) {
        setState(() {
          _friendship = info;
          _isLoadingFriendship = false;
          final raw = info.raw;
          if (raw != null) {
            final fc = (raw['friends_count'] ?? raw['total_friends'] ?? raw['total']) as num?;
            if (fc != null && fc.toInt() > _friendCount) {
              _friendCount = fc.toInt();
            }
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingFriendship = false);
      }
    }
  }

  Future<void> _loadFriendsCount() async {
    try {
      final friends = await ProfileRepository.instance.getFriendsList(username: widget.username);
      if (mounted) {
        setState(() {
          _friendCount = friends.length;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadGenreRole() async {
    final cached = UserDecorResolver.instance.get(widget.username);
    if (cached?.genreRole != null) {
      if (mounted) setState(() => _equippedGenreRole = cached!.genreRole);
    }
    try {
      final summary = await AnimeRepository.instance.getUserGenreRoles(widget.username);
      final role = summary.primaryRole ??
          summary.pinnedRole ??
          (summary.roles.isNotEmpty ? summary.roles.first : null);
      if (mounted && role != null) {
        setState(() => _equippedGenreRole = role);
      }
    } catch (_) {}
  }

  Future<void> _loadFavorites() async {
    try {
      final res = await ProfileRepository.instance.getUserFavorites(widget.username);
      var anime = res['anime'] as List<UserAnimeFavorite>? ?? [];
      var comics = res['comics'] as List<UserComicFavorite>? ?? [];

   // Fallback untuk akun sendiri: jika belum ada item pilihan disukai, tampilkan bookmark pengguna
      if (anime.isEmpty && comics.isEmpty && _isSelf) {
        try {
          final animeBms = await AnimeRepository.instance.bookmarks();
          anime = animeBms
              .map(
                (b) => UserAnimeFavorite(
                  id: int.tryParse(b.id) ?? 0,
                  animeId: b.id,
                  title: b.title,
                  thumbnail: b.thumb,
                  type: 'ylnime',
                  isProfileLiked: false,
                ),
              )
              .where((e) => e.title.isNotEmpty)
              .toList();
        } catch (_) {}

        try {
          final comicBms = await ComicRepository.instance.bookmarks();
          comics = comicBms
              .map(
                (c) => UserComicFavorite(
                  id: int.tryParse(c.slug) ?? 0,
                  slug: c.slug,
                  title: c.title,
                  thumbnail: c.thumb,
                  isProfileLiked: false,
                ),
              )
              .where((e) => e.title.isNotEmpty)
              .toList();
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _animeFavorites = anime;
          _comicFavorites = comics;
          _isLoadingFavorites = false;
     // Sync bookmark count jika lebih akurat dari list aktual
          if (anime.length + comics.length > _bookmarkCount) {
            _bookmarkCount = anime.length + comics.length;
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingFavorites = false);
    }
  }

  Future<void> _loadComments() async {
    try {
      final res = await ProfileRepository.instance.getUserComments(widget.username);
      if (mounted) {
        setState(() {
          _comments = res;
          _isLoadingComments = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingComments = false);
    }
  }

  Future<void> _loadChats() async {
    try {
      final res = await ProfileRepository.instance.getUserChats(widget.username);
      if (mounted) {
        setState(() {
          _chats = res;
          _isLoadingChats = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingChats = false);
    }
  }

  bool get _isSelf {
    final currentUsername = context.read<AuthProvider>().user?.username;
    if (currentUsername != null &&
        currentUsername.toLowerCase() == widget.username.toLowerCase()) {
      return true;
    }
    return _friendship?.status == FriendStatus.self;
  }

  ProfileFontModel? get _effectiveFontModel {
    final user = _user;
    final cached = UserDecorResolver.instance.get(widget.username);
    return user?.profileFontData ??
        cached?.profileFontData ??
        ProfileFontModel.fromKey(user?.profileFont);
  }

  TextStyle _heroTextStyle(
    ProfileFontModel? fontModel, {
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    if (fontModel != null) {
      return fontModel.textStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
      );
    }
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

 // ─── FRIENDSHIP ACTIONS ───

  Future<void> _showAddFriendDialog() async {
    final msgCtrl = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    try {
      await showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => MokoAlertDialog(
        title: const Text('Kirim Permintaan Teman'),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            children: [
              Text(
                'Kirim permintaan berteman ke @${widget.username}. Kamu juga bisa menambahkan pesan perkenalan singkat.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              CupertinoTextField(
                controller: msgCtrl,
                placeholder: 'Halo! Salam kenal ya...',
                style: TextStyle(color: isDark ? Colors.white : AppColors.ink, fontSize: 13),
                maxLines: 2,
                maxLength: 100,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.1) : AppColors.ink.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
                ),
                cursorColor: AppColors.primary,
              ),
            ],
          ),
        ),
        actions: [
          MokoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          MokoDialogAction(
            isDefaultAction: true,
            onPressed: () async {
              final message = msgCtrl.text;
              Navigator.pop(ctx);
              await _sendFriendRequest(message);
            },
            child: const Text('Kirim'),
          ),
        ],
      ),
      );
    } finally {
   // Tunggu animasi tutup dialog selesai sebelum dispose controller.
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 350), msgCtrl.dispose),
      );
    }
  }

  Future<void> _sendFriendRequest(String message) async {
    setState(() => _isFriendActionLoading = true);
    HapticFeedback.mediumImpact();
    try {
      final res = await ProfileRepository.instance.sendFriendRequest(
        widget.username,
        message: message,
      );
      if (res['success'] == true) {
        _showToast(res['message']?.toString() ?? 'Permintaan teman berhasil dikirim!');
        await _loadFriendshipStatus();
      } else {
        _showToast(res['error']?.toString() ?? 'Gagal mengirim permintaan');
      }
    } catch (_) {
      _showToast('Terjadi kesalahan saat mengirim permintaan');
    } finally {
      if (mounted) setState(() => _isFriendActionLoading = false);
    }
  }

  Future<void> _acceptFriendRequest() async {
    final reqId = _friendship?.requestId;
    if (reqId == null) return;
    setState(() => _isFriendActionLoading = true);
    HapticFeedback.mediumImpact();
    try {
      final success = await ProfileRepository.instance.acceptFriendRequest(reqId);
      if (success) {
        _showToast('Permintaan pertemanan diterima! Sekarang kalian berteman 🎉');
        await _loadFriendshipStatus();
        _loadFriendsCount();
      } else {
        _showToast('Gagal menerima permintaan');
      }
    } catch (_) {
      _showToast('Terjadi kesalahan');
    } finally {
      if (mounted) setState(() => _isFriendActionLoading = false);
    }
  }

  Future<void> _rejectFriendRequest() async {
    final reqId = _friendship?.requestId;
    if (reqId == null) return;
    setState(() => _isFriendActionLoading = true);
    try {
      final success = await ProfileRepository.instance.rejectFriendRequest(reqId);
      if (success) {
        _showToast('Permintaan pertemanan ditolak');
        await _loadFriendshipStatus();
      }
    } catch (_) {
      _showToast('Terjadi kesalahan');
    } finally {
      if (mounted) setState(() => _isFriendActionLoading = false);
    }
  }

  Future<void> _cancelFriendRequest() async {
    final reqId = _friendship?.requestId;
    if (reqId == null) return;
    setState(() => _isFriendActionLoading = true);
    try {
      final success = await ProfileRepository.instance.cancelFriendRequest(reqId);
      if (success) {
        _showToast('Permintaan pertemanan dibatalkan');
        await _loadFriendshipStatus();
      }
    } catch (_) {
      _showToast('Terjadi kesalahan');
    } finally {
      if (mounted) setState(() => _isFriendActionLoading = false);
    }
  }

  void _showFriendsMenu() {
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => MokoActionSheet(
        title: Text('Pertemanan dengan @${widget.username}'),
        actions: [
          MokoActionSheetAction(
            onPressed: () {
              Navigator.pop(ctx);
              _navigateToChatWithMention();
            },
            child: const Text('Kirim Pesan / Obrolan'),
          ),
          MokoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(ctx);
              _confirmUnfriend();
            },
            child: const Text('Hapus Teman (Unfriend)'),
          ),
        ],
        cancelButton: MokoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Tutup'),
        ),
      ),
    );
  }

  void _confirmUnfriend() {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => MokoAlertDialog(
        title: const Text('Hapus Pertemanan?'),
        content: Text('Apakah kamu yakin ingin menghapus @${widget.username} dari daftar teman?'),
        actions: [
          MokoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          MokoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() => _isFriendActionLoading = true);
              try {
                final success = await ProfileRepository.instance.unfriend(widget.username);
                if (success) {
                  _showToast('Berhasil menghapus teman');
                  await _loadFriendshipStatus();
                  _loadFriendsCount();
                }
              } catch (_) {
                _showToast('Gagal menghapus teman');
              } finally {
                if (mounted) setState(() => _isFriendActionLoading = false);
              }
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  void _navigateToChatWithMention() {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => ChatScreen(initialText: '@${widget.username} '),
      ),
    );
  }

  void _handleFriendsStatTap() {
    HapticFeedback.selectionClick();
    if (_isMe) {
      Navigator.push(
        context,
        CupertinoPageRoute(builder: (_) => const FriendRequestsScreen()),
      ).then((_) => _loadFriendsCount());
    } else {
      _showOtherUserFriendsModal();
    }
  }

  void _showOtherUserFriendsModal() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fontModel = _effectiveFontModel;
    final bgColor = isDark ? AppColors.darkSurface : Colors.white;
    final textPrimary = isDark ? Colors.white : AppColors.ink;
    final textSecondary = isDark ? Colors.white60 : AppColors.ink54;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.75,
          ),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppMetrics.sheetRadius)),
            border: Border.all(
              color: isDark ? Colors.white12 : AppColors.ink12,
              width: 0.8,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : AppColors.ink26,
                  borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(CupertinoIcons.person_2_fill, size: 20, color: textPrimary),
                        const SizedBox(width: 8),
                        Text(
                          'Daftar Teman',
                          style: _heroTextStyle(
                            fontModel,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '$_friendCount teman',
                      style: _heroTextStyle(
                        fontModel,
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                thickness: 0.5,
                color: isDark ? Colors.white12 : AppColors.ink12,
              ),
              Expanded(
                child: FutureBuilder<List<FriendUserItem>>(
                  future: ProfileRepository.instance.getFriendsList(username: widget.username),
                  builder: (fCtx, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CupertinoActivityIndicator());
                    }
                    final friends = snapshot.data ?? [];
                    if (friends.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.person_2, size: 40, color: textSecondary),
                              const SizedBox(height: 10),
                              Text(
                                'Belum Memiliki Teman',
                                style: _heroTextStyle(
                                  fontModel,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '@${widget.username} belum memiliki teman yang terhubung.',
                                textAlign: TextAlign.center,
                                style: _heroTextStyle(
                                  fontModel,
                                  fontSize: 12,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: friends.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        thickness: 0.5,
                        color: isDark ? Colors.white12 : AppColors.ink12,
                      ),
                      itemBuilder: (lCtx, idx) {
                        final f = friends[idx];
                        final authUser = context.read<AuthProvider>().user;
                        final isSelfFriend = authUser != null &&
                            f.username.toLowerCase() == authUser.username.toLowerCase();
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          leading: DecoratedAvatar(
                            avatarUrl: f.avatarUrl,
                            decorationUrl: f.avatarDecorationUrl,
                            radius: 20,
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  f.username,
                                  style: _heroTextStyle(
                                    fontModel,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isSelfFriend) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.white12 : AppColors.ink.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                                  ),
                                  child: Text(
                                    'Anda',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                              if (f.verifiedBadge) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  CupertinoIcons.checkmark_seal_fill,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                              ],
                            ],
                          ),
                          subtitle: f.bio != null && f.bio!.isNotEmpty
                              ? Text(
                                  f.bio!,
                                  style: _heroTextStyle(
                                    fontModel,
                                    fontSize: 11,
                                    color: textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                )
                              : null,
                          trailing: Icon(CupertinoIcons.chevron_forward, size: 14, color: textSecondary),
                          onTap: () {
                            Navigator.pop(ctx);
                            if (!isSelfFriend) {
                              Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (_) => OtherUserProfileScreen(username: f.username),
                                ),
                              );
                            }
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showToast(String msg) {
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: TextStyle(color: isDark ? AppColors.ink : Colors.white),
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        backgroundColor: isDark ? Colors.white : AppColors.darkSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppMetrics.tileRadius)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    final fontModel = _effectiveFontModel;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.ink : AppColors.lightBackground;

    return Scaffold(
      backgroundColor: bgColor,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverToBoxAdapter(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
         // 1. Full Cover Image Header (180px, sama seperti Profil sendiri)
                  SizedBox(
                    height: 180,
                    width: double.infinity,
                    child: _buildCoverHeader(user, isDark),
                  ),

         // 2. Profile Details & Bento Card overlapping cover naturally
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 145),
                      _buildProfileInfoAndActions(user, fontModel, isDark),
                    ],
                  ),

         // 3. "Sampul" badge bottom-right (sama seperti Profil sendiri)
                  if (user?.coverUrl != null && user!.coverUrl!.isNotEmpty)
                    Positioned(
                      bottom: 48,
                      right: 14,
                      child: _buildCoverBadge(user.coverUrl!),
                    ),

         // 4. Floating top bar action buttons (Back & Chat)
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 8,
                    left: 14,
                    right: 14,
                    child: Row(
                      children: [
                        _buildCoverActionButton(
                          icon: CupertinoIcons.chevron_back,
                          onTap: () => Navigator.pop(context),
                        ),
                        const Spacer(),
                        if (!_isSelf)
                          _buildCoverActionButton(
                            icon: CupertinoIcons.chat_bubble_2_fill,
                            onTap: _navigateToChatWithMention,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _SliverTabBarDelegate(
                TabBar(
                  controller: _tabController,
                  indicatorColor: isDark ? Colors.white : AppColors.ink,
                  indicatorWeight: 2.5,
                  labelColor: isDark ? Colors.white : AppColors.ink,
                  unselectedLabelColor: isDark ? Colors.white38 : AppColors.ink38,
                  labelStyle: _heroTextStyle(fontModel, fontWeight: FontWeight.bold, fontSize: 13),
                  tabs: [
                    Tab(
                      icon: const Icon(CupertinoIcons.heart_fill, size: 18),
                      text: (_animeFavorites.length + _comicFavorites.length > 0)
                          ? 'Disukai (${_animeFavorites.length + _comicFavorites.length})'
                          : 'Disukai',
                    ),
                    Tab(
                      icon: const Icon(CupertinoIcons.bubble_left_bubble_right_fill, size: 18),
                      text: 'Komentar (${_comments.length})',
                    ),
                    Tab(
                      icon: const Icon(CupertinoIcons.quote_bubble_fill, size: 18),
                      text: 'Chat (${_chats.length})',
                    ),
                  ],
                ),
                backgroundColor: bgColor,
              ),
            ),
          ];
        },
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildFavoritesTab(fontModel, isDark),
            _buildCommentsTab(fontModel, isDark),
            _buildChatsTab(fontModel, isDark),
          ],
        ),
      ),
    );
  }

 // ─── COVER HEADER (180PX SMOOTH BLEND) ───

 // Tombol lingkaran di atas cover — gaya identik _buildIosActionButton(onCover: true)
 // pada ProfileScreen agar header profil publik konsisten dengan profil sendiri.
  Widget _buildCoverActionButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 44,
      height: 44,
      margin: const EdgeInsets.only(right: 10),
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        onPressed: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.ink.withValues(alpha: 0.55),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35),
              width: 1.0,
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.ink26,
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: Center(
            child: Icon(icon, size: 20, color: Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _buildCoverBadge(String coverImage) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      onPressed: () => _viewFullCover(coverImage),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.darkSurfaceRaised80,
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: AppColors.ink26,
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(CupertinoIcons.eye_fill, size: 12, color: Colors.white),
            SizedBox(width: 4),
            Text(
              'Sampul',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _viewFullCover(String coverUrl) {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => Scaffold(
          backgroundColor: AppColors.darkBackground,
          appBar: AppBar(
            backgroundColor: AppColors.darkBackground,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(CupertinoIcons.xmark, color: Colors.white),
              onPressed: () => Navigator.pop(ctx),
            ),
            title: const Text(
              'Foto Sampul',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          body: Center(
            child: (coverUrl.toLowerCase().contains('.gif') || coverUrl.toLowerCase().contains('.webp'))
                ? CalmGif(
                    source: coverUrl,
                    fit: BoxFit.contain,
                    errorWidget: Image.network(
                      coverUrl,
                      fit: BoxFit.contain,
                      cacheWidth: 800,
                      errorBuilder: (_, __, ___) => const Center(
                        child: Icon(CupertinoIcons.photo, color: Colors.white54, size: 48),
                      ),
                    ),
                  )
                : PhotoView(
                    imageProvider: NetworkImage(coverUrl),
                    minScale: PhotoViewComputedScale.contained,
                    maxScale: PhotoViewComputedScale.covered * 3.0,
                    backgroundDecoration: const BoxDecoration(color: AppColors.darkBackground),
                    loadingBuilder: (_, __) => const Center(
                      child: CupertinoActivityIndicator(color: Colors.white),
                    ),
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(CupertinoIcons.photo, color: Colors.white54, size: 48),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoverHeader(UserModel? user, bool isDark) {
    final coverUrl = user?.coverUrl;

    return Stack(
      clipBehavior: Clip.none,
      children: [
    // Cover Photo (tap untuk lihat penuh, sama seperti Profil sendiri)
        Positioned.fill(
          child: coverUrl != null && coverUrl.isNotEmpty
              ? GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _viewFullCover(coverUrl),
                  child: CalmGif(
                    source: coverUrl,
                    fit: BoxFit.cover,
                    errorWidget: _defaultCoverWidget(isDark),
                  ),
                )
              : _defaultCoverWidget(isDark),
        ),
    // Smooth gradient fade di bagian bawah cover (90px, sama seperti Profil sendiri)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 90,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    isDark ? AppColors.ink.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.5),
                    isDark ? AppColors.ink : AppColors.lightBackground,
                  ],
                  stops: const [0.0, 0.6, 1.0],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _defaultCoverWidget(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurfaceAlt,
      ),
      child: Center(
        child: Icon(
          CupertinoIcons.sparkles,
          size: 48,
          color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.15),
        ),
      ),
    );
  }

 // ─── PROFILE INFO & BENTO GLASS CARD ───

  Widget _buildProfileInfoAndActions(UserModel? user, ProfileFontModel? fontModel, bool isDark) {
    final rawDisplayName = user?.displayName?.isNotEmpty == true
        ? user!.displayName!
        : (user?.username ?? widget.username);
    final role = user?.role ?? 'Member';
    final bio = user?.bio ?? '';
    final avatarUrl = user?.avatarUrl;
    final decorUrl = user?.avatarDecorationUrl;
    final bdayTagText = _formatBirthdayTag(user);
    final loc = user?.location?.trim();
    final hasLocation = loc != null && loc.isNotEmpty;
    final web = user?.website?.trim();
    final hasWebsite = web != null && web.isNotEmpty;
    final totalLikes = _animeFavorites.length + _comicFavorites.length;
    final likedCount = totalLikes > 0 ? totalLikes : _bookmarkCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
    // ── 1. Hero Bento Card (Overlaps Cover naturally without negative offset) ──────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: GlassContainer(
            borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
            blur: 0,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : AppColors.ink.withValues(alpha: 0.08),
              width: AppMetrics.borderWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
        // Row: Avatar + User Details
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: DecoratedAvatar(
                          radius: 38,
                          avatarUrl: avatarUrl,
                          decorationUrl: decorUrl,
                          decorationCode: user?.avatarDecorationCode,
                          decorationScale: user?.avatarDecorationScale ?? 1.0,
                          offsetX: user?.avatarDecorationOffsetX ?? 0,
                          offsetY: user?.avatarDecorationOffsetY ?? 0,
                          fallbackName: rawDisplayName,
                          borderWidth: (decorUrl != null && decorUrl.isNotEmpty) ||
                                  (user?.avatarDecorationCode != null && user!.avatarDecorationCode!.isNotEmpty)
                              ? 0.0
                              : 2.5,
                          borderColor: isDark ? AppColors.darkSurfaceAlt : Colors.white,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
              // Display Name + Badges
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    rawDisplayName,
                                    style: _heroTextStyle(
                                      fontModel,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.4,
                                      color: isDark ? Colors.white : AppColors.darkSurface,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (user?.verifiedBadge == true) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    CupertinoIcons.checkmark_seal_fill,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                ],
                                if (user?.isAdmin == true) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightSurfaceAlt,
                                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                                      border: Border.all(
                                        color: isDark ? Colors.white24 : AppColors.ink12,
                                        width: 0.6,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(CupertinoIcons.shield_lefthalf_fill, size: 9, color: isDark ? Colors.white : AppColors.ink),
                                        const SizedBox(width: 3),
                                        Text(
                                          'ADMIN',
                                          style: _heroTextStyle(
                                            fontModel,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                            color: isDark ? Colors.white : AppColors.ink,
                                            letterSpacing: 0.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),

                            const SizedBox(height: 6),

              // Metadata row: @username & chips
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    Clipboard.setData(ClipboardData(text: user?.username ?? widget.username));
                                    _showToast('Username @${user?.username ?? widget.username} disalin!');
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                                    decoration: BoxDecoration(
                                      color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.07),
                                      borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                                      border: Border.all(color: isDark ? Colors.white12 : AppColors.ink12, width: 0.6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(CupertinoIcons.at, size: 12, color: isDark ? Colors.white60 : AppColors.ink45),
                                        const SizedBox(width: 3),
                                        Text(
                                          user?.username ?? widget.username,
                                          style: _heroTextStyle(
                                            fontModel,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: isDark ? Colors.white70 : AppColors.ink87,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(CupertinoIcons.doc_on_doc, size: 10, color: isDark ? Colors.white38 : AppColors.ink38),
                                      ],
                                    ),
                                  ),
                                ),

                // Role Badge (gaya pill sama seperti badge ADMIN di Profil sendiri)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightSurfaceAlt,
                                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                                    border: Border.all(color: isDark ? Colors.white24 : AppColors.ink12, width: 0.6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(CupertinoIcons.shield_lefthalf_fill, size: 9, color: isDark ? Colors.white : AppColors.ink),
                                      const SizedBox(width: 3),
                                      Text(
                                        role.toUpperCase(),
                                        style: _heroTextStyle(
                                          fontModel,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: isDark ? Colors.white : AppColors.ink,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                if (_equippedGenreRole != null)
                                  GenreRoleBadge(
                                    role: _equippedGenreRole!,
                                    compact: true,
                                    isDark: isDark,
                                    onTap: () {
                                      showGenreRoleDetailModal(
                                        context,
                                        _equippedGenreRole!,
                                        isDark: isDark,
                                        onEquipChanged: _loadAll,
                                      );
                                    },
                                  ),

                                if (hasLocation)
                                  _buildMetaTag(
                                    icon: CupertinoIcons.location_solid,
                                    label: loc,
                                    isDark: isDark,
                                    fontModel: fontModel,
                                  ),

                                if (hasWebsite)
                                  GestureDetector(
                                    onTap: () async {
                                      HapticFeedback.selectionClick();
                                      var target = web;
                                      if (!target.startsWith('http://') && !target.startsWith('https://')) {
                                        target = 'https://$target';
                                      }
                                      final uri = Uri.tryParse(target);
                                      if (uri != null && await canLaunchUrl(uri)) {
                                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                                      }
                                    },
                                    child: _buildMetaTag(
                                      icon: CupertinoIcons.link,
                                      label: web,
                                      isDark: isDark,
                                      fontModel: fontModel,
                                    ),
                                  ),

                                if (bdayTagText != null)
                                  _buildMetaTag(
                                    icon: _isBirthdayToday(user) ? CupertinoIcons.gift_fill : CupertinoIcons.gift,
                                    label: bdayTagText,
                                    isDark: isDark,
                                    fontModel: fontModel,
                                    isFestive: _isBirthdayToday(user),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

         // Bio Container
                  if (bio.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                        border: Border.all(
                          color: isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.ink.withValues(alpha: 0.05),
                          width: AppMetrics.borderWidth,
                        ),
                      ),
                      child: Text(
                        bio,
                        style: _heroTextStyle(
                          fontModel,
                          fontSize: 13,
                          color: isDark ? Colors.white70 : AppColors.darkDivider,
                          height: 1.35,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

         // Action Buttons row inside Hero Card
                  _buildBentoActionButtons(fontModel, isDark),
                ],
              ),
            ),
          ),

    // ── 2. Bento Statistics Grid ──────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            children: [
       // Row 1: Anime Ditonton & Komik Dibaca (2 wide cards)
              Row(
                children: [
                  Expanded(
                    child: _buildBentoStatCard(
                      icon: CupertinoIcons.play_circle_fill,
                      accentColor: AppColors.primary,
                      value: '$_watchCount',
                      label: 'Anime Ditonton',
                      subtitle: 'Riwayat tontonan',
                      isDark: isDark,
                      fontModel: fontModel,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (_tabController.length > 0) {
                          _tabController.animateTo(0);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildBentoStatCard(
                      icon: CupertinoIcons.book_fill,
                      accentColor: AppColors.primary,
                      value: '$_comicReadCount',
                      label: 'Komik Dibaca',
                      subtitle: 'Riwayat bacaan',
                      isDark: isDark,
                      fontModel: fontModel,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (_tabController.length > 0) {
                          _tabController.animateTo(0);
                        }
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

       // Row 2: Disukai, Teman, Durasi (3 compact cards)
              Row(
                children: [
                  Expanded(
                    child: _buildBentoCompactStatCard(
                      icon: CupertinoIcons.heart_fill,
                      accentColor: AppColors.primary,
                      value: '$likedCount',
                      label: 'Disukai',
                      isDark: isDark,
                      fontModel: fontModel,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (_tabController.length > 0) {
                          _tabController.animateTo(0);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildBentoCompactStatCard(
                      icon: CupertinoIcons.person_2_fill,
                      accentColor: AppColors.primary,
                      value: '$_friendCount',
                      label: 'Teman',
                      isDark: isDark,
                      fontModel: fontModel,
                      onTap: _handleFriendsStatTap,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildBentoCompactStatCard(
                      icon: CupertinoIcons.bolt_fill,
                      accentColor: AppColors.primary,
                      value: _watchDuration.isNotEmpty ? _formatCompactDuration(_watchDuration) : (user?.role?.toUpperCase() ?? 'AKTIF'),
                      label: _watchDuration.isNotEmpty ? 'Durasi' : 'Status',
                      isDark: isDark,
                      fontModel: fontModel,
                      onTap: () {
                        if (user != null) {
                          HapticFeedback.selectionClick();
                          showUserProfileCard(context, user: user);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

    // ── 3. Level & XP Gamification Card ───────────────────
        if (_user != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: LevelXpCard(user: _user),
          ),
      ],
    );
  }

 // Bento Action Buttons
  Widget _buildBentoActionButtons(ProfileFontModel? fontModel, bool isDark) {
    if (_isLoadingFriendship || _isFriendActionLoading) {
      return const SizedBox(
        height: 48,
        child: Center(child: CupertinoActivityIndicator()),
      );
    }

    if (_isSelf) {
      return BouncyTap(
        scaleDown: 0.96,
        onTap: () {
          final authUser = _user ?? context.read<AuthProvider>().user;
          if (authUser != null) {
            Navigator.push(
              context,
              CupertinoPageRoute(builder: (_) => EditProfileScreen(user: authUser)),
            ).then((_) => _loadUserProfileAndStats());
          }
        },
        child: Container(
          height: 48,
          width: double.infinity,
          decoration: BoxDecoration(
            color: isDark ? Colors.white : AppColors.ink,
            borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
            boxShadow: [
              BoxShadow(
                color: AppColors.ink.withValues(alpha: isDark ? 0.3 : 0.12),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(CupertinoIcons.pencil, size: 14, color: isDark ? AppColors.ink : Colors.white),
              const SizedBox(width: 6),
              Text(
                'Edit Profil',
                style: _heroTextStyle(
                  fontModel,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.ink : Colors.white,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final status = _friendship?.status ?? FriendStatus.none;

    switch (status) {
      case FriendStatus.friends:
        return Row(
          children: [
            Expanded(
              flex: 1,
              child: BouncyTap(
                scaleDown: 0.96,
                onTap: _showFriendsMenu,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightSurfaceAlt,
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    border: Border.all(
                      color: isDark ? Colors.white24 : AppColors.ink12,
                      width: AppMetrics.borderWidth,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.checkmark_seal_fill, size: 16, color: isDark ? AppColors.primary : AppColors.primary),
                      const SizedBox(width: 5),
                      Text(
                        'Berteman',
                        style: _heroTextStyle(
                          fontModel,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : AppColors.ink,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 1,
              child: _buildBentoPillButton(
                icon: CupertinoIcons.chat_bubble_fill,
                label: 'Pesan',
                isDark: isDark,
                fontModel: fontModel,
                onTap: _navigateToChatWithMention,
              ),
            ),
          ],
        );

      case FriendStatus.pendingSent:
        return Row(
          children: [
            Expanded(
              flex: 5,
              child: BouncyTap(
                scaleDown: 0.96,
                onTap: _cancelFriendRequest,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightSurfaceAlt,
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    border: Border.all(
                      color: isDark ? Colors.white24 : AppColors.ink12,
                      width: AppMetrics.borderWidth,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.clock_fill, size: 14, color: isDark ? Colors.white70 : AppColors.ink54),
                      const SizedBox(width: 5),
                      Text(
                        'Menunggu (Batal)',
                        style: _heroTextStyle(
                          fontModel,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : AppColors.ink87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: _buildBentoPillButton(
                icon: CupertinoIcons.at,
                label: 'Mention',
                isDark: isDark,
                fontModel: fontModel,
                onTap: _navigateToChatWithMention,
              ),
            ),
          ],
        );

      case FriendStatus.pendingReceived:
        return Row(
          children: [
            Expanded(
              flex: 5,
              child: BouncyTap(
                scaleDown: 0.96,
                onTap: _acceptFriendRequest,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white : AppColors.ink,
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: isDark ? 0.3 : 0.12),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.person_badge_plus_fill, size: 14, color: isDark ? AppColors.ink : Colors.white),
                      const SizedBox(width: 5),
                      Text(
                        'Terima',
                        style: _heroTextStyle(
                          fontModel,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.ink : Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: _buildBentoPillButton(
                icon: CupertinoIcons.xmark,
                label: 'Tolak',
                isDark: isDark,
                fontModel: fontModel,
                onTap: _rejectFriendRequest,
              ),
            ),
          ],
        );

      case FriendStatus.none:
      default:
        return Row(
          children: [
            Expanded(
              flex: 1,
              child: BouncyTap(
                scaleDown: 0.96,
                onTap: _showAddFriendDialog,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white : AppColors.ink,
                    borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: isDark ? 0.3 : 0.12),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.person_badge_plus_fill, size: 14, color: isDark ? AppColors.ink : Colors.white),
                      const SizedBox(width: 5),
                      Text(
                        'Tambah Teman',
                        style: _heroTextStyle(
                          fontModel,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.ink : Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 1,
              child: _buildBentoPillButton(
                icon: CupertinoIcons.at,
                label: 'Mention',
                isDark: isDark,
                fontModel: fontModel,
                onTap: _navigateToChatWithMention,
              ),
            ),
          ],
        );
    }
  }

  Widget _buildBentoPillButton({
    required IconData icon,
    required String label,
    required bool isDark,
    ProfileFontModel? fontModel,
    required VoidCallback onTap,
  }) {
    return BouncyTap(
      scaleDown: 0.96,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : AppColors.ink.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.14) : AppColors.ink.withValues(alpha: 0.08),
            width: 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: isDark ? Colors.white : AppColors.ink),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: _heroTextStyle(
                  fontModel,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : AppColors.ink,
                  letterSpacing: -0.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

 // Bento Main Stat Card (Row 1) - iOS HIG Inset Card
  Widget _buildBentoStatCard({
    required IconData icon,
    required Color accentColor,
    required String value,
    required String label,
    required String subtitle,
    required bool isDark,
    ProfileFontModel? fontModel,
    required VoidCallback onTap,
  }) {
    return BouncyTap(
      scaleDown: 0.96,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.10) : AppColors.ink.withValues(alpha: 0.08),
            width: AppMetrics.borderWidth,
          ),
          boxShadow: isDark ? null : AppMetrics.lightSoftShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                  ),
                  child: Center(
                    child: Icon(icon, size: 20, color: accentColor),
                  ),
                ),
                Icon(
                  CupertinoIcons.chevron_forward,
                  size: 14,
                  color: isDark ? Colors.white.withValues(alpha: 0.25) : AppColors.ink.withValues(alpha: 0.2),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.darkSurface,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white.withValues(alpha: 0.85) : AppColors.darkDivider,
                letterSpacing: -0.2,
              ),
            ),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white38 : AppColors.lightTextMuted,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }

 // Bento Compact Stat Card (Row 2) - iOS HIG Inset Card
  Widget _buildBentoCompactStatCard({
    required IconData icon,
    required Color accentColor,
    required String value,
    required String label,
    required bool isDark,
    ProfileFontModel? fontModel,
    required VoidCallback onTap,
  }) {
    return BouncyTap(
      scaleDown: 0.96,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.10) : AppColors.ink.withValues(alpha: 0.08),
            width: AppMetrics.borderWidth,
          ),
          boxShadow: isDark ? null : AppMetrics.lightSoftShadow,
        ),
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
              ),
              child: Center(
                child: Icon(icon, size: 18, color: accentColor),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.darkSurface,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white60 : AppColors.lightTextMuted,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatCompactDuration(String raw) {
    if (raw.isEmpty) return '0j';
    if (raw.contains(':')) {
      final parts = raw.split(':');
      final hours = parts.isNotEmpty ? parts[0] : '0';
      return '${hours}j';
    }
    return raw;
  }

 // ─── TAB 1: ANIME & KOMIK DISUKAI (VERTIKAL KE BAWAH) ───

  Widget _buildFavoritesTab(ProfileFontModel? fontModel, bool isDark) {
    if (_isLoadingFavorites) {
      return const Center(child: CupertinoActivityIndicator());
    }

    final totalAnime = _animeFavorites.length;
    final totalComics = _comicFavorites.length;
    final totalAll = totalAnime + totalComics;

    if (totalAll == 0) {
      final isMe = _isMe;
      return _buildEmptyState(
        CupertinoIcons.heart_fill,
        isMe ? 'Belum Ada Favorit Disukai' : 'Belum Ada Favorit Disukai',
        isMe
            ? 'Pamerkan anime dan komik favoritmu di sini! Buka anime atau komik pilihanmu dan ketuk tombol hati "Suka" untuk menampilkannya di profil.'
            : '@${widget.username} belum memilih anime atau komik favorit untuk ditampilkan di profilnya.',
        fontModel,
        isDark,
      );
    }

  // Filter item yang akan dirender ke bawah
    final List<dynamic> itemsToShow = [];
    if (_favoriteFilterIndex == 0) {
      itemsToShow.addAll(_animeFavorites);
      itemsToShow.addAll(_comicFavorites);
    } else if (_favoriteFilterIndex == 1) {
      itemsToShow.addAll(_animeFavorites);
    } else {
      itemsToShow.addAll(_comicFavorites);
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      children: [
    // Filter Chips (Semua, Anime, Komik)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildFilterChip(
                label: 'Semua ($totalAll)',
                icon: CupertinoIcons.sparkles,
                selected: _favoriteFilterIndex == 0,
                fontModel: fontModel,
                isDark: isDark,
                onTap: () => setState(() => _favoriteFilterIndex = 0),
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                label: 'Anime ($totalAnime)',
                icon: CupertinoIcons.film_fill,
                selected: _favoriteFilterIndex == 1,
                fontModel: fontModel,
                isDark: isDark,
                onTap: () => setState(() => _favoriteFilterIndex = 1),
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                label: 'Komik ($totalComics)',
                icon: CupertinoIcons.book_fill,
                selected: _favoriteFilterIndex == 2,
                fontModel: fontModel,
                isDark: isDark,
                onTap: () => setState(() => _favoriteFilterIndex = 2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

    // Grid Kartu Vertikal Disusun Ke Bawah
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 14,
            childAspectRatio: 0.65,
          ),
          itemCount: itemsToShow.length,
          itemBuilder: (ctx, idx) {
            final item = itemsToShow[idx];
            if (item is UserAnimeFavorite) {
              return _buildAnimeBookmarkCard(item, fontModel, isDark);
            } else if (item is UserComicFavorite) {
              return _buildComicBookmarkCard(item, fontModel, isDark);
            }
            return const SizedBox.shrink();
          },
cacheExtent: 400,
),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildFilterChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    required ProfileFontModel? fontModel,
    required bool isDark,
  }) {
    final activeBg = isDark ? Colors.white : AppColors.ink;
    final activeFg = isDark ? AppColors.ink : Colors.white;
    final inactiveBg = isDark ? AppColors.darkSurface : Colors.white;
    final inactiveFg = isDark ? Colors.white60 : AppColors.ink54;

    return BouncyTap(
      scaleDown: 0.94,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: AppMetrics.compactHeight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? activeBg : inactiveBg,
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          border: Border.all(
            color: selected
                ? activeBg
                : (isDark ? Colors.white.withValues(alpha: 0.12) : AppColors.ink.withValues(alpha: 0.08)),
            width: AppMetrics.borderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? activeFg : inactiveFg,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: _heroTextStyle(
                fontModel,
                fontSize: AppMetrics.compactFontSize,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? activeFg : inactiveFg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnimeBookmarkCard(UserAnimeFavorite a, ProfileFontModel? fontModel, bool isDark) {
    final cardBg = isDark ? AppColors.darkSurface : Colors.white;
    final borderColor = isDark ? Colors.white.withValues(alpha: 0.10) : AppColors.ink.withValues(alpha: 0.08);

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => AnimeDetailScreen(animeId: a.animeId),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
          border: Border.all(color: borderColor, width: 0.8),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
       // Poster Anime
              if (a.thumbnail != null && a.thumbnail!.isNotEmpty)
                CalmGif(
                  source: a.thumbnail!,
                  fit: BoxFit.cover,
                )
              else
                Container(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurfaceAlt,
                  child: Icon(CupertinoIcons.film, color: isDark ? Colors.white30 : AppColors.ink26, size: 36),
                ),

       // Gradient Overlay
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.ink.withValues(alpha: 0.1),
                        AppColors.ink.withValues(alpha: 0.4),
                        AppColors.ink.withValues(alpha: 0.95),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),

       // Type Badge (ANIME) - Monochrome Apple Pill
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.ink.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    border: Border.all(color: Colors.white24, width: 0.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(CupertinoIcons.play_circle_fill, size: 10, color: Colors.white),
                      const SizedBox(width: 3),
                      Text(
                        'ANIME',
                        style: _heroTextStyle(
                          fontModel,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

       // Like / Favorite Heart Badge (Top Right)
              Positioned(
                top: 8,
                right: 8,
                child: GestureDetector(
                  onTap: _isMe ? () => _removeProfileFavoriteItem(id: a.id, title: a.title, type: 'Anime') : null,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.7),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white30,
                        width: 0.8,
                      ),
                    ),
                    child: const Icon(
                      CupertinoIcons.heart_fill,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),

       // Title and Info
              Positioned(
                bottom: 8,
                left: 8,
                right: 8,
                child: Text(
                  a.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _heroTextStyle(
                    fontModel,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComicBookmarkCard(UserComicFavorite c, ProfileFontModel? fontModel, bool isDark) {
    final cardBg = isDark ? AppColors.darkSurface : Colors.white;
    final borderColor = isDark ? Colors.white.withValues(alpha: 0.10) : AppColors.ink.withValues(alpha: 0.08);

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => ComicDetailScreen(slug: c.slug),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
          border: Border.all(color: borderColor, width: 0.8),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
       // Poster Komik
              if (c.thumbnail != null && c.thumbnail!.isNotEmpty)
                CalmGif(
                  source: c.thumbnail!,
                  fit: BoxFit.cover,
                )
              else
                Container(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurfaceAlt,
                  child: Icon(CupertinoIcons.book, color: isDark ? Colors.white30 : AppColors.ink26, size: 36),
                ),

       // Gradient Overlay
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.ink.withValues(alpha: 0.1),
                        AppColors.ink.withValues(alpha: 0.4),
                        AppColors.ink.withValues(alpha: 0.95),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),

       // Type Badge (KOMIK) - Monochrome Apple Pill
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.ink.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    border: Border.all(color: Colors.white24, width: 0.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(CupertinoIcons.book_fill, size: 10, color: Colors.white),
                      const SizedBox(width: 3),
                      Text(
                        'KOMIK',
                        style: _heroTextStyle(
                          fontModel,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

       // Like / Favorite Heart Badge (Top Right)
              Positioned(
                top: 8,
                right: 8,
                child: GestureDetector(
                  onTap: _isMe ? () => _removeProfileFavoriteItem(id: c.id, title: c.title, type: 'Komik') : null,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.7),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white30,
                        width: 0.8,
                      ),
                    ),
                    child: const Icon(
                      CupertinoIcons.heart_fill,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),

       // Chapter badge if available
              if (c.chapterNumber != null)
                Positioned(
                  top: 36,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                      border: Border.all(color: Colors.white24, width: 0.5),
                    ),
                    child: Text(
                      'Ch. ${c.chapterNumber}',
                      style: _heroTextStyle(
                        fontModel,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),

       // Title and Info
              Positioned(
                bottom: 8,
                left: 8,
                right: 8,
                child: Text(
                  c.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _heroTextStyle(
                    fontModel,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

 // ─── TAB 2: KOMENTAR ANIME ───

  Widget _buildCommentsTab(ProfileFontModel? fontModel, bool isDark) {
    if (_isLoadingComments) {
      return const Center(child: CupertinoActivityIndicator());
    }

    if (_comments.isEmpty) {
      return _buildEmptyState(
        CupertinoIcons.bubble_left_bubble_right,
        'Belum Ada Komentar',
        '@${widget.username} belum pernah berkomentar di episode anime.',
        fontModel,
        isDark,
      );
    }

    final textPrimary = isDark ? Colors.white : AppColors.ink;
    final textSecondary = isDark ? Colors.white60 : AppColors.ink54;

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _comments.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, idx) {
        final c = _comments[idx];
        return Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(AppMetrics.cardRadius),
              topRight: Radius.circular(AppMetrics.cardRadius),
              bottomLeft: Radius.circular(AppMetrics.smallRadius),
              bottomRight: Radius.circular(AppMetrics.cardRadius),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
       // Header Anime & Episode info
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.play_circle_fill, size: 14, color: textPrimary),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Episode ${c.episodeNumber} • ${c.animeId}',
                            style: _heroTextStyle(
                              fontModel,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (c.createdAt != null)
                    Text(
                      _formatDate(c.createdAt!),
                      style: _heroTextStyle(fontModel, fontSize: 10, color: isDark ? Colors.white38 : AppColors.ink38),
                    ),
                ],
              ),
              const SizedBox(height: 8),

       // Content
              if (c.isSpoiler)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : AppColors.ink).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                    border: Border.all(color: isDark ? Colors.white24 : AppColors.ink26, width: 0.5),
                  ),
                  child: Text('SPOILER', style: TextStyle(fontSize: 10, color: textSecondary, fontWeight: FontWeight.bold)),
                ),
              Text(
                c.content,
                style: _heroTextStyle(fontModel, fontSize: 15, color: isDark ? Colors.white : AppColors.ink87, height: 1.32),
              ),

       // Attached Media
              if (c.mediaUrl != null && c.mediaUrl!.isNotEmpty) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                  child: CalmGif(
                    source: c.mediaUrl!,
                    height: 140,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ],

              const SizedBox(height: 10),
       // Footer Likes & Replies
              Row(
                children: [
                  Icon(CupertinoIcons.heart_fill, size: 14, color: textSecondary),
                  const SizedBox(width: 4),
                  Text('${c.likesCount}', style: _heroTextStyle(fontModel, fontSize: 11, color: textSecondary)),
                  const SizedBox(width: 14),
                  Icon(CupertinoIcons.reply, size: 14, color: textSecondary),
                  const SizedBox(width: 4),
                  Text('${c.repliesCount}', style: _heroTextStyle(fontModel, fontSize: 11, color: textSecondary)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

 // ─── TAB 3: CHAT KOMUNITAS ───

  Widget _buildChatsTab(ProfileFontModel? fontModel, bool isDark) {
    if (_isLoadingChats) {
      return const Center(child: CupertinoActivityIndicator());
    }

    if (_chats.isEmpty) {
      return _buildEmptyState(
        CupertinoIcons.quote_bubble,
        'Belum Ada Riwayat Chat',
        '@${widget.username} belum mengirim pesan di chat komunitas publik.',
        fontModel,
        isDark,
      );
    }

    final textSecondary = isDark ? Colors.white60 : AppColors.ink54;

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _chats.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (ctx, idx) {
        final m = _chats[idx];
        return Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(AppMetrics.cardRadius),
              topRight: Radius.circular(AppMetrics.cardRadius),
              bottomLeft: Radius.circular(AppMetrics.smallRadius),
              bottomRight: Radius.circular(AppMetrics.cardRadius),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(CupertinoIcons.chat_bubble_text_fill, size: 14, color: textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        'Pesan Komunitas',
                        style: _heroTextStyle(fontModel, fontSize: 11, fontWeight: FontWeight.bold, color: textSecondary),
                      ),
                    ],
                  ),
                  if (m.createdAt != null)
                    Text(
                      _formatDate(m.createdAt!),
                      style: _heroTextStyle(fontModel, fontSize: 10, color: isDark ? Colors.white38 : AppColors.ink38),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (m.message.isNotEmpty)
                Text(
                  m.message,
                  style: _heroTextStyle(fontModel, fontSize: 15, color: isDark ? Colors.white : AppColors.ink87, height: 1.32),
                ),
              if (m.mediaUrl != null && m.mediaUrl!.isNotEmpty) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppMetrics.smallRadius),
                  child: CalmGif(
                    source: m.mediaUrl!,
                    height: 140,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

 // ─── HELPERS ───

  Widget _buildEmptyState(IconData icon, String title, String desc, ProfileFontModel? fontModel, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: isDark ? Colors.white24 : AppColors.ink26),
            const SizedBox(height: 12),
            Text(
              title,
              style: _heroTextStyle(fontModel, fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : AppColors.ink87),
            ),
            const SizedBox(height: 6),
            Text(
              desc,
              textAlign: TextAlign.center,
              style: _heroTextStyle(fontModel, fontSize: 12, color: isDark ? Colors.white38 : AppColors.ink45, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaTag({
    required IconData icon,
    required String label,
    required bool isDark,
    ProfileFontModel? fontModel,
    bool isFestive = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: isFestive
            ? (isDark ? AppColors.primary : AppColors.lightSurfaceAlt)
            : (isDark
                ? Colors.white.withValues(alpha: 0.06)
                : AppColors.ink.withValues(alpha: 0.04)),
        borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
        border: Border.all(
          color: isFestive
              ? AppColors.primary.withValues(alpha: 0.55)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : AppColors.ink.withValues(alpha: 0.08)),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: isFestive
                ? AppColors.primary
                : (isDark ? Colors.white70 : AppColors.ink54),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: _heroTextStyle(
              fontModel,
              fontSize: 12,
              fontWeight: isFestive ? FontWeight.w700 : FontWeight.w500,
              color: isFestive
                  ? (isDark ? AppColors.coral : AppColors.coral)
                  : (isDark ? Colors.white70 : AppColors.ink87),
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }

  bool _isBirthdayToday(UserModel? user) {
    if (user == null) return false;
    if (user.isBirthdayToday) return true;
    final dobStr = user.tanggalLahir;
    if (dobStr == null || dobStr.trim().isEmpty) return false;
    final dt = DateTime.tryParse(dobStr.trim());
    if (dt == null) return false;
    final now = DateTime.now();
    return dt.month == now.month && dt.day == now.day;
  }

  String? _formatBirthdayTag(UserModel? user) {
    if (user == null) return null;
    if (user.isBirthdayPrivate) {
      return null; // Jika privasi, jangan tampilkan apapun!
    }
    final isToday = _isBirthdayToday(user);
    final hasDob = user.tanggalLahir != null && user.tanggalLahir!.trim().isNotEmpty;
    final hasAge = user.age != null;
    final hasZodiac = user.zodiac != null && user.zodiac!.trim().isNotEmpty;

    if (!hasDob && !hasAge && !hasZodiac) return null;

    if (user.isBirthdayAgeOnly) {
      if (isToday) {
        return '🎂 Ultah Hari Ini! (${hasAge ? '${user.age} thn' : ''})';
      }
      if (hasAge && hasZodiac) {
        return '${user.age} thn • ${user.zodiac}';
      } else if (hasAge) {
        return '${user.age} thn';
      } else if (hasZodiac) {
        return user.zodiac!;
      }
      return null;
    }

    String datePart = user.tanggalLahir?.trim() ?? '';
    if (datePart.isNotEmpty) {
      try {
        final dt = DateTime.tryParse(datePart);
        if (dt != null) {
          const months = [
            'Jan',
            'Feb',
            'Mar',
            'Apr',
            'Mei',
            'Jun',
            'Jul',
            'Agt',
            'Sep',
            'Okt',
            'Nov',
            'Des',
          ];
          datePart = '${dt.day} ${months[dt.month - 1]} ${dt.year}';
        }
      } catch (_) {}
    }

    if (isToday) {
      final ageStr = hasAge ? ' ke-${user.age}' : '';
      return '🎂 Ultah Hari Ini$ageStr!';
    }
    final List<String> parts = [];
    if (datePart.isNotEmpty) parts.add(datePart);
    if (hasAge) parts.add('${user.age} thn');
    if (hasZodiac) parts.add(user.zodiac!);
    return parts.isEmpty ? null : parts.join(' • ');
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m lalu';
    if (diff.inHours < 24) return '${diff.inHours}j lalu';
    if (diff.inDays < 7) return '${diff.inDays}h lalu';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color backgroundColor;

  _SliverTabBarDelegate(this.tabBar, {required this.backgroundColor});

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) {
    return oldDelegate.tabBar != tabBar || oldDelegate.backgroundColor != backgroundColor;
  }
}
