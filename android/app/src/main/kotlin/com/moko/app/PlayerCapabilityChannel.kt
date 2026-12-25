// 10137: cek kemampuan decoder hardware untuk seleksi resolusi awal.
// Daftarkan di MainActivity.configureFlutterEngine:
//   PlayerCapabilityChannel.register(flutterEngine.dartExecutor.binaryMessenger)
package com.moko.app

import android.media.MediaCodecList
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

object PlayerCapabilityChannel {
    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "moko/player_capability")
            .setMethodCallHandler { call, result ->
                if (call.method == "decoderCaps") {
                    result.success(decoderCaps())
                } else {
                    result.notImplemented()
                }
            }
    }

    // Tinggi maksimum decoder HARDWARE per mime (software codec Android
    // diabaikan: yang dicari batas mulus, bukan batas bisa-maksa).
    private fun decoderCaps(): Map<String, Int> {
        val mimes = listOf("video/avc", "video/hevc", "video/av01", "video/x-vnd.on2.vp9")
        val out = mutableMapOf<String, Int>()
        val codecs = MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos
        for (mime in mimes) {
            var best = 0
            for (info in codecs) {
                if (info.isEncoder) continue
                val name = info.name.lowercase()
                if (name.startsWith("omx.google") || name.startsWith("c2.android")) continue
                if (!info.supportedTypes.contains(mime)) continue
                try {
                    val caps = info.getCapabilitiesForType(mime).videoCapabilities
                    val upper = caps?.supportedHeights?.upper ?: 0
                    if (upper > best) best = upper
                } catch (_: Exception) {
                }
            }
            if (best > 0) out[mime] = best
        }
        return out
    }
}
