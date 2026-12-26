import 'package:flutter_test/flutter_test.dart';
import 'package:moko/features/update/data/models/app_update_model.dart';
import 'package:moko/features/update/services/app_update_service.dart';

AppUpdateModel _model({
  String version = '1.3.6',
  int buildNumber = 10146,
  bool forceUpdate = false,
  String? minimumVersion,
}) {
  return AppUpdateModel(
    version: version,
    buildNumber: buildNumber,
    forceUpdate: forceUpdate,
    minimumVersion: minimumVersion,
    updateUrl: 'https://example.com/moko.apk',
  );
}

void main() {
  group('update tanpa login', () {
    test('versi sama build lebih tinggi adalah update', () {
      expect(AppUpdateService.isUpdateAvailable(_model()), isTrue);
    });

    test('versi dan build sama bukan update', () {
      expect(
        AppUpdateService.isUpdateAvailable(
          _model(buildNumber: AppUpdateService.currentBuildNumber),
        ),
        isFalse,
      );
    });

    test('versi lebih tinggi adalah update, tidak wajib bila tidak dipaksa', () {
      final update = _model(version: '1.3.7', buildNumber: 10150);
      expect(AppUpdateService.isUpdateAvailable(update), isTrue);
      expect(AppUpdateService.isUpdateMandatory(update), isFalse);
    });

    test('force update versi sama build lebih tinggi wajib, manual tidak', () {
      final update = _model(forceUpdate: true);
      expect(AppUpdateService.isUpdateMandatory(update), isTrue);
      expect(AppUpdateService.isUpdateMandatory(update, isManual: true), isFalse);
    });

    test('changelog backend berbentuk daftar terbaca sebagai baris', () {
      final item = UpdateChangelogItem.fromJson({
        'version': '1.3.6',
        'date': '2026-12-25',
        'changes': ['Satu', 'Dua'],
      });
      expect(item.changes, '• Satu\n• Dua');
    });
  });
}
