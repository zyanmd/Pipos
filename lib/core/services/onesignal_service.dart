import 'dart:async';
import '../constants/app_colors.dart';
import 'dart:io' show Platform;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../network/api_client.dart';
import '../../../features/anime/presentation/anime_detail_screen.dart';
import '../../../features/comic/presentation/comic_detail_screen.dart';
import '../../../features/comic/data/models/comic_model.dart';
import '../../../features/anime/data/models/anime_model.dart';
import '../../../features/anime/data/anime_repository.dart';
import '../../../features/comic/data/comic_repository.dart';
import '../../../features/notifications/presentation/universal_notification_modal.dart';
import '../../../features/notifications/services/universal_notification_service.dart';
import '../../../features/auth/data/models/user_model.dart';
import 'package:moko/features/announcement/data/models/announcement_model.dart';
import 'package:moko/features/announcement/data/announcement_repository.dart';
import 'package:moko/features/announcement/presentation/widgets/announcement_banner.dart';
import '../../core/theme/app_metrics.dart';
import '../../shared/widgets/bubble_decorations.dart';

/// Centralized service untuk mengelola Push Notifications OneSignal.
/// Langsung meminta izin ke pengguna saat app dibuka, menampilkan banner notifikasi
/// baik di foreground maupun background, dan otomatis membuka anime saat diklik.
class OneSignalService {
  OneSignalService._();
  static final OneSignalService instance = OneSignalService._();

 /// OneSignal App ID
  static const String defaultAppId = "b49b4d30-839c-4e75-87d6-9ddea38667da";
  static const String _kCustomAppIdKey = "onesignal_app_id_custom";
  String _activeAppId = defaultAppId;
  String get activeAppId => _activeAppId;

 /// Global NavigatorKey untuk navigasi langsung ke detail anime
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

 /// Jalankan [action] begitu Navigator siap.
 ///
 /// Saat notifikasi diketuk dari kondisi app mati (cold start), Navigator
 /// belum tentu sudah terpasang pada 300 ms pertama — dulu karena itu
 /// notifikasi terasa "tidak bisa dibuka". Sekarang kita tunggu sampai 5 detik.
  static Future<void> _whenNavigatorReady(
    void Function(NavigatorState nav) action, {
    int attempts = 25,
    Duration interval = const Duration(milliseconds: 200),
  }) async {
    for (var i = 0; i < attempts; i++) {
      final nav = navigatorKey.currentState;
      if (nav != null && nav.mounted) {
        action(nav);
        return;
      }
      await Future<void>.delayed(interval);
    }
    debugPrint('[OneSignal] Navigator belum siap, aksi notifikasi dibatalkan');
  }

 /// Versi [_whenNavigatorReady] untuk aksi yang butuh [BuildContext]
 /// (mis. membuka bottom sheet).
  static Future<void> _whenContextReady(
    void Function(BuildContext ctx) action, {
    int attempts = 25,
    Duration interval = const Duration(milliseconds: 200),
  }) async {
    for (var i = 0; i < attempts; i++) {
      final ctx = navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        action(ctx);
        return;
      }
      await Future<void>.delayed(interval);
    }
    debugPrint('[OneSignal] Context belum siap, aksi notifikasi dibatalkan');
  }

  bool _isInitialized = false;
  Completer<void> _initCompleter = Completer<void>();
  String? _pendingExternalId;
  final Map<String, String> _pendingTags = {};

  static Set<String> _cachedAnimeBookmarks = {};
  static Set<String> _cachedComicBookmarks = {};

  Future<bool> _ensureInitialized() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return false;
    if (_isInitialized) return true;
    try {
      await _initCompleter.future.timeout(const Duration(seconds: 12));
    } catch (_) {}
    return _isInitialized;
  }

  static const String kNotifModeKey = "notif_release_mode"; // 'all' atau 'bookmarked'
  static const String kAnimeNotifModeKey = "notif_anime_release_mode"; // 'all', 'bookmarked', 'off'
  static const String kComicNotifModeKey = "notif_comic_release_mode"; // 'all', 'bookmarked', 'off'
  static const String kBirthdayNotifEnabledKey = "notif_birthday_enabled"; // bool

 /// Mode notifikasi rilisan:
  String _notifMode = 'all';
  String _animeNotifMode = 'all';
  String _comicNotifMode = 'all';
  bool _birthdayNotifEnabled = true;

  String get notifMode => _notifMode;
  String get animeNotifMode => _animeNotifMode;
  String get comicNotifMode => _comicNotifMode;
  bool get birthdayNotifEnabled => _birthdayNotifEnabled;

  String get summaryLabel {
    final a = _animeNotifMode == 'all'
        ? 'Semua'
        : (_animeNotifMode == 'bookmarked' ? 'Bookmark' : 'Mati');
    final c = _comicNotifMode == 'all'
        ? 'Semua'
        : (_comicNotifMode == 'bookmarked' ? 'Bookmark' : 'Mati');
    final b = _birthdayNotifEnabled ? 'Aktif' : 'Mati';
    return 'Anime: $a • Komik: $c • Ultah: $b';
  }

 /// OneSignal Subscription ID (Player ID pengganti di SDK v5)
  String? get subscriptionId {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return null;
    return OneSignal.User.pushSubscription.id;
  }

 /// OneSignal Push Token (FCM Token)
  String? get pushToken {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return null;
    return OneSignal.User.pushSubscription.token;
  }

 /// Status apakah perangkat terdaftar/berlangganan ke OneSignal
  bool get isSubscribed {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return false;
    return OneSignal.User.pushSubscription.optedIn ?? false;
  }

 /// Status izin notifikasi sistem push
  bool get hasNotificationPermission {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return true;
    return OneSignal.Notifications.permission;
  }

 /// Meminta izin notifikasi secara eksplisit ke pengguna
  Future<bool> promptNotificationPermission() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return true;
    try {
      final res = await OneSignal.Notifications.requestPermission(true);
      return res;
    } catch (_) {
      return false;
    }
  }

 /// Cek apakah suatu comic slug ada di daftar bookmark (Synchronous & instant)
  bool isComicBookmarkedSync(String comicSlug) {
    if (comicSlug.isEmpty) return false;
    final clean = comicSlug.toLowerCase().replaceAll('/', '').trim();
    for (final s in _cachedComicBookmarks) {
      if (s == clean || clean.contains(s) || s.contains(clean)) {
        return true;
      }
    }
    return false;
  }

 /// Cek apakah suatu series_key / anime_id ada di daftar bookmark (Synchronous & instant)
  bool isAnimeBookmarkedSync(String animeKey) {
    if (animeKey.isEmpty) return false;
    final clean = animeKey.toLowerCase().replaceAll('/', '').trim();
    for (final id in _cachedAnimeBookmarks) {
      if (id == clean || clean.contains(id) || id.contains(clean)) {
        return true;
      }
    }
    return false;
  }

 /// Cek apakah suatu series_key / anime_id ada di daftar bookmark
  Future<bool> isAnimeBookmarked(String animeKey) async {
    if (animeKey.isEmpty) return false;
    if (isAnimeBookmarkedSync(animeKey)) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedList = prefs.getStringList('local_bookmarked_anime_ids') ?? [];
      final cleanKey = animeKey.toLowerCase().replaceAll('/', '').trim();
      for (final id in cachedList) {
        final cleanId = id.toLowerCase().replaceAll('/', '').trim();
        if (cleanId == cleanKey || cleanKey.contains(cleanId) || cleanId.contains(cleanKey)) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

 /// Cek apakah suatu comic slug ada di daftar bookmark
  Future<bool> isComicBookmarked(String comicSlug) async {
    if (comicSlug.isEmpty) return false;
    if (isComicBookmarkedSync(comicSlug)) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedList = prefs.getStringList('local_bookmarked_comic_slugs') ?? [];
      final cleanSlug = comicSlug.toLowerCase().replaceAll('/', '').trim();
      for (final s in cachedList) {
        final cleanS = s.toLowerCase().replaceAll('/', '').trim();
        if (cleanS == cleanSlug || cleanSlug.contains(cleanS) || cleanS.contains(cleanSlug)) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  String _computeCompositePreference() {
    if (_animeNotifMode == 'off' && _comicNotifMode == 'off') {
      return 'off';
    }
    if (_animeNotifMode == 'all' || _comicNotifMode == 'all') {
      return 'all';
    }
    if (_animeNotifMode == 'bookmarked' || _comicNotifMode == 'bookmarked' || _notifMode == 'bookmarked') {
      return 'bookmarked_only';
    }
    return 'all';
  }

 /// Ubah preferensi notifikasi anime ('all', 'bookmarked', atau 'off')
  Future<void> setAnimeNotifMode(String mode) async {
    _animeNotifMode = mode;
    _notifMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kAnimeNotifModeKey, mode);
    await prefs.setString(kNotifModeKey, mode);
    await addTag('notif_anime', mode);
    await addTag('notif_preference', _computeCompositePreference());
    _syncWithBackend();
  }

 /// Ubah preferensi notifikasi komik ('all', 'bookmarked', atau 'off')
  Future<void> setComicNotifMode(String mode) async {
    _comicNotifMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kComicNotifModeKey, mode);
    await addTag('notif_comic', mode);
    await addTag('notif_preference', _computeCompositePreference());
    _syncWithBackend();
  }

 /// Ubah preferensi notifikasi ulang tahun (true = aktif, false = mati)
  Future<void> setBirthdayNotifEnabled(bool enabled) async {
    _birthdayNotifEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kBirthdayNotifEnabledKey, enabled);
    await addTag('notif_birthday', enabled ? 'true' : 'false');
    _syncWithBackend();
  }

 /// Sinkronisasi preferensi notifikasi dari profil pengguna yang didapat dari server
  Future<void> syncFromServer(
    String serverMode, {
    String? animeMode,
    String? comicMode,
    bool? birthdayEnabled,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final aMode = animeMode ?? serverMode;
      final cMode = comicMode ?? serverMode;
      final bEnabled = birthdayEnabled ?? true;

      _notifMode = serverMode.isNotEmpty ? serverMode : 'all';
      _animeNotifMode = aMode.isNotEmpty ? aMode : _notifMode;
      _comicNotifMode = cMode.isNotEmpty ? cMode : _notifMode;
      _birthdayNotifEnabled = bEnabled;

      await prefs.setString(kNotifModeKey, _notifMode);
      await prefs.setString(kAnimeNotifModeKey, _animeNotifMode);
      await prefs.setString(kComicNotifModeKey, _comicNotifMode);
      await prefs.setBool(kBirthdayNotifEnabledKey, _birthdayNotifEnabled);

      await addTag('notif_anime', _animeNotifMode);
      await addTag('notif_comic', _comicNotifMode);
      await addTag('notif_birthday', _birthdayNotifEnabled ? 'true' : 'false');
      await addTag('notif_preference', _computeCompositePreference());

      _syncWithBackend();
    } catch (e) {
      debugPrint('[OneSignal] syncFromServer error: $e');
    }
  }

 /// Ubah preferensi notifikasi umum (backward compatible)
  Future<void> setNotifMode(String mode) async {
    _notifMode = (mode == 'bookmarked' || mode == 'off') ? mode : 'all';
    _animeNotifMode = _notifMode;
    _comicNotifMode = _notifMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kNotifModeKey, _notifMode);
    await prefs.setString(kAnimeNotifModeKey, _animeNotifMode);
    await prefs.setString(kComicNotifModeKey, _comicNotifMode);

    await addTag('notif_anime', _animeNotifMode);
    await addTag('notif_comic', _comicNotifMode);
    await addTag('notif_preference', _computeCompositePreference());

    _syncWithBackend();
  }

  void _syncWithBackend() async {
    try {
      final token = await TokenStore.access;
      if (token != null && token.isNotEmpty) {
        final String effectiveMode;
        if (_animeNotifMode == 'off' && _comicNotifMode == 'off') {
          effectiveMode = 'off';
        } else if (_animeNotifMode == 'all' || _comicNotifMode == 'all') {
          effectiveMode = 'all';
        } else if (_animeNotifMode == 'bookmarked' || _comicNotifMode == 'bookmarked' || _notifMode == 'bookmarked') {
          effectiveMode = 'bookmarked';
        } else {
          effectiveMode = 'all';
        }
        final subId = subscriptionId;
        final res = await ApiClient.instance.post(
          ApiEndpoints.userNotificationPreference,
          data: {
            'notif_mode': effectiveMode,
            'anime_notif_mode': _animeNotifMode,
            'comic_notif_mode': _comicNotifMode,
            'birthday_notif_enabled': _birthdayNotifEnabled,
            if (subId != null && subId.isNotEmpty) 'onesignal_id': subId,
            if (subId != null && subId.isNotEmpty) 'player_id': subId,
            if (subId != null && subId.isNotEmpty) 'subscription_id': subId,
            'onesignal_app_id': _activeAppId,
          },
        );
        debugPrint('[OneSignal] Synced preference to backend: ${res.statusCode} (mode: $effectiveMode, subId: $subId)');
      }
    } catch (e) {
      debugPrint('[OneSignal] Error syncing preference with backend: $e');
    }
  }

 /// Tampilkan modal pilihan preferensi notifikasi rilisan anime/komik
  static Future<void> showPreferenceModal(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final messenger = ScaffoldMessenger.of(context);

    void showSavedSnackBar(String text) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(text, style: const TextStyle(fontSize: 13)),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMetrics.cardRadius),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }

    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final animeMode = instance.animeNotifMode;
            final comicMode = instance.comicNotifMode;
            final birthdayEnabled = instance.birthdayNotifEnabled;

            Widget buildOptionTile({
              required String title,
              required String subtitle,
              required IconData icon,
              required Color color,
              required bool isSelected,
              required VoidCallback onTap,
            }) {
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppMetrics.tileRadius),
                  ),
                  child: Icon(icon, color: color, size: AppMetrics.iconSize),
                ),
                title: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: isDark ? Colors.white : AppColors.ink87,
                  ),
                ),
                subtitle: Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                  ),
                ),
                trailing: isSelected
                    ? Icon(
                        CupertinoIcons.checkmark_alt_circle_fill,
                        color: color,
                        size: 24,
                      )
                    : Icon(
                        CupertinoIcons.circle,
                        color: isDark ? Colors.white24 : AppColors.ink26,
                        size: 22,
                      ),
                onTap: onTap,
              );
            }

            Widget buildSectionHeader(
              String title,
              IconData icon,
              Color color,
            ) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
                child: Row(
                  children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 7),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: color,
                      ),
                    ),
                  ],
                ),
              );
            }

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.86,
              ),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkBackground
                    : AppColors.lightBackground,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppMetrics.sheetRadius),
                ),
                border: Border(
                  top: BorderSide(
                    color: isDark ? Colors.white12 : AppColors.ink12,
                    width: AppMetrics.borderWidth,
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 8),
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.lightTextMuted.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(
                          AppMetrics.pillRadius,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 12, 6),
                      child: Row(
                        children: [
                          Container(
                            width: AppMetrics.iconButtonSize,
                            height: AppMetrics.iconButtonSize,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(
                                0xFFFF9500,
                              ).withValues(alpha: 0.16),
                            ),
                            child: const Icon(
                              CupertinoIcons.bell_fill,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Pengaturan Notifikasi Push',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          BubbleIconButton(
                            icon: CupertinoIcons.xmark,
                            tooltip: 'Tutup',
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Atur notifikasi anime, komik, dan ulang tahun yang muncul di layar HP.',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                          ),
                        ),
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : AppColors.ink.withValues(alpha: 0.06),
                    ),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        children: [
             // 1. Anime Section
                          buildSectionHeader(
                            'NOTIFIKASI ANIME',
                            CupertinoIcons.play_rectangle_fill,
                            AppColors.primary,
                          ),
                          BubbleCard(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            radius: AppMetrics.cardRadius,
                            child: Column(
                              children: [
                                buildOptionTile(
                                  title: 'Semua Episode Baru',
                                  subtitle:
                                      'Terima notifikasi untuk semua anime yang baru rilis',
                                  icon: CupertinoIcons.bell_fill,
                                  color: AppColors.primary,
                                  isSelected: animeMode == 'all',
                                  onTap: () async {
                                    await instance.setAnimeNotifMode('all');
                                    setModalState(() {});
                                    showSavedSnackBar(
                                      'Notifikasi Anime: Semua Rilisan Baru',
                                    );
                                  },
                                ),
                                Divider(
                                  height: 1,
                                  indent: 68,
                                  color: (isDark ? Colors.white : AppColors.ink)
                                      .withValues(alpha: 0.06),
                                ),
                                buildOptionTile(
                                  title: 'Khusus Anime Bookmark',
                                  subtitle:
                                      'Hanya anime yang sudah Anda simpan di daftar Bookmark',
                                  icon: CupertinoIcons.bookmark_fill,
                                  color: AppColors.primary,
                                  isSelected: animeMode == 'bookmarked',
                                  onTap: () async {
                                    await instance.setAnimeNotifMode(
                                      'bookmarked',
                                    );
                                    setModalState(() {});
                                    showSavedSnackBar(
                                      'Notifikasi Anime: Khusus Anime Bookmark',
                                    );
                                  },
                                ),
                                Divider(
                                  height: 1,
                                  indent: 68,
                                  color: (isDark ? Colors.white : AppColors.ink)
                                      .withValues(alpha: 0.06),
                                ),
                                buildOptionTile(
                                  title: 'Matikan Notifikasi Anime',
                                  subtitle:
                                      'Tidak menerima notifikasi push untuk rilisan anime',
                                  icon: CupertinoIcons.bell_slash_fill,
                                  color: AppColors.lightTextMuted,
                                  isSelected: animeMode == 'off',
                                  onTap: () async {
                                    await instance.setAnimeNotifMode('off');
                                    setModalState(() {});
                                    showSavedSnackBar(
                                      'Notifikasi Anime: Dimatikan',
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 8),

             // 2. Comic Section
                          buildSectionHeader(
                            'NOTIFIKASI KOMIK',
                            CupertinoIcons.book_fill,
                            AppColors.primary,
                          ),
                          BubbleCard(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            radius: AppMetrics.cardRadius,
                            child: Column(
                              children: [
                                buildOptionTile(
                                  title: 'Semua Chapter Baru',
                                  subtitle:
                                      'Terima notifikasi untuk semua komik yang baru rilis',
                                  icon: CupertinoIcons.bell_fill,
                                  color: AppColors.primary,
                                  isSelected: comicMode == 'all',
                                  onTap: () async {
                                    await instance.setComicNotifMode('all');
                                    setModalState(() {});
                                    showSavedSnackBar(
                                      'Notifikasi Komik: Semua Chapter Baru',
                                    );
                                  },
                                ),
                                Divider(
                                  height: 1,
                                  indent: 68,
                                  color: (isDark ? Colors.white : AppColors.ink)
                                      .withValues(alpha: 0.06),
                                ),
                                buildOptionTile(
                                  title: 'Khusus Komik Bookmark',
                                  subtitle:
                                      'Hanya komik yang sudah Anda simpan di daftar Bookmark',
                                  icon: CupertinoIcons.bookmark_fill,
                                  color: AppColors.primary,
                                  isSelected: comicMode == 'bookmarked',
                                  onTap: () async {
                                    await instance.setComicNotifMode(
                                      'bookmarked',
                                    );
                                    setModalState(() {});
                                    showSavedSnackBar(
                                      'Notifikasi Komik: Khusus Komik Bookmark',
                                    );
                                  },
                                ),
                                Divider(
                                  height: 1,
                                  indent: 68,
                                  color: (isDark ? Colors.white : AppColors.ink)
                                      .withValues(alpha: 0.06),
                                ),
                                buildOptionTile(
                                  title: 'Matikan Notifikasi Komik',
                                  subtitle:
                                      'Tidak menerima notifikasi push untuk rilisan komik',
                                  icon: CupertinoIcons.bell_slash_fill,
                                  color: AppColors.lightTextMuted,
                                  isSelected: comicMode == 'off',
                                  onTap: () async {
                                    await instance.setComicNotifMode('off');
                                    setModalState(() {});
                                    showSavedSnackBar(
                                      'Notifikasi Komik: Dimatikan',
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 8),

             // 3. Birthday Section
                          buildSectionHeader(
                            'NOTIFIKASI ULANG TAHUN',
                            CupertinoIcons.gift_fill,
                            AppColors.primary,
                          ),
                          BubbleCard(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            radius: AppMetrics.cardRadius,
                            child: Column(
                              children: [
                                buildOptionTile(
                                  title: 'Aktifkan Notifikasi Ulang Tahun',
                                  subtitle:
                                      'Terima ucapan ulang tahun & info ulang tahun teman di Moko',
                                  icon: CupertinoIcons.gift_fill,
                                  color: AppColors.primary,
                                  isSelected: birthdayEnabled,
                                  onTap: () async {
                                    await instance.setBirthdayNotifEnabled(
                                      true,
                                    );
                                    setModalState(() {});
                                    showSavedSnackBar(
                                      'Notifikasi Ulang Tahun: Diaktifkan 🎂',
                                    );
                                  },
                                ),
                                Divider(
                                  height: 1,
                                  indent: 68,
                                  color: (isDark ? Colors.white : AppColors.ink)
                                      .withValues(alpha: 0.06),
                                ),
                                buildOptionTile(
                                  title: 'Matikan Notifikasi Ulang Tahun',
                                  subtitle:
                                      'Tidak menerima pemberitahuan push untuk ulang tahun',
                                  icon: CupertinoIcons.bell_slash_fill,
                                  color: AppColors.lightTextMuted,
                                  isSelected: !birthdayEnabled,
                                  onTap: () async {
                                    await instance.setBirthdayNotifEnabled(
                                      false,
                                    );
                                    setModalState(() {});
                                    showSavedSnackBar(
                                      'Notifikasi Ulang Tahun: Dimatikan',
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

 /// Simpan atau hapus anime ID dari cache bookmark notifikasi lokal
  static Future<void> syncBookmarkCache(String animeId, bool isAdded) async {
    try {
      final clean = animeId.trim().toLowerCase();
      if (clean.isEmpty) return;
      if (isAdded) {
        _cachedAnimeBookmarks.add(clean);
      } else {
        _cachedAnimeBookmarks.remove(clean);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('local_bookmarked_anime_ids', _cachedAnimeBookmarks.toList());
    } catch (_) {}
  }

 /// Sinkronkan seluruh list bookmark anime dari server ke lokal
  static Future<void> syncAllBookmarks(List<String> animeIds) async {
    try {
      final cleanList = animeIds.map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
      _cachedAnimeBookmarks = cleanList;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('local_bookmarked_anime_ids', cleanList.toList());
    } catch (_) {}
  }

 /// Simpan atau hapus komik slug dari cache bookmark notifikasi lokal
  static Future<void> syncComicBookmarkCache(String slug, bool isAdded) async {
    try {
      final clean = slug.trim().toLowerCase();
      if (clean.isEmpty) return;
      if (isAdded) {
        _cachedComicBookmarks.add(clean);
      } else {
        _cachedComicBookmarks.remove(clean);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('local_bookmarked_comic_slugs', _cachedComicBookmarks.toList());
    } catch (_) {}
  }

 /// Sinkronkan seluruh list bookmark komik dari server ke lokal
  static Future<void> syncAllComicBookmarks(List<String> slugs) async {
    try {
      final cleanList = slugs.map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
      _cachedComicBookmarks = cleanList;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('local_bookmarked_comic_slugs', cleanList.toList());
    } catch (_) {}
  }

 /// Sinkronkan seluruh bookmark anime & komik dari server di background
  static Future<void> syncBookmarksFromServer() async {
    try {
      final token = await TokenStore.access;
      if (token == null || token.isEmpty) return;

      final results = await Future.wait([
        AnimeRepository.instance.bookmarks().catchError((_) => <AnimeModel>[]),
        ComicRepository.instance.bookmarks().catchError((_) => <ComicModel>[]),
      ]);

      final animeList = results[0] as List<AnimeModel>;
      final animeKeys = <String>[];
      for (final a in animeList) {
        if (a.id.isNotEmpty) animeKeys.add(a.id);
        if (a.url != null && a.url!.isNotEmpty) {
          final sKey = a.url!.split('series=').last.split('&').first;
          if (sKey.isNotEmpty) animeKeys.add(sKey);
        }
      }
      if (animeKeys.isNotEmpty) await syncAllBookmarks(animeKeys);

      final comicList = results[1] as List<ComicModel>;
      final comicSlugs = <String>[];
      for (final c in comicList) {
        if (c.slug.isNotEmpty) comicSlugs.add(c.slug);
      }
      if (comicSlugs.isNotEmpty) await syncAllComicBookmarks(comicSlugs);
      debugPrint('[OneSignal] Successfully preloaded ${animeKeys.length} anime & ${comicSlugs.length} comic bookmarks');
    } catch (e) {
      debugPrint('[OneSignal] syncBookmarksFromServer error: $e');
    }
  }

 /// Inisialisasi OneSignal (Aman di Android, iOS, Desktop, dan Web)
  Future<void> init([String? customAppId]) async {
  // OneSignal native SDK hanya aktif di Android & iOS
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      debugPrint('[OneSignal] Skipped on non-mobile platform (${Platform.operatingSystem})');
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
      return;
    }

    if (_isInitialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final storedCustom = prefs.getString(_kCustomAppIdKey);
      if (storedCustom != null && storedCustom != defaultAppId) {
        await prefs.remove(_kCustomAppIdKey);
      }
      final appId = customAppId ?? prefs.getString(_kCustomAppIdKey) ?? defaultAppId;
      _activeAppId = appId;

      if (appId.isEmpty) {
        debugPrint('[OneSignal] Warning: App ID belum dikonfigurasi.');
        if (!_initCompleter.isCompleted) {
          _initCompleter.complete();
        }
        return;
      }

      _notifMode = prefs.getString(kNotifModeKey) ?? 'all';
      _animeNotifMode = prefs.getString(kAnimeNotifModeKey) ?? _notifMode;
      _comicNotifMode = prefs.getString(kComicNotifModeKey) ?? _notifMode;
      _birthdayNotifEnabled = prefs.getBool(kBirthdayNotifEnabledKey) ?? true;

   // Sinkronkan cache in-memory bookmark agar pengecekan instan (0ms)
      _cachedAnimeBookmarks = (prefs.getStringList('local_bookmarked_anime_ids') ?? [])
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet();
      _cachedComicBookmarks = (prefs.getStringList('local_bookmarked_comic_slugs') ?? [])
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet();

   // Sinkronkan bookmark segar dari server di background
      unawaited(syncBookmarksFromServer());

   // 1. Set log level debug agar terlihat jelas proses registrasi di logcat
      OneSignal.Debug.setLogLevel(OSLogLevel.debug);

   // 2. Inisialisasi SDK OneSignal
      debugPrint('[OneSignal] Initializing SDK with App ID: $appId');
      OneSignal.initialize(appId);

   // 3. Listener saat notifikasi tiba di foreground (Pastikan tampil di layar)
      OneSignal.Notifications.addForegroundWillDisplayListener((event) {
        debugPrint('[OneSignal] Notification received in foreground: ${event.notification.title}');
        UniversalNotificationService.instance.refreshUnreadCounts();
        final data = event.notification.additionalData;
        final type = data?['type']?.toString().toLowerCase() ?? '';
        final category = data?['category']?.toString().toLowerCase() ?? '';
        final title = (event.notification.title ?? '').toLowerCase();
        final body = (event.notification.body ?? '').toLowerCase();

        if (type == 'announcement') {
          AnnouncementRepository.instance.fetchActiveAnnouncements(forceRefresh: true);
        }

        final isBirthdayNotif = type == 'user_birthday' ||
            type == 'birthday' ||
            type == 'birthday_greeting' ||
            category == 'birthday' ||
            category == 'user_birthday' ||
            title.contains('ulang tahun') ||
            title.contains('happy birthday') ||
            title.contains('hbd') ||
            body.contains('ulang tahun') ||
            body.contains('happy birthday');

    // Filter notifikasi Ulang Tahun
        if (isBirthdayNotif) {
          if (!_birthdayNotifEnabled) {
            debugPrint('[OneSignal] Notifikasi ulang tahun diblokir karena dinonaktifkan oleh pengguna');
            event.preventDefault();
            return;
          }
          event.notification.display();
          return;
        }

        final isComicNotif = type == 'comic_chapter' ||
            type == 'comic' ||
            type == 'comic_release' ||
            type == 'comic_update' ||
            type == 'chapter_release' ||
            type == 'chapter' ||
            type == 'manga' ||
            type == 'manhwa' ||
            type == 'manhua' ||
            category == 'comic' ||
            category == 'manga' ||
            (data?['comic_slug'] != null) ||
            (data?['comic_id'] != null) ||
            (data?['chapter_id'] != null) ||
            title.contains('komik') ||
            title.contains('chapter') ||
            title.contains('manga') ||
            title.contains('manhwa') ||
            body.contains('komik') ||
            body.contains('chapter');

    // Filter notifikasi Komik
        if (isComicNotif) {
          if (_comicNotifMode == 'off') {
            debugPrint('[OneSignal] Notifikasi komik diblokir karena dinonaktifkan');
            event.preventDefault();
            return;
          }
          if (_comicNotifMode == 'bookmarked') {
            final slug = _extractComicSlug(data);
            if (slug.isNotEmpty && !isComicBookmarkedSync(slug)) {
              debugPrint('[OneSignal] Notifikasi komik diblokir karena komik tidak di-bookmark ($slug)');
              event.preventDefault();
              return;
            }
          }
        }

    // Filter notifikasi Anime
        final isAnimeNotif = type == 'anime_episode' ||
            type == 'anime' ||
            category == 'anime' ||
            data?['series_key'] != null ||
            data?['anime_id'] != null;

        if (isAnimeNotif && !isComicNotif) {
          if (_animeNotifMode == 'off') {
            debugPrint('[OneSignal] Notifikasi anime diblokir karena dinonaktifkan');
            event.preventDefault();
            return;
          }
          if (_animeNotifMode == 'bookmarked') {
            final key = _extractAnimeKey(data);
            if (key.isNotEmpty && !isAnimeBookmarkedSync(key)) {
              debugPrint('[OneSignal] Notifikasi anime diblokir karena anime tidak di-bookmark ($key)');
              event.preventDefault();
              return;
            }
          }
        }

    // Tampilkan banner notifikasi di status bar / heads-up
        event.notification.display();
      });

   // 4. Listener saat notifikasi DIKETUK/DIKLIK oleh pengguna (Langsung buka anime/komik)
      OneSignal.Notifications.addClickListener(_handleNotificationClicked);

   // 5. Observer perubahan status push subscription (Player ID v5)
      OneSignal.User.pushSubscription.addObserver((state) {
        debugPrint('[OneSignal] Subscription state changed: id=${state.current.id}, token=${state.current.token}, optedIn=${state.current.optedIn}');
        _syncWithBackend();
      });

   // 6. Tandai inisialisasi berhasil SEGERA (agar tidak memblokir login atau tag)
      _isInitialized = true;
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }

   // 7. Request izin notifikasi di background (non-blocking agar tidak menggantung UI startup)
      unawaited(
        OneSignal.Notifications.requestPermission(true).then((granted) {
          debugPrint('[OneSignal] Notification permission granted: $granted');
        }).catchError((e) {
          debugPrint('[OneSignal] Notification permission request error: $e');
        }),
      );

   // 8. Sinkronkan preferensi tag awal
      await addTag('notif_preference', _computeCompositePreference());
      await addTag('notif_anime', _animeNotifMode);
      await addTag('notif_comic', _comicNotifMode);
      await addTag('notif_birthday', _birthdayNotifEnabled ? 'true' : 'false');
      await addTag('birthday_notif_enabled', _birthdayNotifEnabled ? 'true' : 'false');

   // Flush pending login jika dipanggil sebelum inisialisasi selesai
      if (_pendingExternalId != null) {
        final extId = _pendingExternalId!;
        try {
          await OneSignal.login(extId);
          debugPrint('[OneSignal] Flushed pending login with ID: $extId');
        } catch (e) {
          debugPrint('[OneSignal] Flushed pending login error: $e');
        }
      }

   // Flush pending tags
      if (_pendingTags.isNotEmpty) {
        final entries = Map<String, String>.from(_pendingTags).entries;
        for (final entry in entries) {
          try {
            await OneSignal.User.addTagWithKey(entry.key, entry.value);
          } catch (_) {}
        }
      }

      final currentSubId = OneSignal.User.pushSubscription.id;
      debugPrint('[OneSignal] Initialized successfully for App ID: $appId (SubId: $currentSubId)');
      _syncWithBackend();
    } catch (e) {
      debugPrint('[OneSignal] Initialization error: $e');
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
    }
  }

  static String _extractComicSlug(Map? data) {
    if (data == null) return '';
    var slug = (data['comic_slug'] ??
            data['slug'] ??
            data['comic_id'] ??
            data['comicSlug'] ??
            data['comicId'] ??
            data['series_slug'] ??
            data['id'] ??
            '')
        .toString()
        .trim();
    if (slug.isEmpty && data['endpoint'] != null) {
      slug = ComicModel.extractCleanSlug(data['endpoint'].toString());
    }
    if (slug.isEmpty && data['url'] != null) {
      slug = ComicModel.extractCleanSlug(data['url'].toString());
    }
    if (slug.isEmpty && data['chapter_id'] != null) {
      final chId = data['chapter_id'].toString().trim();
      final m = RegExp(r'^(.*?)(?:-chapter|\/chapter)', caseSensitive: false).firstMatch(chId);
      if (m != null && m.group(1) != null) {
        slug = m.group(1)!;
      }
    }
    return ComicModel.extractCleanSlug(slug);
  }

  static String _extractAnimeKey(Map? data) {
    if (data == null) return '';
    var key = (data['series_key'] ??
            data['seriesKey'] ??
            data['anime_id'] ??
            data['animeId'] ??
            data['id'] ??
            '')
        .toString()
        .trim();
    if (key.isEmpty && data['url'] != null) {
      final urlStr = data['url'].toString();
      final m = RegExp(r'series=([^&]+)').firstMatch(urlStr);
      if (m != null) key = m.group(1)!;
    }
    return key;
  }

 /// Menangani aksi klik notifikasi (Membuka anime, komik, atau modal ulang tahun)
  void _handleNotificationClicked(OSNotificationClickEvent event) {
    try {
      final data = event.notification.additionalData;
      debugPrint('[OneSignal] Notification clicked, additionalData: $data');

      final type = data?['type']?.toString().toLowerCase() ?? '';
      final category = data?['category']?.toString().toLowerCase() ?? '';
      final notifTitle = (event.notification.title ?? '').toLowerCase();
      final notifBody = (event.notification.body ?? '').toLowerCase();

      final isBirthday = type == 'user_birthday' ||
          type == 'birthday' ||
          type == 'birthday_greeting' ||
          category == 'birthday' ||
          category == 'user_birthday' ||
          notifTitle.contains('ulang tahun') ||
          notifTitle.contains('happy birthday') ||
          notifTitle.contains('hbd') ||
          notifBody.contains('ulang tahun') ||
          notifBody.contains('happy birthday');

   // Navigasi ke Modal Notifikasi jika notifikasi adalah ulang tahun
      if (isBirthday) {
        _whenContextReady((ctx) => UniversalNotificationModal.show(ctx));
        return;
      }

      if (data == null) return;

   // Navigasi ke Dialog Pemberitahuan jika type adalah announcement
      if (type == 'announcement') {
        final title = data['title']?.toString() ?? 'Pemberitahuan';
        final content = data['content']?.toString() ?? '';
        final badge = data['badge']?.toString() ?? 'PENGUMUMAN';
        final id = int.tryParse(data['id']?.toString() ?? '0') ?? 0;
        final actionUrl = data['action_url']?.toString();
        final actionLabel = data['action_label']?.toString();

        final item = AnnouncementModel(
          id: id,
          title: title,
          content: content,
          badge: badge,
          actionUrl: actionUrl,
          actionLabel: actionLabel,
        );

        AnnouncementRepository.instance.addOrUpdateFromPush(item);

        _whenContextReady((ctx) => AnnouncementBanner.showDetail(ctx, item));
        return;      }

   // Deteksi dan navigasi notifikasi Komik (mencegah komik salah dibuka sebagai anime)
      final isComic = type == 'comic_chapter' ||
          type == 'comic' ||
          type == 'comic_release' ||
          type == 'comic_update' ||
          type == 'chapter_release' ||
          type == 'chapter' ||
          type == 'manga' ||
          type == 'manhwa' ||
          type == 'manhua' ||
          category == 'comic' ||
          category == 'manga' ||
          data.containsKey('comic_slug') ||
          data.containsKey('comic_id') ||
          data.containsKey('chapter_id') ||
          notifTitle.contains('komik') ||
          notifTitle.contains('chapter') ||
          notifTitle.contains('manga') ||
          notifTitle.contains('manhwa') ||
          notifBody.contains('komik') ||
          notifBody.contains('chapter') ||
          (data['url']?.toString().contains('/comic/') ?? false) ||
          (data['url']?.toString().contains('/komik/') ?? false) ||
          (data['url']?.toString().contains('/manga/') ?? false);

      if (isComic) {
        final cleanSlug = _extractComicSlug(data);
        if (cleanSlug.isNotEmpty) {
          _whenNavigatorReady(
            (nav) => nav.push(
              CupertinoPageRoute(
                builder: (_) => ComicDetailScreen(slug: cleanSlug),
              ),
            ),
          );
          return;
        }
      }

   // Navigasi ke Anime (default)
      final seriesKey = data['series_key']?.toString();
      final url = data['url']?.toString();
      final targetId = (seriesKey != null && seriesKey.isNotEmpty) ? seriesKey : url;

      if (targetId != null && targetId.isNotEmpty) {
    // Double check jangan sampai URL komik dibuka di player/detail anime
        final lowerTarget = targetId.toLowerCase();
        if (lowerTarget.contains('/comic/') || lowerTarget.contains('/komik/') || lowerTarget.contains('/manga/')) {
          final cleanSlug = ComicModel.extractCleanSlug(targetId);
          if (cleanSlug.isNotEmpty) {
            _whenNavigatorReady(
              (nav) => nav.push(
                CupertinoPageRoute(
                  builder: (_) => ComicDetailScreen(slug: cleanSlug),
                ),
              ),
            );
            return;
          }
        }

        _whenNavigatorReady(
          (nav) => nav.push(
            CupertinoPageRoute(
              builder: (_) => AnimeDetailScreen(animeId: targetId),
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('[OneSignal] Error handling click event: $e');
    }
  }

 /// Hubungkan ID User login dengan OneSignal untuk segmentasi personal
  Future<void> login(String externalId) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    _pendingExternalId = externalId;
    final ready = await _ensureInitialized();
    if (!ready) return;
    try {
      await OneSignal.login(externalId);
      debugPrint('[OneSignal] login success: externalId $externalId');
      _syncWithBackend();
    } catch (e) {
      debugPrint('[OneSignal] login error: $e');
    }
  }

 /// Logout ID User dari OneSignal
  Future<void> logout() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    _pendingExternalId = null;
    final ready = await _ensureInitialized();
    if (!ready) return;
    try {
      await OneSignal.logout();
      debugPrint('[OneSignal] logout success');
    } catch (e) {
      debugPrint('[OneSignal] logout error: $e');
    }
  }

 /// Tambah custom tag user
  Future<void> addTag(String key, String value) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    _pendingTags[key] = value;
    final ready = await _ensureInitialized();
    if (!ready) return;
    try {
      await OneSignal.User.addTagWithKey(key, value);
    } catch (e) {
      debugPrint('[OneSignal] addTag error ($key: $value): $e');
    }
  }

 /// Hapus custom tag user
  Future<void> removeTag(String key) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    _pendingTags.remove(key);
    final ready = await _ensureInitialized();
    if (!ready) return;
    try {
      await OneSignal.User.removeTag(key);
    } catch (e) {
      debugPrint('[OneSignal] removeTag error ($key): $e');
    }
  }

 /// Sinkronisasi tag pengguna untuk notifikasi OneSignal (termasuk tanggal lahir, ultah, preferensi)
  Future<void> syncUserTags(UserModel user) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    try {
      final uidStr = user.id > 0 ? user.id.toString() : null;
      if (uidStr != null) {
        await login(uidStr);
      }

      await addTag('user_id', user.id > 0 ? user.id.toString() : '');
      await addTag('username', user.username);
      await addTag('notif_birthday', user.birthdayNotifEnabled ? 'true' : 'false');
      await addTag('birthday_notif_enabled', user.birthdayNotifEnabled ? 'true' : 'false');

      if (user.displayName != null && user.displayName!.isNotEmpty) {
        await addTag('display_name', user.displayName!);
      }

      final dobStr = user.tanggalLahir;
      final dob = _parseBirthDate(dobStr);

      if (dob != null && user.birthdayNotifEnabled) {
        final mStr = dob.month.toString().padLeft(2, '0');
        final dStr = dob.day.toString().padLeft(2, '0');
        final yStr = dob.year.toString().padLeft(4, '0');
        final fullDob = '$yStr-$mStr-$dStr';
        final monthDay = '$mStr-$dStr';

        await addTag('birth_date', fullDob);
        await addTag('birth_month', mStr);
        await addTag('birth_day', dStr);
        await addTag('birth_month_day', monthDay);
        await addTag('birthday_month_day', monthDay);
        await addTag('tanggal_lahir', fullDob);
        await addTag('user_birthday', fullDob);
        await addTag('is_birthday_today', user.isBirthdayToday ? 'true' : 'false');
      } else {
        await removeTag('birth_date');
        await removeTag('birth_month');
        await removeTag('birth_day');
        await removeTag('birth_month_day');
        await removeTag('birthday_month_day');
        await removeTag('user_birthday');
        await removeTag('tanggal_lahir');
      }

      debugPrint('[OneSignal] Synced user tags for ${user.username} (DOB: $dobStr, birthdayNotif: ${user.birthdayNotifEnabled})');
    } catch (e) {
      debugPrint('[OneSignal] syncUserTags error: $e');
    }
  }

  static DateTime? _parseBirthDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final s = raw.trim();
    final dt = DateTime.tryParse(s);
    if (dt != null) return dt;

    final parts = s.split(RegExp(r'[-/.]'));
    if (parts.length == 3) {
      final p0 = int.tryParse(parts[0]);
      final p1 = int.tryParse(parts[1]);
      final p2 = int.tryParse(parts[2]);
      if (p0 != null && p1 != null && p2 != null) {
        if (p0 > 1000) {
          return DateTime(p0, p1, p2);
        } else if (p2 > 1000) {
          return DateTime(p2, p1, p0);
        }
      }
    }
    return null;
  }

 /// Update App ID secara dinamis jika diperlukan
  Future<void> updateAppId(String newAppId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCustomAppIdKey, newAppId);
    _isInitialized = false;
    _initCompleter = Completer<void>();
    await init(newAppId);
  }
}
