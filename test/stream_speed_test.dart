import 'package:flutter_test/flutter_test.dart';
import 'package:moko/features/anime/data/models/anime_model.dart';
import 'package:moko/features/nobar/presentation/nobar_room_screen.dart';

void main() {
  group('preferFastStreamUrl', () {
    const directCdn = 'https://s3.animeverse.id/ro/c194-1795864355317.mp4';
    const proxyVps =
        '/api/ylnime/stream-proxy?url=https%3A%2F%2Fs3.animeverse.id%2Fro%2Fc194-1795864355317.mp4';

    test('memilih direct CDN, bukan proxy VPS yang jauh lebih lambat', () {
      const server = YlnimeServer(
        server: 'Animeverse Direct (Cepat)',
        url: directCdn,
        type: 'direct',
        proxyUrl: proxyVps,
      );

      expect(preferFastStreamUrl(server), directCdn);
    });

    test('memakai proxy bila URL direct tidak tersedia', () {
      const server = YlnimeServer(
        server: 'Pixeldrain',
        url: '',
        type: 'direct',
        proxyUrl: proxyVps,
      );

      expect(preferFastStreamUrl(server), proxyVps);
    });

    test('mengembalikan string kosong untuk server null', () {
      expect(preferFastStreamUrl(null), '');
    });
  });
}
