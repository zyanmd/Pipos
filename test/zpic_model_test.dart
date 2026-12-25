import 'package:flutter_test/flutter_test.dart';
import 'package:moko/features/zpic/data/models/zpic_model.dart';

void main() {
  group('ZpicVideoModel stream resolution', () {
    test('prefers video_src when the backend sends it', () {
      final video = ZpicVideoModel.fromJson({
        'title': 'Video 2089613',
        'url': '/fD9JJn',
        'full_url': 'https://play.zpic.org/fD9JJn',
        'video_id': 'fD9JJn',
        'video_src': 'https://s11.amvideo.cfd/fD9JJn.mp4',
        'video_sources': [
          {'url': 'https://mirror.example/fD9JJn.mp4', 'mime': 'video/mp4'},
        ],
      });

      expect(video.resolvedStreamUrl, 'https://s11.amvideo.cfd/fD9JJn.mp4');
      expect(video.videoSources.length, 1);
      expect(video.videoSources.first.mime, 'video/mp4');
    });

    test('falls back to video_sources when video_src is empty', () {
      final video = ZpicVideoModel.fromJson({
        'title': 'No direct src',
        'video_id': 'V2yjYT',
        'video_src': '',
        'video_sources': [
          {'url': '', 'mime': 'video/mp4'},
          {'url': 'https://s11.amvideo.cfd/V2yjYT.mp4'},
        ],
      });

      expect(video.videoSources.length, 1);
      expect(video.resolvedStreamUrl, 'https://s11.amvideo.cfd/V2yjYT.mp4');
    });

    test('extracts <source src> from video_html when no explicit source exists', () {
      final video = ZpicVideoModel.fromJson({
        'title': 'HTML only',
        'video_id': 'fD9JJn',
        'video_html':
            '<video class="player-video" controls playsinline preload="metadata" '
                'poster="https://s11.amvideo.cfd/fD9JJn.fr.jpeg">'
                '<source src="https://s11.amvideo.cfd/fD9JJn.mp4" type="video/mp4">'
                '</video>',
      });

      expect(video.videoHtml, isNotNull);
      expect(video.resolvedStreamUrl, 'https://s11.amvideo.cfd/fD9JJn.mp4');
    });

    test('extracts m3u8 URL from video_html for HLS fallback', () {
      final video = ZpicVideoModel.fromJson({
        'title': 'HLS only',
        'video_id': 'abc123',
        'video_html': "<script>var src = 'https://stream.example/abc123/index.m3u8';</script>",
      });

      expect(video.resolvedStreamUrl, 'https://stream.example/abc123/index.m3u8');
    });

    test('returns null when the backend sends no playable source at all', () {
      final video = ZpicVideoModel.fromJson({
        'title': 'Broken',
        'video_id': 'broken',
        'video_sources': 'not-a-list',
        'video_html': '<video></video>',
      });

      expect(video.videoSources, isEmpty);
      expect(video.resolvedStreamUrl, isNull);
    });

    test('derives video_id, full_url and poster from a minimal detail payload', () {
      final video = ZpicVideoModel.fromJson({
        'title': 'Minimal',
        'url': '/fD9JJn',
        'thumbnail': 'https://s11.amvideo.cfd/fD9JJn.fr.jpeg',
      });

      expect(video.videoId, 'fD9JJn');
      expect(video.fullUrl, '/fD9JJn');
      expect(video.poster, 'https://s11.amvideo.cfd/fD9JJn.fr.jpeg');
      expect(video.resolvedStreamUrl, isNull);
    });

    test('toJson keeps video_html so cached models can still resolve a stream', () {
      const video = ZpicVideoModel(
        title: 'Cached',
        url: '/fD9JJn',
        fullUrl: 'https://play.zpic.org/fD9JJn',
        thumbnail: 'https://s11.amvideo.cfd/fD9JJn.fr.jpeg',
        views: '',
        isNsfw: false,
        videoId: 'fD9JJn',
        videoHtml: '<video><source src="https://s11.amvideo.cfd/fD9JJn.mp4"></video>',
      );

      final json = video.toJson();
      expect(json['video_html'], contains('fD9JJn.mp4'));
      expect(
        ZpicVideoModel.fromJson(json).resolvedStreamUrl,
        'https://s11.amvideo.cfd/fD9JJn.mp4',
      );
    });
  });
}
