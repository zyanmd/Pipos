import 'dart:ffi' show IntPtr, sizeOf;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:fvp/fvp.dart' as fvp;
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart'
    as platform_interface;

/// Backend player MOKO (10138).
///
/// Android: ExoPlayer (video_player resmi, decoder hardware) jadi utama —
/// ringan dan tidak perlu memuat library native mpv. fvp/mdk hanya
/// didaftarkan secara lazy saat ExoPlayer gagal menginisialisasi stream
/// (format/codec yang tidak didukung), jadi startup aplikasi tidak lagi
/// menanggung load libmpv sebelum frame pertama — salah satu penyebab
/// blank + "Moko not responding" pada buka pertama sesudah update.
///
/// Platform lain (Windows dll): fvp tetap utama, didaftarkan lazy saat
/// player pertama dibuat.
///
/// Catatan: VideoPlayerController menyelesaikan VideoPlayerPlatform.instance
/// secara dinamis di setiap panggilan, jadi backend TIDAK boleh diganti
/// selagi ada controller hidup dari backend lain. Fallback hanya dilakukan
/// bila tidak ada player lain yang hidup; sesudah fallback, backend fvp
/// dipakai terus selama proses berjalan.
platform_interface.VideoPlayerPlatform? _officialPlatform;
platform_interface.VideoPlayerPlatform? _fvpPlatform;
bool _fvpRegistered = false;
bool _usingFvp = false;
int _livePlayers = 0;

/// Controller yang benar-benar dibuat [mokoCreatePlayer] dan belum
/// di-dispose lewat [mokoDisposePlayer]. Dipakai supaya dispose ganda
/// (atau dispose controller dari jalur lain) tidak meng-decrement
/// hitungan player hidup lebih dari sekali per controller.
final Set<VideoPlayerController> _registeredControllers =
    <VideoPlayerController>{};

/// Antrean serial pembuatan player. Dua [mokoCreatePlayer] bersamaan
/// tidak boleh saling mengganti VideoPlayerPlatform.instance global
/// selagi initialize() pihak lain masih berjalan, jadi create kedua
/// menunggu create pertama selesai (sukses maupun gagal).
Future<void> _createPlayerQueue = Future<void>.value();

void _registerController(VideoPlayerController controller) {
  if (_registeredControllers.add(controller)) {
    _livePlayers = _registeredControllers.length;
  }
}

/// Tangkap platform resmi (ExoPlayer) sebelum fvp menimpanya.
/// Dipanggil dari main() sebelum apa pun mendaftarkan fvp.
void mokoCaptureOfficialPlayer() {
  _officialPlatform ??= platform_interface.VideoPlayerPlatform.instance;
}

/// Tangkap platform fvp sesudah registerWith.
void mokoCaptureFvpPlayer() {
  _fvpPlatform = platform_interface.VideoPlayerPlatform.instance;
  _fvpRegistered = true;
}

void _registerFvp() {
  if (_fvpRegistered) return;
  final isAndroid = !kIsWeb && Platform.isAndroid;
  final is32Bit = sizeOf<IntPtr>() == 4;
  fvp.registerWith(
    options: {
      'platforms': ['android', 'windows', 'linux', 'macos', 'ios'],
      'video.decoders': isAndroid ? ['AMediaCodec', 'FFmpeg'] : ['D3D11', 'FFmpeg'],
      'player': {
        'buffer.range': isAndroid ? (is32Bit ? '15000' : '30000') : '60000',
        'demuxer.max_bytes': isAndroid ? (is32Bit ? '16777216' : '33554432') : '104857600',
        'demuxer.max_back_bytes': isAndroid ? (is32Bit ? '8388608' : '16777216') : '33554432',
        'avio.buffer_size': '65536',
        'avio.reconnect': '1',
        'avio.reconnect_streamed': '1',
        'avio.reconnect_delay_max': '7',
      },
      'global': {
        'demuxer.max_bytes': isAndroid ? (is32Bit ? 16777216 : 33554432) : 104857600,
      },
    },
  );
  mokoCaptureFvpPlayer();
}

bool get _preferFvp => kIsWeb || !Platform.isAndroid || _usingFvp;

Future<VideoPlayerController> _createWith({
  required Uri url,
  VideoPlayerOptions? options,
  Map<String, String> httpHeaders = const {},
  required Duration initTimeout,
}) async {
  final controller = VideoPlayerController.networkUrl(
    url,
    videoPlayerOptions: options,
    httpHeaders: httpHeaders,
  );
  try {
    await controller.initialize().timeout(initTimeout);
  } catch (_) {
    try {
      await controller.dispose();
    } catch (_) {}
    rethrow;
  }
  // Stream terinisialisasi tapi tanpa trek video (codec tidak didukung
  // decoder) = layar hitam; anggap gagal supaya fallback jalan.
  if (controller.value.size.isEmpty) {
    try {
      await controller.dispose();
    } catch (_) {}
    throw StateError('Stream tanpa trek video yang bisa didecode');
  }
  return controller;
}

/// Buat player yang sudah terinisialisasi. Melempar error bila semua
/// backend yang aman dicoba gagal.
///
/// Pembuatan diserialisasi (mutex antrean): backend mengganti
/// VideoPlayerPlatform.instance global sebelum initialize(), jadi dua
/// create bersamaan bisa membuat controller pertama terinisialisasi di
/// backend yang salah. Antrean menjamin hanya satu create berjalan
/// pada satu waktu; kegagalan satu create tidak memblokir antrean.
Future<VideoPlayerController> mokoCreatePlayer({
  required Uri url,
  VideoPlayerOptions? options,
  Map<String, String> httpHeaders = const {},
  Duration initTimeout = const Duration(seconds: 15),
}) {
  final task = _createPlayerQueue.then(
    (_) => _mokoCreatePlayerLocked(
      url: url,
      options: options,
      httpHeaders: httpHeaders,
      initTimeout: initTimeout,
    ),
  );
  _createPlayerQueue = task.then<void>((_) {}, onError: (_) {});
  return task;
}

Future<VideoPlayerController> _mokoCreatePlayerLocked({
  required Uri url,
  VideoPlayerOptions? options,
  Map<String, String> httpHeaders = const {},
  Duration initTimeout = const Duration(seconds: 15),
}) async {
  mokoCaptureOfficialPlayer();

  if (_preferFvp) {
    _registerFvp();
    platform_interface.VideoPlayerPlatform.instance = _fvpPlatform!;
    final controller = await _createWith(
      url: url,
      options: options,
      httpHeaders: httpHeaders,
      initTimeout: initTimeout,
    );
    _usingFvp = true;
    _registerController(controller);
    return controller;
  }

  // Android: ExoPlayer dulu.
  platform_interface.VideoPlayerPlatform.instance = _officialPlatform!;
  try {
    final controller = await _createWith(
      url: url,
      options: options,
      httpHeaders: httpHeaders,
      initTimeout: initTimeout,
    );
    _registerController(controller);
    return controller;
  } catch (e) {
    // Fallback fvp hanya aman bila tidak ada controller ExoPlayer lain
    // yang hidup (instance platform global akan berganti).
    if (_livePlayers > 0) rethrow;
    debugPrint('[MokoPlayer] ExoPlayer gagal ($e), fallback fvp');
    _registerFvp();
    platform_interface.VideoPlayerPlatform.instance = _fvpPlatform!;
    final controller = await _createWith(
      url: url,
      options: options,
      httpHeaders: httpHeaders,
      initTimeout: initTimeout,
    );
    _usingFvp = true;
    _registerController(controller);
    return controller;
  }
}

/// Dispose player dengan aman (null-safe, tidak pernah melempar).
/// Hitungan player hidup hanya berkurang sekali per controller yang
/// terdaftar dari [mokoCreatePlayer]; dispose berulang atau controller
/// dari jalur lain tidak menggeser hitungan.
Future<void> mokoDisposePlayer(VideoPlayerController? controller) async {
  if (controller == null) return;
  if (_registeredControllers.remove(controller)) {
    _livePlayers = _registeredControllers.length;
  }
  try {
    await controller.pause();
  } catch (_) {}
  try {
    await controller.dispose();
  } catch (_) {}
}

const _capabilityChannel = MethodChannel('moko/player_capability');
Map<String, int>? _decoderCapsCache;

/// Tinggi maksimum decoder hardware per mime (Android), kosong bila
/// tidak diketahui / bukan Android. Hasil di-cache per proses.
Future<Map<String, int>> mokoDecoderCaps() async {
  if (_decoderCapsCache != null) return _decoderCapsCache!;
  if (kIsWeb || !Platform.isAndroid) {
    return _decoderCapsCache = const {};
  }
  try {
    final raw = await _capabilityChannel
        .invokeMapMethod<String, int>('decoderCaps')
        .timeout(const Duration(seconds: 3));
    return _decoderCapsCache = raw ?? const {};
  } catch (_) {
    return _decoderCapsCache = const {};
  }
}

class MokoQualityPick {
  const MokoQualityPick({required this.height, this.toast});

  final int height;
  final String? toast;
}

/// Pilih resolusi awal yang mulus didecode hardware perangkat ini.
/// Bila preferensi user di atas kemampuan decoder hardware, turun ke
/// resolusi tersedia tertinggi yang masih di bawah batas + toast.
MokoQualityPick mokoPickPlayableQuality({
  required List<int> availableHeights,
  required int preferredHeight,
  required Map<String, int> caps,
}) {
  final heights = availableHeights.where((h) => h > 0).toSet().toList()
    ..sort();
  if (heights.isEmpty) {
    return MokoQualityPick(height: preferredHeight);
  }
  int nearestAtOrBelow(int target) {
    var best = heights.first;
    for (final h in heights) {
      if (h <= target) best = h;
    }
    return best;
  }

  final hwMax = caps.values.fold<int>(0, (a, b) => b > a ? b : a);
  if (hwMax > 0 && preferredHeight > hwMax) {
    final capped = nearestAtOrBelow(hwMax);
    if (capped < preferredHeight) {
      return MokoQualityPick(
        height: capped,
        toast:
            'Resolusi diturunkan ke ${capped}p agar mulus di perangkat ini',
      );
    }
  }
  if (heights.contains(preferredHeight)) {
    return MokoQualityPick(height: preferredHeight);
  }
  return MokoQualityPick(height: nearestAtOrBelow(preferredHeight));
}
