import 'package:flutter/cupertino.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/config/api_config.dart';
import 'shimmer_placeholder.dart';

/// Network image loader with in-memory caching (RAM only by default to avoid
/// filling up permanent local disk storage), shimmer placeholder, and fallback error handling.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = 12,
    this.placeholder,
    this.memCacheWidth,
    this.memCacheHeight,
    this.filterQuality = FilterQuality.medium,
    this.alignment = Alignment.center,
    this.useDiskCache = false,
  });

  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final double borderRadius;
  final Widget? placeholder;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final FilterQuality filterQuality;
  /// If false (default), images are cached only in RAM (ImageCache) and
  /// NOT saved permanently to device local storage.
  final bool useDiskCache;

  /// Clears any cached image files previously written to local disk storage.
  static Future<void> clearDiskCache() async {
    try {
      await DefaultCacheManager().emptyCache();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return _placeholder(context);
    }

    var raw = url!.trim();
 // Catatan: thumbnail.komiku.to adalah host aktif. Jangan ditukar ke
 // thumbnail.komiku.org (domain itu sudah mati / tidak bisa di-resolve).
 // Hapus parameter kompresi rendah agar seluruh gambar komik/poster HD
 if (raw.contains('komiku')) {
 raw = raw.replaceAll(RegExp(r'[?&](?:resize|quality|w|h|width|height)=\d+(?:,\d+)?'), '');
 }
    final String u;
    if (raw.startsWith('http')) {
      u = raw;
    } else if (raw.startsWith('//')) {
      u = 'https:$raw';
 } else if (raw.startsWith('/img/upload/') || raw.startsWith('/uploads/')) {
 u = 'https://thumbnail.komiku.to$raw';
    } else {
      u = '${ApiConfig.baseUrl}$raw';
    }

    const imageHeaders = <String, String>{
      'User-Agent': 'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
      'Referer': 'https://komiku.org/',
    };

    final screenW = MediaQuery.sizeOf(context).width;
    // HD decoding: izinkan sampai 3x DPI agar thumbnail tajam di layar 3x/4x.
    final pixelRatio = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 3.0);
    final hasExplicitWidth = width != null && width!.isFinite && width! > 0;
    final targetW = hasExplicitWidth ? width! : screenW;

    final int cacheW = memCacheWidth ??
        (hasExplicitWidth
            ? (targetW * pixelRatio).toInt().clamp(120, 1080)
            : (screenW * pixelRatio).toInt().clamp(360, 1440));
    final int? cacheH = memCacheHeight ??
        ((height != null && height!.isFinite && height! > 0)
            ? (height! * pixelRatio).toInt().clamp(120, 1440)
            : null);

    Widget imageWidget;
    if (useDiskCache) {
      imageWidget = CachedNetworkImage(
        imageUrl: u,
        httpHeaders: imageHeaders,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        filterQuality: filterQuality,
        memCacheWidth: cacheW,
        memCacheHeight: cacheH,
        fadeInDuration: const Duration(milliseconds: 140),
        fadeOutDuration: const Duration(milliseconds: 80),
        placeholder: (c, s) => _placeholder(context),
        errorWidget: (c, s, e) => _error(context),
      );
    } else {
      // Pure in-memory cache: zero bytes saved permanently to local storage!
      // Decoded image stays in Flutter's RAM imageCache during app session.
      imageWidget = Image.network(
        u,
        headers: imageHeaders,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        filterQuality: filterQuality,
        cacheWidth: cacheW,
        cacheHeight: cacheH,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) {
            return child;
          }
          return _placeholder(context);
        },
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _placeholder(context);
        },
        errorBuilder: (context, error, stackTrace) => _error(context),
      );
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: imageWidget,
      ),
    );
  }

  Widget _placeholder(BuildContext ctx) {
    return placeholder ??
        ShimmerPlaceholder(
          width: width,
          height: height ?? 100,
          borderRadius: borderRadius,
        );
  }

  Widget _error(BuildContext ctx) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurfaceAlt,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(
        CupertinoIcons.photo,
        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
        size: 32,
      ),
    );
  }
}
