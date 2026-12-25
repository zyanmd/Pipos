import 'dart:async';

/// Penanda kesiapan inisialisasi awal aplikasi.
///
/// Inisialisasi service (SharedPreferences, shader glass, dll) berjalan
/// paralel dengan layar splash, BUKAN menahan frame pertama. Splash
/// menunggu [ready] sebelum pindah ke halaman utama, jadi tidak ada
/// layar hitam kosong sebelum UI tampil — termasuk buka pertama
/// sesudah update, saat cache shader belum terbentuk.
class AppBootstrap {
  AppBootstrap._();

  static final Completer<void> _completer = Completer<void>();

  /// Selesai saat inisialisasi awal beres (berhasil maupun gagal —
  /// kegagalan satu service tidak boleh menahan aplikasi di splash).
  static Future<void> get ready => _completer.future;

  static void markReady() {
    if (!_completer.isCompleted) _completer.complete();
  }
}
