class ZpicSource {
  final String url;
  final String mime;

  const ZpicSource({
    required this.url,
    required this.mime,
  });

  factory ZpicSource.fromJson(Map<String, dynamic> json) {
    return ZpicSource(
      url: (json['url'] ?? '').toString(),
      mime: (json['mime'] ?? 'video/mp4').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'url': url,
        'mime': mime,
      };
}

class ZpicVideoModel {
  final String title;
  final String url;
  final String fullUrl;
  final String thumbnail;
  final String views;
  final bool isNsfw;
  final String videoId;
  final String? videoSrc;
  final String? poster;

  /// HTML <video> mentah yang dikirim backend; dipakai sebagai cadangan
  /// ketika `video_src` / `video_sources` kosong.
  final String? videoHtml;
  final List<ZpicSource> videoSources;

  const ZpicVideoModel({
    required this.title,
    required this.url,
    required this.fullUrl,
    required this.thumbnail,
    required this.views,
    required this.isNsfw,
    required this.videoId,
    this.videoSrc,
    this.poster,
    this.videoHtml,
    this.videoSources = const [],
  });

  /// URL stream terbaik yang bisa diputar: `video_src`, lalu `video_sources`,
  /// lalu hasil ekstraksi dari `video_html`. Null bila semuanya kosong.
  String? get resolvedStreamUrl {
    final direct = videoSrc?.trim();
    if (direct != null && direct.isNotEmpty) return direct;

    for (final source in videoSources) {
      final url = source.url.trim();
      if (url.isNotEmpty) return url;
    }

    final html = videoHtml;
    if (html != null && html.isNotEmpty) {
      final sourceMatch = RegExp(
        r'''<source[^>]+src=["']([^"']+)["']''',
        caseSensitive: false,
      ).firstMatch(html);
      final rawMatch = RegExp(
        r'''["'](https?://[^"']+\.(?:mp4|m3u8)[^"']*)["']''',
        caseSensitive: false,
      ).firstMatch(html);
      final found = (sourceMatch ?? rawMatch)?.group(1)?.trim();
      if (found != null && found.isNotEmpty) return found;
    }

    return null;
  }

  factory ZpicVideoModel.fromJson(Map<String, dynamic> json) {
    final rawSources = json['video_sources'];
    final parsedSources = <ZpicSource>[];
    if (rawSources is List) {
      for (final item in rawSources) {
        if (item is Map) {
          final source = ZpicSource.fromJson(Map<String, dynamic>.from(item));
          if (source.url.isNotEmpty) parsedSources.add(source);
        }
      }
    }

    // Extract videoId if empty
    String id = (json['video_id'] ?? '').toString();
    if (id.isEmpty) {
      final u = (json['url'] ?? '').toString();
      if (u.isNotEmpty) {
        id = u.startsWith('/') ? u.substring(1) : u;
      }
    }

    return ZpicVideoModel(
      title: (json['title'] ?? '').toString().trim(),
      url: (json['url'] ?? '').toString(),
      fullUrl: (json['full_url'] ?? json['url'] ?? '').toString(),
      thumbnail: (json['thumbnail'] ?? json['poster'] ?? '').toString(),
      views: (json['views'] ?? '').toString(),
      isNsfw: json['is_nsfw'] == true,
      videoId: id,
      videoSrc: json['video_src']?.toString(),
      poster: (json['poster'] ?? json['thumbnail'])?.toString(),
      videoHtml: json['video_html']?.toString(),
      videoSources: parsedSources,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'url': url,
        'full_url': fullUrl,
        'thumbnail': thumbnail,
        'views': views,
        'is_nsfw': isNsfw,
        'video_id': videoId,
        'video_src': videoSrc,
        'poster': poster,
        'video_html': videoHtml,
        'video_sources': videoSources.map((e) => e.toJson()).toList(),
      };
}
