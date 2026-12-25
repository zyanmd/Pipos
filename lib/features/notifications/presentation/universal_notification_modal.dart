import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../core/services/user_decor_resolver.dart';
import '../../../shared/widgets/decorated_avatar.dart';
import '../../../shared/widgets/user_profile_card_modal.dart';
import '../../auth/data/models/user_model.dart';
import '../../anime/presentation/anime_detail_screen.dart';
import '../../anime/presentation/anime_episode_player.dart';
import '../../chat/data/chat_repository.dart';
import '../../chat/data/models/chat_model.dart';
import '../../chat/presentation/chat_screen.dart';
import '../data/models/comment_notification_model.dart';
import '../data/notification_repository.dart';
import '../services/universal_notification_service.dart';
import '../../../core/services/onesignal_service.dart';
import '../../announcement/data/models/announcement_model.dart';
import '../../announcement/data/announcement_repository.dart';
import '../../announcement/presentation/widgets/announcement_banner.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_metrics.dart';
import '../../../shared/widgets/bouncy_tap.dart';
import '../../../shared/widgets/bubble_decorations.dart';

/// Notification category types for unified feed
enum UnifiedNotifType {
  announcement,
  commentLike,
  commentReply,
  chatMention,
  chatReply,
  birthday,
}

/// A unified notification model combining announcements, anime comments and chat notifications
class UnifiedNotificationItem {
  final String id;
  final UnifiedNotifType type;
  final String? actorUsername;
  final String? actorAvatar;
  final bool isActorVerified;
  final String title;
  final String? subtitle;
  final String? previewText;
  final DateTime? createdAt;
  final String? rawCreatedAt;
  final bool isRead;
  final dynamic originalObject;

  const UnifiedNotificationItem({
    required this.id,
    required this.type,
    this.actorUsername,
    this.actorAvatar,
    this.isActorVerified = false,
    required this.title,
    this.subtitle,
    this.previewText,
    this.createdAt,
    this.rawCreatedAt,
    required this.isRead,
    required this.originalObject,
  });

  bool get isAnnouncement => type == UnifiedNotifType.announcement;

  bool get isComment =>
      type == UnifiedNotifType.commentLike ||
      type == UnifiedNotifType.commentReply ||
      type == UnifiedNotifType.birthday;

  bool get isChat =>
      type == UnifiedNotifType.chatMention || type == UnifiedNotifType.chatReply;
}

/// Universal Notification Sheet/Modal for Anime Comments & Community Chat
/// Optimized for mobile UX with a sleek monochrome (black & white) theme.
class UniversalNotificationModal extends StatefulWidget {
  final int initialTabIndex;

  const UniversalNotificationModal({
    super.key,
    this.initialTabIndex = 0,
  });

  static Future<void> show(BuildContext context, {int initialTabIndex = 0}) {
    HapticFeedback.lightImpact();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => UniversalNotificationModal(initialTabIndex: initialTabIndex),
    );
  }

  @override
  State<UniversalNotificationModal> createState() => _UniversalNotificationModalState();
}

class _UniversalNotificationModalState extends State<UniversalNotificationModal> {
 // 0: Semua (All), 1: Pengumuman, 2: Komen Anime, 3: Chat Umum
  int _selectedFilter = 0;
  bool _loading = false;

  List<AnnouncementModel> _announcements = [];
  List<CommentNotificationModel> _commentsNotifs = [];
  List<ChatMentionItemModel> _chatMentions = [];
  List<ChatReplyNotificationItemModel> _chatReplies = [];

  @override
  void initState() {
    super.initState();
    _selectedFilter = (widget.initialTabIndex >= 0 && widget.initialTabIndex <= 3)
        ? widget.initialTabIndex
        : 0;
    UserDecorResolver.instance.addListener(_onDecorUpdated);
    _loadAll();
  }

  @override
  void dispose() {
    UserDecorResolver.instance.removeListener(_onDecorUpdated);
    super.dispose();
  }

  void _onDecorUpdated() {
    if (mounted) setState(() {});
  }

  DateTime? _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  List<UnifiedNotificationItem> get _unifiedItems {
    final List<UnifiedNotificationItem> items = [];

  // Add Announcements
    for (final a in _announcements) {
      final isRead = AnnouncementRepository.instance.isRead(a.id);
      items.add(
        UnifiedNotificationItem(
          id: 'announcement_${a.id}',
          type: UnifiedNotifType.announcement,
          actorUsername: 'Moko Official',
          actorAvatar: null,
          isActorVerified: true,
          title: a.title,
          subtitle: a.badge.isNotEmpty ? a.badge : 'PENGUMUMAN',
          previewText: a.content,
          createdAt: a.createdAt,
          rawCreatedAt: a.createdAt?.toIso8601String(),
          isRead: isRead,
          originalObject: a,
        ),
      );
    }

  // Add Anime Comment & Birthday notifications
    for (final n in _commentsNotifs) {
      if (n.type == 'birthday') {
        items.add(
          UnifiedNotificationItem(
            id: 'birthday_${n.id}',
            type: UnifiedNotifType.birthday,
            actorUsername: n.actorUsername ?? 'Moko',
            actorAvatar: n.actorAvatar,
            title: 'Hari Ulang Tahun! 🎂',
            subtitle: 'Selamat Ulang Tahun 🎉',
            previewText: n.message,
            createdAt: _parseDate(n.createdAt),
            rawCreatedAt: n.createdAt,
            isRead: n.isRead,
            originalObject: n,
          ),
        );
        continue;
      }

      final isLike = n.type == 'comment_like';
      items.add(
        UnifiedNotificationItem(
          id: 'comment_${n.id}',
          type: isLike ? UnifiedNotifType.commentLike : UnifiedNotifType.commentReply,
          actorUsername: n.actorUsername,
          actorAvatar: n.actorAvatar,
          title: isLike ? 'menyukai komentar Anda' : 'mengomentari komentar Anda',
          subtitle: n.episodeNumber != null
              ? 'Episode ${n.episodeNumber}'
              : (n.animeId ?? 'Anime'),
          previewText: n.commentPreview,
          createdAt: _parseDate(n.createdAt),
          rawCreatedAt: n.createdAt,
          isRead: n.isRead,
          originalObject: n,
        ),
      );
    }

  // Add Chat Mentions
    for (final m in _chatMentions) {
      items.add(
        UnifiedNotificationItem(
          id: 'chat_mention_${m.id}',
          type: UnifiedNotifType.chatMention,
          actorUsername: m.mentionedByUsername,
          actorAvatar: m.mentionedByAvatar,
          isActorVerified: m.verifiedBadge,
          title: 'menyebut Anda di Chat Umum',
          subtitle: 'Chat Komunitas',
          previewText: m.messagePreview,
          createdAt: _parseDate(m.createdAt),
          rawCreatedAt: m.createdAt,
          isRead: m.isRead,
          originalObject: m,
        ),
      );
    }

  // Add Chat Replies
    for (final r in _chatReplies) {
      items.add(
        UnifiedNotificationItem(
          id: 'chat_reply_${r.id}',
          type: UnifiedNotifType.chatReply,
          actorUsername: r.repliedByUsername,
          actorAvatar: r.repliedByAvatar,
          isActorVerified: r.verifiedBadge,
          title: 'membalas pesan Anda di Chat',
          subtitle: (r.originalMessage != null && r.originalMessage!.isNotEmpty)
              ? 'Pesan: "${r.originalMessage}"'
              : 'Chat Komunitas',
          previewText: r.replyMessage,
          createdAt: _parseDate(r.createdAt),
          rawCreatedAt: r.createdAt,
          isRead: r.isRead,
          originalObject: r,
        ),
      );
    }

  // Sort chronologically (newest first)
    items.sort((a, b) {
      if (a.createdAt == null && b.createdAt == null) return 0;
      if (a.createdAt == null) return 1;
      if (b.createdAt == null) return -1;
      return b.createdAt!.compareTo(a.createdAt!);
    });

    return items;
  }

  List<UnifiedNotificationItem> get _filteredItems {
    final all = _unifiedItems;
    if (_selectedFilter == 1) {
      return all.where((i) => i.isAnnouncement).toList();
    } else if (_selectedFilter == 2) {
      return all.where((i) => i.isComment).toList();
    } else if (_selectedFilter == 3) {
      return all.where((i) => i.isChat).toList();
    }
    return all;
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() => _loading = true);

    try {
      final results = await Future.wait([
        NotificationRepository.instance.getCommentNotifications(limit: 50),
        ChatRepository.instance.getMentions(page: 1, perPage: 40),
        ChatRepository.instance.getReplyNotifications(page: 1, perPage: 40),
        AnnouncementRepository.instance.fetchActiveAnnouncements(forceRefresh: true),
      ]);

      if (!mounted) return;

      final comments = results[0] as List<CommentNotificationModel>;
      final mentions = results[1] as List<ChatMentionItemModel>;
      final replies = results[2] as List<ChatReplyNotificationItemModel>;
      final announcements = AnnouncementRepository.instance.allAnnouncements;

      setState(() {
        _commentsNotifs = comments;
        _chatMentions = mentions;
        _chatReplies = replies;
        _announcements = announcements;
        _loading = false;
      });

      UniversalNotificationService.instance.refreshUnreadCounts();

   // Automatically register avatars & resolve profile decorations for notification actors
      final usernames = <String?>{};
      for (final c in comments) {
        if (c.actorUsername != null && c.actorUsername!.isNotEmpty) {
          usernames.add(c.actorUsername);
          if (c.actorAvatar != null && c.actorAvatar!.isNotEmpty) {
            UserDecorResolver.instance.register(
              username: c.actorUsername!,
              avatarUrl: UserModel.normalizeAvatarUrl(c.actorAvatar),
            );
          }
        }
      }
      for (final m in mentions) {
        if (m.mentionedByUsername != null && m.mentionedByUsername!.isNotEmpty) {
          usernames.add(m.mentionedByUsername);
          if (m.mentionedByAvatar != null && m.mentionedByAvatar!.isNotEmpty) {
            UserDecorResolver.instance.register(
              username: m.mentionedByUsername!,
              avatarUrl: UserModel.normalizeAvatarUrl(m.mentionedByAvatar),
            );
          }
        }
      }
      for (final r in replies) {
        if (r.repliedByUsername != null && r.repliedByUsername!.isNotEmpty) {
          usernames.add(r.repliedByUsername);
          if (r.repliedByAvatar != null && r.repliedByAvatar!.isNotEmpty) {
            UserDecorResolver.instance.register(
              username: r.repliedByUsername!,
              avatarUrl: UserModel.normalizeAvatarUrl(r.repliedByAvatar),
            );
          }
        }
      }
      if (usernames.isNotEmpty) {
        UserDecorResolver.instance.resolveUsers(usernames);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAllAsRead() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _commentsNotifs = _commentsNotifs.map((c) => c.copyWith(isRead: true)).toList();
      _chatMentions = _chatMentions.map((m) => m.copyWith(isRead: true)).toList();
      _chatReplies = _chatReplies.map((r) => r.copyWith(isRead: true)).toList();
    });
    await UniversalNotificationService.instance.markAllAsRead();
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.checkmark_circle_fill, color: Colors.white, size: 18),
            SizedBox(width: 10),
            Text('Semua notifikasi ditandai sudah dibaca', style: TextStyle(fontSize: 13)),
          ],
        ),
        backgroundColor: Colors.black.withValues(alpha: 0.92),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          side: const BorderSide(color: Colors.white24, width: AppMetrics.borderWidth),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _onCommentTap(CommentNotificationModel notif) async {
    HapticFeedback.lightImpact();
  // Hapus tanda belum dibaca seketika (optimistic update)
    if (!notif.isRead) {
      if (mounted) {
        setState(() {
          final idx = _commentsNotifs.indexWhere((c) => c.id == notif.id);
          if (idx != -1) {
            _commentsNotifs[idx] = _commentsNotifs[idx].copyWith(isRead: true);
          }
        });
      }
      UniversalNotificationService.instance.decrementUnread(isChat: false);
      NotificationRepository.instance.markCommentNotificationRead(notif.id).then((_) {
        UniversalNotificationService.instance.refreshUnreadCounts();
      });
    }

    if (!mounted) return;
    Navigator.pop(context);

    final epKey = notif.episodeKey;
    final animeId = notif.animeId;
    if (epKey != null && epKey.isNotEmpty) {
      Navigator.of(context, rootNavigator: true).push(
        CupertinoPageRoute(
          builder: (_) => AnimeEpisodePlayerScreen(
            episodeId: epKey,
            episodeLabel: notif.episodeNumber != null ? 'Episode ${notif.episodeNumber}' : 'Episode',
            animeId: animeId,
            animeTitle: animeId ?? 'Anime',
            scrollToComments: true,
          ),
        ),
      );
    } else if (animeId != null && animeId.isNotEmpty) {
      Navigator.of(context, rootNavigator: true).push(
        CupertinoPageRoute(
          builder: (_) => AnimeDetailScreen(animeId: animeId),
        ),
      );
    }
  }

  Future<void> _deleteCommentNotif(CommentNotificationModel notif) async {
    HapticFeedback.lightImpact();
    final success = await NotificationRepository.instance.deleteCommentNotification(notif.id);
    if (success && mounted) {
      setState(() {
        _commentsNotifs.removeWhere((c) => c.id == notif.id);
      });
      UniversalNotificationService.instance.refreshUnreadCounts();
    }
  }

  Future<void> _onMentionTap(ChatMentionItemModel m) async {
    HapticFeedback.lightImpact();
  // Hapus tanda belum dibaca seketika (optimistic update)
    if (!m.isRead) {
      if (mounted) {
        setState(() {
          final idx = _chatMentions.indexWhere((item) => item.id == m.id);
          if (idx != -1) {
            _chatMentions[idx] = _chatMentions[idx].copyWith(isRead: true);
          }
        });
      }
      UniversalNotificationService.instance.decrementUnread(isChat: true);
      ChatRepository.instance.markMentionRead(m.id).then((_) {
        UniversalNotificationService.instance.refreshUnreadCounts();
      });
    }

    if (!mounted) return;
    Navigator.pop(context);
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(
        builder: (_) => ChatScreen(
          targetMessageId: m.messageId,
        ),
      ),
    );
  }

  Future<void> _onReplyTap(ChatReplyNotificationItemModel r) async {
    HapticFeedback.lightImpact();
  // Hapus tanda belum dibaca seketika (optimistic update)
    if (!r.isRead) {
      if (mounted) {
        setState(() {
          final idx = _chatReplies.indexWhere((item) => item.id == r.id);
          if (idx != -1) {
            _chatReplies[idx] = _chatReplies[idx].copyWith(isRead: true);
          }
        });
      }
      UniversalNotificationService.instance.decrementUnread(isChat: true);
      ChatRepository.instance.markReplyNotificationRead(r.id).then((_) {
        UniversalNotificationService.instance.refreshUnreadCounts();
      });
    }

    if (!mounted) return;
    Navigator.pop(context);
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(
        builder: (_) => ChatScreen(
          targetMessageId: r.messageId != 0 ? r.messageId : r.originalMessageId,
        ),
      ),
    );
  }

  Future<void> _onAnnouncementTap(AnnouncementModel a) async {
    HapticFeedback.lightImpact();
    await AnnouncementRepository.instance.markAsRead(a.id);
    UniversalNotificationService.instance.refreshUnreadCounts();
    if (mounted) setState(() {});
    if (mounted) {
      AnnouncementBanner.showDetail(context, a);
    }
  }

  void _onItemTap(UnifiedNotificationItem item) {
    if (item.type == UnifiedNotifType.announcement) {
      _onAnnouncementTap(item.originalObject as AnnouncementModel);
    } else if (item.type == UnifiedNotifType.commentLike || item.type == UnifiedNotifType.commentReply) {
      _onCommentTap(item.originalObject as CommentNotificationModel);
    } else if (item.type == UnifiedNotifType.chatMention) {
      _onMentionTap(item.originalObject as ChatMentionItemModel);
    } else if (item.type == UnifiedNotifType.chatReply) {
      _onReplyTap(item.originalObject as ChatReplyNotificationItemModel);
    } else if (item.type == UnifiedNotifType.birthday) {
      _onBirthdayTap(item.originalObject as CommentNotificationModel);
    }
  }

  void _onBirthdayTap(CommentNotificationModel notif) {
    HapticFeedback.lightImpact();
  // Optimistic mark as read
    setState(() {
      final idx = _commentsNotifs.indexWhere((c) => c.id == notif.id);
      if (idx != -1) {
        _commentsNotifs[idx] = CommentNotificationModel(
          id: notif.id,
          type: notif.type,
          referenceType: notif.referenceType,
          referenceId: notif.referenceId,
          actorId: notif.actorId,
          actorUsername: notif.actorUsername,
          actorAvatar: notif.actorAvatar,
          actorRank: notif.actorRank,
          message: notif.message,
          redirectUrl: notif.redirectUrl,
          episodeKey: notif.episodeKey,
          animeId: notif.animeId,
          episodeNumber: notif.episodeNumber,
          commentPreview: notif.commentPreview,
          replyPreview: notif.replyPreview,
          isRead: true,
          createdAt: notif.createdAt,
        );
      }
    });
    NotificationRepository.instance.markCommentNotificationRead(notif.id);
    UniversalNotificationService.instance.refreshUnreadCounts();

    showDialog(
      context: context,
      builder: (ctx) {
        final dialogDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: dialogDark ? const Color(0xFF1A1A20) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMetrics.sheetRadius),
            side: BorderSide(
              color: dialogDark ? Colors.white12 : Colors.black12,
              width: AppMetrics.borderWidth,
            ),
          ),
          titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
          contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
          actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
          title: const Row(
            children: [
              Text('🎂 ', style: TextStyle(fontSize: 26)),
              SizedBox(width: 4),
              Text(
                'Hari Ulang Tahun',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
              ),
            ],
          ),
          content: Text(
            notif.message,
            style: const TextStyle(fontSize: 14.5, height: 1.45),
          ),
          actions: [
            BubbleButton(
              label: 'Tutup',
              height: 44,
              expanded: true,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final screenHeight = media.size.height;
    final bottomInset = media.padding.bottom;

    final announcementUnread = _announcements
        .where((a) => !AnnouncementRepository.instance.isRead(a.id))
        .length;
    final commentUnread = _commentsNotifs.where((c) => !c.isRead).length;
    final chatUnread =
        _chatMentions.where((m) => !m.isRead).length +
        _chatReplies.where((r) => !r.isRead).length;
    final totalUnread = announcementUnread + commentUnread + chatUnread;

    final items = _filteredItems;

    return Container(
      height: screenHeight * 0.88,
      padding: EdgeInsets.only(bottom: bottomInset > 0 ? bottomInset : 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111115) : const Color(0xFFF7F7FA),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppMetrics.sheetRadius),
        ),
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white12 : Colors.black12,
            width: AppMetrics.borderWidth,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.72 : 0.2),
            blurRadius: 8,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Column(
        children: [
     // Drag Handle Pill
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black26,
                borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
              ),
            ),
          ),

     // Header: Floating Bubble Title & Actions
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 12, 10),
            child: Row(
              children: [
        // Circular Bell Bubble + Title + Unread Pill
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: AppMetrics.iconButtonSize,
                        height: AppMetrics.iconButtonSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark
                              ? const Color(0xFF1D1D24)
                              : Colors.white,
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.14)
                                : Colors.black.withValues(alpha: 0.08),
                            width: AppMetrics.borderWidth,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.28 : 0.06,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Icon(
                            CupertinoIcons.bell_fill,
                            size: AppMetrics.iconSize,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          'Notifikasi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                      if (totalUnread > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white : Colors.black,
                            borderRadius: BorderRadius.circular(
                              AppMetrics.pillRadius,
                            ),
                          ),
                          child: Text(
                            totalUnread > 99 ? '99+ baru' : '$totalUnread baru',
                            style: TextStyle(
                              color: isDark ? Colors.black : Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

        // Top Right Circular Bubble Actions
                if (totalUnread > 0)
                  BubbleIconButton(
                    icon: CupertinoIcons.checkmark_alt_circle_fill,
                    tooltip: 'Tandai semua dibaca',
                    onPressed: _markAllAsRead,
                  ),
                BubbleIconButton(
                  icon: CupertinoIcons.gear_alt_fill,
                  tooltip: 'Pengaturan Notifikasi Push',
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    OneSignalService.showPreferenceModal(context).then((_) {
                      if (mounted) setState(() {});
                    });
                  },
                ),
                BubbleIconButton(
                  icon: CupertinoIcons.xmark,
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

     // Notification Permission Prompt Card (if disabled)
          if (!OneSignalService.instance.hasNotificationPermission)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
              child: BubbleCard(
                padding: const EdgeInsets.all(14),
                radius: AppMetrics.cardRadius,
                child: Row(
                  children: [
                    Container(
                      width: AppMetrics.iconButtonSize,
                      height: AppMetrics.iconButtonSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFF9500).withValues(alpha: 0.16),
                      ),
                      child: const Center(
                        child: Icon(
                          CupertinoIcons.bell_fill,
                          color: Color(0xFFFF9500),
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Izin Notifikasi HP Belum Aktif',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Aktifkan agar update episode & pengumuman muncul di HP.',
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.3,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    BubbleButton(
                      label: 'Aktifkan',
                      height: AppMetrics.compactHeight,
                      fontSize: 12.5,
                      onPressed: () async {
                        HapticFeedback.lightImpact();
                        await OneSignalService.instance
                            .promptNotificationPermission();
                        if (mounted) setState(() {});
                      },
                    ),
                  ],
                ),
              ),
            ),

     // Horizontal Segment Filter Pills (Semua, Pengumuman, Komen Anime, Chat Umum)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _buildFilterTab(
                    label: 'Semua',
                    count: totalUnread,
                    isSelected: _selectedFilter == 0,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedFilter = 0);
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildFilterTab(
                    label: 'Pengumuman',
                    count: announcementUnread,
                    isSelected: _selectedFilter == 1,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedFilter = 1);
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildFilterTab(
                    label: 'Komen Anime',
                    count: commentUnread,
                    isSelected: _selectedFilter == 2,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedFilter = 2);
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _buildFilterTab(
                    label: 'Chat Umum',
                    count: chatUnread,
                    isSelected: _selectedFilter == 3,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedFilter = 3);
                    },
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ),

     // Notification Feed List
          Expanded(
            child: _loading
                ? const Center(
                    child: CupertinoActivityIndicator(radius: 14),
                  )
                : items.isEmpty
                    ? _buildEmptyState(isDark)
                    : RefreshIndicator(
                        onRefresh: _loadAll,
                        color: isDark ? Colors.white : Colors.black,
                        backgroundColor:
                            isDark ? AppColors.darkSurface : Colors.white,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (ctx, i) =>
                              _buildNotificationTile(items[i], isDark),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTab({
    required String label,
    required int count,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return BouncyTap(
      scaleDown: 0.94,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: AppMetrics.compactHeight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? Colors.white : Colors.black)
              : (isDark ? const Color(0xFF1C1C23) : Colors.white),
          borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
          border: Border.all(
            color: isSelected
                ? (isDark ? Colors.white : Colors.black)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.08)),
            width: AppMetrics.borderWidth,
          ),
          boxShadow: isSelected
              ? (isDark ? AppMetrics.softShadow : AppMetrics.lightSoftShadow)
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: AppMetrics.compactFontSize,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                letterSpacing: -0.2,
                color: isSelected
                    ? (isDark ? Colors.black : Colors.white)
                    : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark ? Colors.black : Colors.white)
                      : (isDark ? Colors.white : Colors.black),
                  borderRadius: BorderRadius.circular(AppMetrics.pillRadius),
                ),
                child: Text(
                  count > 99 ? '99+' : '$count',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: isSelected
                        ? (isDark ? Colors.white : Colors.black)
                        : (isDark ? Colors.black : Colors.white),
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return RefreshIndicator(
      onRefresh: _loadAll,
      color: isDark ? Colors.white : Colors.black,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        children: [
          const SizedBox(height: 68),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark
                        ? const Color(0xFF1C1C23)
                        : Colors.white,
                    border: Border.all(
                      color: isDark ? Colors.white12 : Colors.black12,
                      width: AppMetrics.borderWidth,
                    ),
                    boxShadow: isDark
                        ? AppMetrics.softShadow
                        : AppMetrics.lightSoftShadow,
                  ),
                  child: Center(
                    child: Icon(
                      CupertinoIcons.bell_slash,
                      size: 36,
                      color: isDark ? Colors.white54 : Colors.black45,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Belum Ada Notifikasi',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 42),
                  child: Text(
                    'Semua balasan komentar anime, sebutan (@mention), dan pesan chat umum akan masuk ke sini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                BubbleButton(
                  label: 'Muat Ulang',
                  icon: CupertinoIcons.refresh,
                  variant: BubbleButtonVariant.secondary,
                  height: 44,
                  onPressed: _loadAll,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationTile(UnifiedNotificationItem item, bool isDark) {
    IconData badgeIcon;
    String categoryLabel;

    switch (item.type) {
      case UnifiedNotifType.announcement:
        badgeIcon = CupertinoIcons.speaker_2_fill;
        categoryLabel = item.subtitle ?? 'Pengumuman';
        break;
      case UnifiedNotifType.commentLike:
        badgeIcon = CupertinoIcons.heart_fill;
        categoryLabel = 'Komen Anime';
        break;
      case UnifiedNotifType.commentReply:
        badgeIcon = CupertinoIcons.chat_bubble_fill;
        categoryLabel = 'Komen Anime';
        break;
      case UnifiedNotifType.chatMention:
        badgeIcon = CupertinoIcons.at;
        categoryLabel = 'Chat Umum';
        break;
      case UnifiedNotifType.chatReply:
        badgeIcon = CupertinoIcons.reply;
        categoryLabel = 'Chat Umum';
        break;
      case UnifiedNotifType.birthday:
        badgeIcon = Icons.cake_rounded;
        categoryLabel = 'Ulang Tahun';
        break;
    }

    final cardBg = isDark
        ? (item.isRead ? const Color(0xFF17171D) : const Color(0xFF202028))
        : (item.isRead ? Colors.white : const Color(0xFFFFFFFF));

    final cardBorder = isDark
        ? Colors.white.withValues(alpha: item.isRead ? 0.08 : 0.18)
        : Colors.black.withValues(alpha: item.isRead ? 0.06 : 0.14);

    final contentWidget = BouncyTap(
      scaleDown: 0.985,
      onTap: () => _onItemTap(item),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          border: Border.all(
            color: cardBorder,
            width: AppMetrics.borderWidth,
          ),
          boxShadow: isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ]
              : AppMetrics.lightSoftShadow,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
      // Actor Avatar with Decorated Frame & Corner Badge
            if (item.type == UnifiedNotifType.announcement)
              Container(
                width: AppMetrics.iconButtonSize,
                height: AppMetrics.iconButtonSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : AppColors.lightSurfaceAlt,
                  border: Border.all(
                    color: isDark ? Colors.white24 : Colors.black12,
                    width: AppMetrics.borderWidth,
                  ),
                ),
                child: Center(
                  child: Icon(
                    CupertinoIcons.speaker_2_fill,
                    size: AppMetrics.iconSize,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              )
            else
              GestureDetector(
                onTap: () {
                  if (item.actorUsername != null &&
                      item.actorUsername!.isNotEmpty &&
                      item.type != UnifiedNotifType.birthday) {
                    HapticFeedback.selectionClick();
                    showUserProfileCard(
                      context,
                      username: item.actorUsername,
                    );
                  }
                },
                child: Builder(
                  builder: (context) {
                    final decor = UserDecorResolver.instance.get(
                      item.actorUsername,
                    );
                    final rawAvatar =
                        (item.actorAvatar != null &&
                            item.actorAvatar!.isNotEmpty)
                        ? item.actorAvatar
                        : decor?.avatarUrl;
                    final resolvedAvatarUrl = UserModel.normalizeAvatarUrl(
                      rawAvatar,
                    );

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        DecoratedAvatar(
                          radius: 22,
                          avatarUrl: resolvedAvatarUrl,
                          decorationUrl: decor?.decorationUrl,
                          decorationCode: decor?.decorationCode,
                          decorationScale: decor?.decorationScale ?? 1.0,
                          offsetX: decor?.decorationOffsetX ?? 0,
                          offsetY: decor?.decorationOffsetY ?? 0,
                          fallbackName: item.actorUsername?.isNotEmpty == true
                              ? item.actorUsername!
                              : (item.type == UnifiedNotifType.birthday
                                  ? 'Moko'
                                  : 'User'),
                          borderColor: isDark
                              ? AppColors.darkSurfaceAlt
                              : AppColors.lightSurfaceAlt,
                          borderWidth: 0.8,
                        ),
                        Positioned(
                          bottom: -2,
                          right: -2,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDark ? Colors.white : Colors.black,
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFF17171D)
                                    : Colors.white,
                                width: 1.8,
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                badgeIcon,
                                size: 10,
                                color: isDark ? Colors.black : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            const SizedBox(width: 14),

      // Notification Content Body
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
         // Top Row: Category Pill, Subtitle Context & Relative Timestamp
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : Colors.black.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(
                            AppMetrics.pillRadius,
                          ),
                        ),
                        child: Text(
                          categoryLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.1,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                      ),
                      if (item.subtitle != null &&
                          item.subtitle!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            item.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: isDark ? Colors.white54 : Colors.black54,
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      const SizedBox(width: 6),
                      Text(
                        AppDateUtils.formatTimeAgo(item.rawCreatedAt),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white38 : Colors.black45,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),

         // Actor Name & Action Title
                  RichText(
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 13.5,
                        color: isDark ? Colors.white : Colors.black87,
                        height: 1.32,
                      ),
                      children: [
                        TextSpan(
                          text: item.actorUsername ?? 'Seseorang',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        if (item.isActorVerified)
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 4, right: 3),
                              child: Icon(
                                CupertinoIcons.checkmark_seal_fill,
                                size: 13,
                                color: isDark ? Colors.white : Colors.black,
                              ),
                            ),
                          ),
                        TextSpan(
                          text: ' ${item.title}',
                          style: TextStyle(
                            fontWeight: FontWeight.w400,
                            color: isDark ? Colors.white70 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),

         // Preview Text Bubble (if available)
                  if (item.previewText != null &&
                      item.previewText!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.black.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(
                          AppMetrics.tileRadius,
                        ),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.05),
                          width: AppMetrics.borderWidth,
                        ),
                      ),
                      child: Text(
                        item.previewText!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

      // Unread Dot Indicator
            if (!item.isRead) ...[
              const SizedBox(width: 10),
              Container(
                margin: const EdgeInsets.only(top: 6),
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark ? Colors.white : Colors.black,
                  boxShadow: [
                    BoxShadow(
                      color: (isDark ? Colors.white : Colors.black)
                          .withValues(alpha: 0.45),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );

  // Swipe-to-delete for comment notifications
    if (item.isComment) {
      final commentNotif = item.originalObject as CommentNotificationModel;
      return Dismissible(
        key: Key('unified_notif_${item.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 22),
          decoration: BoxDecoration(
            color: isDark ? Colors.white12 : Colors.black12,
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          ),
          child: Icon(
            CupertinoIcons.trash_fill,
            color: isDark ? Colors.white : Colors.black,
            size: 20,
          ),
        ),
        onDismissed: (_) => _deleteCommentNotif(commentNotif),
        child: contentWidget,
      );
    }

    return contentWidget;
  }
}
