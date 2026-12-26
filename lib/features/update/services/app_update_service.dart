import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/api_config.dart';
import '../data/models/app_update_model.dart';
import '../presentation/app_update_dialog.dart';

class AppUpdateService {
  AppUpdateService._();
  static final AppUpdateService instance = AppUpdateService._();

  static const String currentVersion = '1.3.6';
  static const int currentBuildNumber = 10146;

  static const UpdateChangelogItem _latestChangelog146 = UpdateChangelogItem(
    version: '1.3.6',
    date: '2026-12-26',
    changes:
        '**Versi 1.3.6 build 10146 - Tanpa Hitam Pekat, Semua Arang Keunguan!**\n'
        '• **Hitam Pekat Dihapus** - Semua permukaan hitam pekat diganti arang keunguan: player, reader komik/novel, splash, dialog, sheet, kartu, dan latar aplikasi.\n'
        '• **Tombol & Chip Amber** - Tombol utama dan chip terpilih yang tadinya putih/hitam monokrom kini amber dengan teks gelap arang.\n'
        '• **Dialog & Sheet Selaras** - Dialog konfirmasi, menu pilihan, switch, pencarian, dan indikator loading kini mengikuti identitas Moko, bukan gaya bawaan biru-putih.\n'
        '• **Ikon Satu Keluarga** - Ikon sisa gaya lama disatukan ke ikon garis yang sama di player, reader, dan pengaturan.\n'
        '• **Tetap Ringan** - Tanpa blur, semua tombol dan fitur tetap seperti sebelumnya.',
  );

  static const UpdateChangelogItem _latestChangelog145 = UpdateChangelogItem(
    version: '1.3.6',
    date: '2026-12-26',
    changes:
        '**Versi 1.3.6 build 10145 - Tampilan Konsisten di Semua Layar!**\n'
        '• **Satu Warna, Satu Gaya** - Arang keunguan, amber, dan coral kini seragam di beranda, pencarian, detail, player, reader, profil, chat, pengaturan, dialog, dan widget. Warna oranye/abu lama yang menyimpang disatukan.\n'
        '• **Bubble Seragam** - Kartu, tombol, chip, thumbnail, sheet, dan dialog memakai satu skala lengkung yang sama, tidak ada lagi sudut kotak yang menyempil.\n'
        '• **Tipografi & Ikon Rapi** - Ukuran teks dan ikon diselaraskan satu tangga di semua layar, satu font untuk seluruh aplikasi.\n'
        '• **Kontrol Selaras** - Switch, slider, checkbox, form garis bawah, toast, loading, dan layar kosong/error kini satu gaya di mana pun.\n'
        '• **Tetap Ringan** - Tanpa blur, semua tombol dan fitur tetap seperti sebelumnya.',
  );

  static const UpdateChangelogItem _latestChangelog143 = UpdateChangelogItem(
    version: '1.3.6',
    date: '2026-12-25',
    changes:
        '**Versi 1.3.6 build 10144 - Identitas Baru, Login & Update Tanpa Login!**\n'
        '• **Update Tanpa Login** - Cek pembaruan otomatis saat aplikasi dibuka, bisa unduh dan pasang langsung tanpa masuk akun. Tombol Cek Pembaruan juga ada di layar masuk.\n'
        '• **Login Google Diperbaiki** - Masuk dengan Google kini memakai project Moko baru yang sesuai tanda tangan aplikasi.\n'
        '• **Sinema Anime Malam** - Warna baru arang keunguan dengan aksen amber hangat dan coral di semua layar: beranda, komik, drama, detail, profil, pencarian, reader, dan player.\n'
        '• **Bubble Tetap** - Navigasi pill melayang, kartu membulat, tombol dan chip kapsul tetap dipertahankan dan ringan tanpa blur.\n'
        '• **Player Selaras** - Progress dan kontrol kapsul player mengikuti aksen amber, wakelock dan tahan layar 2x tetap.\n'
        '• **Splash & Widget Selaras** - Layar pembuka dan widget layar utama mengikuti identitas baru.',
  );

  static const UpdateChangelogItem _latestChangelog132 = UpdateChangelogItem(
    version: '1.3.6',
    date: '2026-12-25',
    changes:
        ' **Versi 1.3.6 - Perbaikan Stabilitas & Peningkatan Performa!**\n'
        '• **Geser Antar Halaman** - Tab utama kini bisa digeser kiri-kanan mengikuti jari.\n'
        '• **Player Lebih Ringan** - Pemutar video diganti yang lebih ringan dan lancar.\n'
        '• **Lebih Ringan** - Ukuran aplikasi dibuat jauh lebih kecil dan ringan di HP 32-bit maupun 64-bit.\n'
        '• **Perbaikan Layar Hitam** - Aplikasi kini langsung menampilkan layar pembuka saat dibuka, termasuk sesudah update, tanpa layar hitam kosong.\n'
        '• **UI Lebih Ringan** - Layar dan player dibuat lebih ringan dan lancar, tidak terasa berat atau kaku.\n'
        '• **Perbaikan Gestur Player** - Geser volume/kecerahan kini tidak sensitif lagi dan mengikuti player standar; masuk/keluar fullscreen lebih rapi tanpa nyangkut orientasi.\n'
        '• **Perbaikan Nobar** - Membuat room nobar kini langsung terbuka tanpa menunggu stream selesai dimuat; video menyusul otomatis begitu siap.\n'
        '• **Perbaikan Stabilitas** - Perbaikan stabilitas dan peningkatan performa di berbagai bagian aplikasi.\n'
        '• **Perbaikan Pemutar Video** - Resolusi dan server video kini hanya berubah saat dipilih manual; video yang macet menampilkan pesan jelas beserta tombol coba lagi.\n'
        '• **Perbaikan Daftar Episode** - Daftar episode kini lengkap dan kualitas video pilihan tetap dipertahankan saat mencoba lagi.\n'
        '• **Perbaikan Server Cadangan** - Server cadangan video kini lebih andal dan dapat memutar video dengan normal.\n'
        '• **Pilihan Server Video Baru** - Pemutar video kini menyediakan pilihan server tambahan; bila satu server bermasalah, pengguna dapat berpindah server secara manual dengan mudah.\n'
        '• **Perbaikan Pemutar Video** - Pemutar video kini tetap menahan buffer saat tersendat dan melanjutkan sendiri saat data tiba.\n'
        '• **Perbaikan Pemutar Video** - Bila resolusi yang dipilih tidak tersedia, pemutar kini kembali otomatis ke resolusi sebelumnya yang sedang diputar; server video tidak pernah berpindah sendiri.\n'
        '• **Lanjutkan Menonton** - Layar detail anime kini menampilkan episode yang sedang ditonton beserta posisinya; episode yang sudah selesai tetap ditandai hijau.\n'
        '• **Auto Scroll Komik** - Reader komik kini punya tombol auto-scroll dengan pengatur kecepatan; scroll manual menghentikan auto-scroll.\n'
        '• **Penyelarasan UI Komik Dewasa** - Tampilan Komik dewasa kini selaras dengan Komik biasa: beranda, pencarian, jelajah, detail, dan reader memakai komponen dan tata letak yang sama.\n'
        '• **Perbaikan Provider Drama** - Memilih provider di tab Drama kini langsung berpindah dan menampilkan loading sampai konten provider itu tampil; bila gagal, ada tombol coba lagi.\n'
        '• **Perbaikan Popup Update** - Deteksi versi kini memakai build 10132 agar tidak lagi mengira versi masih 1.3.1.\n'
        'Perbaikan Layar Mati Saat Menonton - Layar tidak lagi mati sendiri di tengah menonton, termasuk player Drama.\n'
        'Rombak Tampilan Player - Kontrol nonton lebih rapi dan premium di semua player, dan Drama kini bisa tahan layar untuk kecepatan 2x.\n'
        '• **Hasil Testing Menyeluruh** - Perbaikan dari pengujian menyeluruh di berbagai bagian aplikasi.\n'
        '• **Perbaikan Audio Player Tertutup** - Audio tidak lagi tetap berbunyi sesudah player ditutup.\n'
        '• **Perbaikan Ganti Server/Episode** - Perpindahan server dan episode kini lebih aman tanpa bentrok.\n'
        '• **Perbaikan Lanjutkan Menonton** - Posisi menonton tersimpan dan dilanjutkan lebih akurat.\n'
        '• **Reader Layar Tetap Nyala** - Layar tidak mati saat membaca komik/novel.\n'
        '• **Kualitas Video** - Pilihan kualitas yang tidak tersedia dihapus.',
  );

  static const UpdateChangelogItem _latestChangelog131 = UpdateChangelogItem(
    version: '1.3.1',
    date: '2026-11-30',
    changes:
        ' **Versi 1.3.1 - Redesain UI Bubble Seragam & Penyempurnaan UX!**\n'
        '• **UI Bubble Seragam di Seluruh Aplikasi** - Pembaruan menyeluruh pada Beranda, Jadwal, Genre, Daftar, Leaderboard, Search, Profil, Komponen Notifikasi, dan Pengumuman.\n'
        '• **Perbaikan Tab & Pemutar zPic** - Mendukung tab For you, Hot 24h, dan Random serta tampilan pemutar nonton yang lebih bersih.\n'
        '• **Redesain Check-in XP Harian** - Kartu klaim XP & streak lebih lapang dan mudah dibaca.\n'
        '• **Peningkatan Kontrol & Navigasi** - Bottom navigation bar, modal, dan form lebih proporsional.',
  );

 /// Notifier untuk update yang tersedia (agar UI profil & navbar dapat merespons tanpa pop-up)
  final ValueNotifier<AppUpdateModel?> availableUpdateNotifier = ValueNotifier<AppUpdateModel?>(null);
  AppUpdateModel? get availableUpdate => availableUpdateNotifier.value;

  /// Kunci penolakan dialog update otomatis per versi+build, supaya
  /// dialog tidak muncul lagi tiap aplikasi dibuka untuk versi yang
  /// sama sudah ditolak pengguna (tombol manual tetap bisa).
  static const String _dismissedUpdateKey = 'update_dismissed_version';

  /// Cek otomatis hanya sekali per sesi aplikasi, walau dipanggil
  /// dari layar Welcome (tanpa login) lalu RootShell (sesudah login).
  bool _autoCheckDone = false;

  static String _updateTag(AppUpdateModel update) =>
      '${normalizeVersion(update.version)}+${update.buildNumber}';

  Future<bool> _wasDismissed(AppUpdateModel update) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_dismissedUpdateKey) == _updateTag(update);
    } catch (_) {
      return false;
    }
  }

  Future<void> _markDismissed(AppUpdateModel update) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_dismissedUpdateKey, _updateTag(update));
    } catch (_) {}
  }

  static List<String> get updateUrls => [
    '${ApiConfig.baseUrl}/api/version/update',
    '${ApiConfig.baseUrl}/version_config.json',
  ];

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 8),
      headers: {
        'User-Agent': 'Moko/$currentVersion (Android; Mobile)',
        'Accept': 'application/json',
      },
    ),
  );

 /// Fetch remote version configuration from API or GitHub Releases
  Future<AppUpdateModel?> fetchVersionConfig() async {
    AppUpdateModel? backendModel;

  // 1. Try backend endpoints first
    for (final url in updateUrls) {
      try {
        final resp = await _dio.get<dynamic>(url);
        if (resp.statusCode == 200 && resp.data != null) {
          final data = resp.data is Map
              ? Map<String, dynamic>.from(resp.data as Map)
              : null;
          if (data != null) {
            backendModel = AppUpdateModel.fromJson(data);
            break;
          }
        }
      } catch (_) {
    // Continue to fallback url
      }
    }

  // 2. Query GitHub Releases API for latest release directly
    try {
      final ghResp = await _dio.get<dynamic>(
        'https://api.github.com/repos/zyanmd/Pipos/releases/latest',
        options: Options(
          headers: {
            'Accept': 'application/vnd.github.v3+json',
            'User-Agent': 'Moko-InAppUpdater',
          },
        ),
      );

      if (ghResp.statusCode == 200 && ghResp.data is Map) {
        final d = Map<String, dynamic>.from(ghResp.data as Map);
        final rawTag = (d['tag_name']?.toString() ?? '')
            .replaceAll(RegExp(r'^[vV]'), '')
            .trim();
        final body = d['body']?.toString() ?? '';
        final htmlUrl = d['html_url']?.toString() ?? 'https://github.com/zyanmd/Pipos/releases/latest';

    // Check assets size
        String? assetSizeStr;
        final assets = d['assets'] as List<dynamic>?;
        if (assets != null && assets.isNotEmpty) {
          final firstApk = assets.firstWhere(
            (a) => (a['name']?.toString() ?? '').toLowerCase().endsWith('.apk'),
            orElse: () => null,
          );
          if (firstApk != null && firstApk['size'] is num) {
            final mb = (firstApk['size'] as num) / (1024 * 1024);
            assetSizeStr = '~${mb.toStringAsFixed(0)} MB';
          }
        }

        final ghModel = AppUpdateModel(
          version: rawTag.isNotEmpty ? rawTag : currentVersion,
          buildDate: d['published_at']?.toString(),
          buildNumber: 0,
          forceUpdate: false,
          updateUrl: htmlUrl,
          fileSize: assetSizeStr ?? '~68 MB',
          releaseNotes: body,
          changelog: [
            UpdateChangelogItem(
              version: rawTag,
              date: d['published_at']?.toString().split('T').first,
              changes: body.isNotEmpty
                  ? body
                  : ' **Pembaruan v$rawTag**\nPeningkatan performa dan perbaikan bug.',
            ),
          ],
        );

    // If backend model is absent, or if GitHub release is newer than backend model, prefer GitHub!
        if (backendModel == null) {
          return ghModel;
        } else if (isVersionHigher(ghModel.version, backendModel.version)) {
          return ghModel;
        }
      }
    } catch (_) {
   // Continue with backendModel if GitHub is unreachable
    }

    return backendModel;
  }

 /// Normalizes a version string by stripping 'v'/'V', build metadata, and whitespace.
  static String normalizeVersion(String v) {
    var s = v.trim();
    if (s.startsWith('v') || s.startsWith('V')) {
      s = s.substring(1).trim();
    }
    if (s.contains('+')) {
      s = s.split('+').first.trim();
    }
    return s;
  }

 /// Check if remote version is newer than current version.
 /// If current version is already higher than remote or EQUAL, NO UPDATE NEEDED!
  static bool isUpdateAvailable(AppUpdateModel remote) {
    final vRemote = normalizeVersion(remote.version);
    final vCurrent = normalizeVersion(currentVersion);

  // Versi sama tetapi build remote lebih tinggi tetap update
  // (mis. 1.3.6 build 10144 di atas 1.3.6 build 10143).
    if (vRemote == vCurrent) {
      return remote.buildNumber > currentBuildNumber;
    }

  // Hanya ada update jika versi remote secara hierarkis lebih tinggi dari versi saat ini
    return isVersionHigher(vRemote, vCurrent);
  }

 /// Whether an update must be enforced (blocking popup).
 ///
 /// RULES:
 /// 1. If manual check -> NEVER mandatory (user must be able to dismiss).
 /// 2. If current version is equal to or higher than remote -> NEVER mandatory.
 ///  (If the user already has the same version or higher, never force update!)
 /// 3. Only mandatory if remote version is strictly higher than current version
 ///  AND (remote.forceUpdate is true OR current version is lower than remote.minimumVersion).
  static bool isUpdateMandatory(AppUpdateModel remote, {bool isManual = false}) {
    if (isManual) return false;

    final vRemote = normalizeVersion(remote.version);
    final vCurrent = normalizeVersion(currentVersion);

  // Tidak ada update -> jangan pernah paksa. Versi sama build lebih
  // tinggi hanya wajib bila remote memang menandainya wajib.
    if (!isUpdateAvailable(remote)) {
      return false;
    }
    if (vRemote == vCurrent) {
      return remote.forceUpdate;
    }

    if (remote.minimumVersion != null && remote.minimumVersion!.isNotEmpty) {
      final vMin = normalizeVersion(remote.minimumVersion!);
      if (isVersionHigher(vMin, vCurrent)) {
        return true;
      }
    }

    return remote.forceUpdate;
  }

 /// Returns true if [v1] version string is strictly higher than [v2]
  static bool isVersionHigher(String v1, String v2) {
    try {
      final p1 = v1.split('.').map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
      final p2 = v2.split('.').map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();

      final maxLen = p1.length > p2.length ? p1.length : p2.length;
      for (var i = 0; i < maxLen; i++) {
        final a = i < p1.length ? p1[i] : 0;
        final b = i < p2.length ? p2[i] : 0;
        if (a > b) return true;
        if (a < b) return false;
      }
    } catch (_) {}
    return false;
  }

 /// Automatically check update and display popup dialog if available.
 ///
 /// When [isManual] is true (triggered from Profile), shows feedback
 /// even when no update or server is unreachable.
  Future<void> checkAndShowUpdate(
    BuildContext context, {
    bool isManual = false,
  }) async {
    // Cek otomatis sekali per sesi; tidak butuh login/token karena
    // endpoint version publik. Dipanggil dari Welcome (sebelum login)
    // dan RootShell (sesudah login), yang kedua otomatis dilewati.
    if (!isManual) {
      // Widget test tidak boleh memicu HTTP/timer jaringan.
      if (Platform.environment.containsKey('FLUTTER_TEST')) return;
      if (_autoCheckDone) return;
      _autoCheckDone = true;
    }
    final update = await fetchVersionConfig();

    if (!context.mounted) return;

    if (update != null) {
      if (isUpdateAvailable(update)) {
        availableUpdateNotifier.value = update;
        if (isManual) {
          AppUpdateDialog.show(
            context,
            update: update,
            currentVersion: currentVersion,
            isManual: true,
          );
        } else {
          // Update tanpa login: dialog otomatis saat aplikasi dibuka,
          // termasuk di layar Welcome sebelum masuk akun. Update wajib
          // selalu tampil; update biasa tidak diulang untuk versi yang
          // sudah ditolak pengguna (pilihan Nanti).
          final mandatory = isUpdateMandatory(update);
          if (mandatory || !await _wasDismissed(update)) {
            if (!context.mounted) return;
            await AppUpdateDialog.show(
              context,
              update: update,
              currentVersion: currentVersion,
              isManual: false,
            );
            if (!mandatory) {
              await _markDismissed(update);
            }
          }
        }
      } else {
        availableUpdateNotifier.value = null;
        if (isManual) {
          ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Aplikasi Moko sudah versi terbaru ($currentVersion).',
            ),
            backgroundColor: AppColors.primary,
            action: SnackBarAction(
              label: 'Lihat Info',
              textColor: Colors.white,
              onPressed: () {
                AppUpdateDialog.show(
                  context,
                  update: update,
                  currentVersion: currentVersion,
                  isManual: true,
                );
              },
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  } else if (isManual) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Server tidak tersedia. Menampilkan info versi terakhir.',
          ),
          backgroundColor: AppColors.darkSurfaceAlt,
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Lihat',
            textColor: Colors.white,
            onPressed: () {
              if (context.mounted) {
                AppUpdateDialog.show(
                  context,
                  update: _localVersionInfo,
                  currentVersion: currentVersion,
                  isManual: true,
                );
              }
            },
          ),
        ),
      );
    }
  // When !isManual and server unreachable â†’ do nothing silently
  }

 /// Sample update config (dipakai untuk keperluan testing)
  static final AppUpdateModel sampleUpdateConfig = AppUpdateModel(
    version: '1.0.15',
    buildDate: '2026-09-08 00:00:00',
    buildNumber: 15,
    forceUpdate: false,
    minimumVersion: '1.0.15',
    updateUrl: 'https://sfile.co/Dj19cVRkhLH',
    fileSize: '~98 MB',
    changelog: const [
      _latestChangelog146,
      _latestChangelog145,
      _latestChangelog143,
      _latestChangelog132,
      _latestChangelog131,
      UpdateChangelogItem(
        version: '1.3.0',
        date: '2026-11-23',
        changes:
            ' **Versi 1.3.0 - Pembaruan & Peningkatan Fitur Utama!**\n'
            '• **Perbaikan Pencarian Anime** - Debounce pencarian dinamis (380ms) dan perbaikan pemilihan genre populer.\n'
            '• **Optimalisasi Notifikasi Komik** - Ekstraksi slug otomatis dan routing langsung ke detail komik tanpa tertukar.\n'
            '• **Sinkronisasi Bookmark Instan** - Cache bookmark komik & anime lokal tersinkronisasi 0ms untuk filter notifikasi akurat.\n'
            '• **Pembaruan Stabilitas Nobar & Performa Pemutar** - Pengalaman watch party dan streaming yang lebih mulus.',
      ),
      UpdateChangelogItem(
        version: '1.2.9',
        date: '2026-11-22',
        changes:
            ' **Versi 1.2.9 - Fitur Nobar (Watch Party) & Pemutar Windows Widescreen!**\n'
            '• **Live Chat & Baki Emotikon Cepat** - Tampilan live chat interaktif lengkap dengan 10 emotikon reaksi instan di layar pemutar video.\n'
            '• **Mode Widescreen Desktop Windows** - Layout 2 kolom (pemutar di kiri, chat sidebar di kanan) yang proporsional dan tidak menenggelamkan kontrol.\n'
            '• **Dukungan Fullscreen & Keyboard Shortcut** - Masuk/keluar fullscreen dengan tombol F atau Esc, spasi untuk play/pause, dan kontrol volume cepat.\n'
            '• **Proteksi Host-Only** - Hanya host yang dapat mengubah episode, resolusi, dan server demi sinkronisasi sempurna.',
      ),
      UpdateChangelogItem(
        version: '1.2.8',
        date: '2026-11-17',
        changes:
            ' **Versi 1.2.8 - Pembaruan & Peningkatan Sistem!**\n'
            '• **Leaderboard Optimal** - Menampilkan 20 petualang teratas dengan performa lebih cepat.\n'
            '• **Peningkatan Notifikasi Update** - Sistem deteksi versi pintar tanpa notifikasi jika aplikasi sudah versi terbaru.\n'
            '• **Optimasi Desktop & Stabilitas** - Peningkatan performa animasi dan stabilitas aplikasi.',
      ),
      UpdateChangelogItem(
        version: '1.1.6',
        date: '2026-09-28',
        changes:
            ' **Versi 1.1.6 - Desain Baru ala Instagram & Ticker Berita!**\n'
            '• **Tampilan Feed ala Instagram** - Stories tray anime rilis hari ini dengan ring gradient IG, kartu feed modern dengan rasio sinematik 16:10, serta tombol aksi cepat\n'
            '• **Running Teks Berita Komunitas** - Marquee ticker tanpa jeda menampilkan 5 pesan komunitas terkini\n'
            '• **Navigasi Docked & Instagram Web** - Tombol navigasi minimalis, ring avatar profil, dan navigasi samping desktop yang elegan\n'
            '• **Optimasi Pemutar Video** - Pemuatan resolusi bertahap yang lebih lancar dan aman',
      ),
      UpdateChangelogItem(
        version: '1.0.15',
        date: '2026-09-08',
        changes:
            '**Fitur Baru dan Perbaikan!**\n• **Dropdown Episode Anime**\n• **Penanda Episode Ditonton**\n• **Perbaikan History**\n• **Sembunyikan 0m ditonton**\n• **Sembunyikan Status Bar**\n• **Perbaikan berbagai bug**',
      ),
      UpdateChangelogItem(
        version: '1.0.14',
        date: '2026-09-02',
        changes:
            '**Update Icon dan Splash Screen!**\n• Pembaruan icon aplikasi\n• Pembaruan splash screen\n• Perbaikan tampilan di Android',
      ),
    ],
    releaseNotes:
        '**Versi 1.0.15 - Fitur Baru dan Perbaikan!**\n\n**Update sekarang untuk pengalaman menonton yang lebih baik!**',
  );

 /// Local version info (ditampilkan saat server unreachable)
  static final AppUpdateModel _localVersionInfo = AppUpdateModel(
    version: currentVersion,
    buildDate: '2026-11-30 00:00:00',
    buildNumber: currentBuildNumber,
    forceUpdate: false,
    minimumVersion: '1.0.15',
    updateUrl: 'https://sfile.co/Dj19cVRkhLH',
    fileSize: '~98 MB',
    changelog: const [
      _latestChangelog145,
      _latestChangelog143,
      _latestChangelog132,
      _latestChangelog131,
      UpdateChangelogItem(
        version: '1.3.0',
        date: '2026-11-23',
        changes:
            ' **Versi 1.3.0 - Pembaruan & Peningkatan Fitur Utama!**\n'
            '• **Perbaikan Pencarian Anime** - Debounce pencarian dinamis (380ms) dan perbaikan pemilihan genre populer.\n'
            '• **Optimalisasi Notifikasi Komik** - Ekstraksi slug otomatis dan routing langsung ke detail komik tanpa tertukar.\n'
            '• **Sinkronisasi Bookmark Instan** - Cache bookmark komik & anime lokal tersinkronisasi 0ms untuk filter notifikasi akurat.\n'
            '• **Pembaruan Stabilitas Nobar & Performa Pemutar** - Pengalaman watch party dan streaming yang lebih mulus.',
      ),
      UpdateChangelogItem(
        version: '1.2.9',
        date: '2026-11-22',
        changes:
            ' **Versi 1.2.9 - Fitur Nobar (Watch Party) & Pemutar Windows Widescreen!**\n'
            '• **Live Chat & Baki Emotikon Cepat** - Tampilan live chat interaktif lengkap dengan 10 emotikon reaksi instan di layar pemutar video.\n'
            '• **Mode Widescreen Desktop Windows** - Layout 2 kolom (pemutar di kiri, chat sidebar di kanan) yang proporsional dan tidak menenggelamkan kontrol.\n'
            '• **Dukungan Fullscreen & Keyboard Shortcut** - Masuk/keluar fullscreen dengan tombol F atau Esc, spasi untuk play/pause, dan kontrol volume cepat.\n'
            '• **Proteksi Host-Only** - Hanya host yang dapat mengubah episode, resolusi, dan server demi sinkronisasi sempurna.',
      ),
      UpdateChangelogItem(
        version: '1.2.8',
        date: '2026-11-17',
        changes:
            ' **Versi 1.2.8 - Pembaruan & Peningkatan Sistem!**\n'
            '• **Leaderboard Optimal** - Menampilkan 20 petualang teratas dengan performa lebih cepat.\n'
            '• **Peningkatan Notifikasi Update** - Sistem deteksi versi pintar tanpa notifikasi jika aplikasi sudah versi terbaru.\n'
            '• **Optimasi Desktop & Stabilitas** - Peningkatan performa animasi dan stabilitas aplikasi.',
      ),
      UpdateChangelogItem(
        version: '1.2.4',
        date: '2026-11-10',
        changes:
            ' **Versi 1.2.4 - Desain Apple iOS Modern & Rotasi Fullscreen Otomatis!**\n'
            '• **Desain Apple iOS HIG Modern & Elegan** - Pembaruan visual menyeluruh pada tab Ulasan, Lembar Komentar (gaya iOS Messages), Dialog Tulis Ulasan, dan Pemilih Judul dengan efek Frosted Glass (blur).\n'
            '• **Rotasi Fullscreen Cerdas 180° (Sensor Landscape)** - Layar otomatis berputar saat HP diputar ke arah berlawanan saat fullscreen, bahkan jika rotasi otomatis dikunci.\n'
            '• **Perbaikan Posting Ulasan & Komentar** - Penanganan target ID andal, auto-prefill ulasan lama, notifikasi sukses, dan aksi tulis ulasan langsung dari feed.',
      ),
      UpdateChangelogItem(
        version: '1.2.3',
        date: '2026-10-17',
        changes:
            ' **Versi 1.2.3 - Moko AI Universal Assistant & Kustomisasi Lengkap!**\n'
            '• **Moko AI Floating Bubble** - Asisten AI mengambang di seluruh layar yang responsif dengan auto-snap dan auto-hide saat fullscreen\n'
            '• **Kustomisasi Profil Lengkap ("Ganti Semuanya")** - AI dapat mengubah username, nama tampilan, bio, bingkai avatar, font profil, tema gelap/terang, dan mode 18+ dalam satu perintah\n'
            '• **Perbaikan Ganti Username** - Username kini dapat diubah bebas baik di Edit Profil maupun otomatis via Moko AI\n'
            '• **Dukungan Light Novel & Web Novel** - Integrasi pencarian cerdas katalog novel dan analisis multimodal dari unggahan foto/screenshot\n'
            '• **Visual Bersih & Aman** - Seluruh konfigurasi sensitif backend tersembunyi rapi',
      ),
      UpdateChangelogItem(
        version: '1.2.2',
        date: '2026-10-14',
        changes:
            ' **Versi 1.2.2 - Foto Profil di Notifikasi & Optimasi 120 FPS!**\n'
            '• **Foto Profil & Bingkai di Notifikasi** - Menampilkan avatar asli, animasi GIF/WebP, dan bingkai interaktif (dapat diketuk untuk membuka kartu profil)\n'
            '• **Performa 60-120 FPS Super Mulus** - Isolasi RepaintBoundary pada seluruh efek blur layar bebas lag & hemat baterai\n'
            '• **Desain Konsisten & Ringan** - Penyesuaian sigma blur ringan (8), momentum scroll elastis (Bouncing Physics), dan perbaikan kontras tema modern',
      ),
      UpdateChangelogItem(
        version: '1.2.1',
        date: '2026-10-13',
        changes:
            ' **Versi 1.2.1 - Pemutar Video Universal & Auto-Fallback Server!**\n'
            '• **Dukungan Semua HP (10-Bit H.264 & MKV)** - Engine FFmpeg / fvp yang mendukung decoding format 10-bit di seluruh smartphone (Gintama eps 70 dsb)\n'
            '• **Smart Multi-Server Auto-Fallback** - Otomatis beralih ke Server 2, Server 3, atau resolusi cadangan jika server utama bermasalah\n'
            '• **Bypass Blokir ISP via Stream Proxy** - Stream langsung dapat diputar lancar tanpa hambatan DNS/ISP',
      ),
      UpdateChangelogItem(
        version: '1.2.0',
        date: '2026-10-06',
        changes:
            ' **Versi 1.2.0 - Pemutar Video Baru & Optimasi Playback!**\n'
            '• **Engine Pemutar Video Baru** - Migrasi ke ExoPlayer & Chewie untuk pemutaran video langsung lancar tanpa freeze atau deadlock\n'
            '• **Riwayat Nonton Bersih** - Pencatatan riwayat fokus per episode tanpa bug broken resume\n'
            '• **Peningkatan Kecepatan & Stabilitas** - Pengurangan background timer dan koneksi S3 instan',
      ),
      UpdateChangelogItem(
        version: '1.1.9',
        date: '2026-10-05',
        changes:
            ' **Versi 1.1.9 - Integrasi Pemberitahuan & Perapian Profil!**\n'
            '• **Sistem Pemberitahuan Terpadu** - Banner pengumuman aktif terhubung ke server dan OneSignal di Anime, Komik, Anime 18+, dan Komik 18+\n'
            '• **Penyempurnaan Profil** - Pembersihan menu ganda dan tata letak frosted yang lebih elegan\n'
            '• **Peningkatan performa dan kestabilan aplikasi**',
      ),
      UpdateChangelogItem(
        version: '1.1.6',
        date: '2026-09-28',
        changes:
            ' **Versi 1.1.6 - Desain Baru ala Instagram & Ticker Berita!**\n'
            '• **Tampilan Feed ala Instagram** - Stories tray anime rilis hari ini dengan ring gradient IG, kartu feed modern dengan rasio sinematik 16:10, serta tombol aksi cepat\n'
            '• **Running Teks Berita Komunitas** - Marquee ticker tanpa jeda menampilkan 5 pesan komunitas terkini\n'
            '• **Navigasi Docked & Instagram Web** - Tombol navigasi minimalis, ring avatar profil, dan navigasi samping desktop yang elegan\n'
            '• **Optimasi Pemutar Video** - Pemuatan resolusi bertahap yang lebih lancar dan aman',
      ),
      UpdateChangelogItem(
        version: '1.1.5',
        date: '2026-09-20',
        changes:
            '**Versi 1.1.5 - Perbaikan Kecepatan & Kontrol Pemutar!**\n'
            '• **Perbaikan Kecepatan Pemutaran Fullscreen** - Kontrol kecepatan kini responsif dan bekerja mulus saat mode layar penuh\n'
            '• **Penyempurnaan Sinkronisasi Progres Nonton** - Durasi riwayat nonton kini presisi per episode tanpa bug duplikasi\n'
            '• **Optimasi Tampilan Layar Penuh Anime & Nekopoi**',
      ),
      UpdateChangelogItem(
        version: '1.1.4',
        date: '2026-09-19',
        changes:
            '**Versi 1.1.4 - Fitur Picture-in-Picture (PiP)!**\n'
            '• **Mode PiP di Anime & Nekopoi** - Tonton video di jendela mengambang mini sambil membuka aplikasi lain\n'
            '• **Auto-PiP Support** - Otomatis masuk mode PiP saat menekan tombol Home (Android 8.0+)\n'
            '• **Pemutaran Latar Belakang** - Video tetap berjalan lancar tanpa terhenti saat jendela PiP aktif\n'
            '• **Peningkatan performa dan stabilitas**',
      ),
      UpdateChangelogItem(
        version: '1.1.3',
        date: '2026-09-17',
        changes:
            '**Versi 1.1.3 - Perbaikan Pemutar Video!**\n'
            '• **Perbaikan Ganti Server & Resolusi** - Transisi video mulus tanpa error interupsi\n'
            '• **Swipe to Reply** - Geser pesan chat & komentar untuk membalas cepat\n'
            '• **Sinkronisasi Waktu Perangkat** - Jam chat & komentar akurat sesuai waktu lokal\n'
            '• **Penyempurnaan Font & Bingkai Profil** - Tampilan profil lebih presisi\n'
            '• **Peningkatan performa dan stabilitas**',
      ),
      UpdateChangelogItem(
        version: '1.1.1',
        date: '2026-09-17',
        changes:
            '**Versi 1.1.1 - Fitur Baru & Perbaikan Waktu!**\n'
            '• **Swipe to Reply** - Geser pesan chat & komentar untuk membalas cepat\n'
            '• **Sinkronisasi Waktu Perangkat** - Jam chat & komentar akurat sesuai waktu lokal\n'
            '• **Penyempurnaan Font & Bingkai Profil** - Tampilan profil lebih presisi\n'
            '• **Peningkatan performa dan stabilitas**',
      ),
      UpdateChangelogItem(
        version: '1.1.0',
        date: '2026-09-14',
        changes:
            '**Versi 1.1.0 - Update Besar!**\n'
            '• **Daftar Anime A-Z** - Jelajahi katalog anime lengkap berdasarkan alfabet\n'
            '• **Slider Informasi** - Banner info & pengumuman di beranda\n'
            '• **Desain Login & Register baru** - Tampilan minimalis modern\n'
            '• **Ganti Icon & Nama** - Icon baru dari logos.png, nama Moko\n'
            '• **Popup Update** - Notifikasi pembaruan otomatis dari server\n'
            '• **YLnime Fallback** - Detail anime otomatis dari YLnime\n'
            '• **Perbaikan berbagai bug** dan peningkatan performa',
      ),
      UpdateChangelogItem(
        version: '1.0.15',
        date: '2026-09-08',
        changes:
            '**Fitur Baru dan Perbaikan!**\n'
            '• **Dropdown Episode Anime** - Lihat daftar semua episode dengan cepat\n'
            '• **Penanda Episode Ditonton** - Tanda hijau untuk episode yang sudah ditonton\n'
            '• **Perbaikan History** - History sekarang menampilkan episode yang benar\n'
            '• **Sembunyikan Status Bar** - Pengalaman menonton lebih imersif',
      ),
    ],
    releaseNotes:
        ' **Moko $currentVersion**\n\n'
        'Anda sudah menggunakan versi terbaru.\n\n'
        '**Fitur Terbaru:**\n'
        '• Daftar Anime A-Z\n'
        '• Slider Informasi\n'
        '• Desain Login & Register baru\n'
        '• Popup Update Otomatis\n\n'
        '**Tidak ada pembaruan yang tersedia.**',
  );
}
