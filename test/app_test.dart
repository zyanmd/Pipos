import 'package:flutter_test/flutter_test.dart';
import 'package:moko/core/config/api_config.dart';

void main() {
  group('ApiConfig Tests', () {
    test('defaultBaseUrl is a valid absolute URL', () {
      final uri = Uri.parse(ApiConfig.defaultBaseUrl);
      expect(uri.isScheme('http') || uri.isScheme('https'), isTrue);
      expect(uri.host, isNotEmpty);
    });

    test('sanitizeUrl handles valid URLs', () {
      expect(ApiConfig.sanitizeUrl('https://api.pipinipon.site/'), 'https://api.pipinipon.site');
    });
  });
}
