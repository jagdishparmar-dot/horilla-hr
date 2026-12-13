import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/app_update/app_update_models.dart';
import 'package:horilla_employee/features/app_update/version_compare.dart';

void main() {
  group('compareSemver', () {
    test('orders dotted versions', () {
      expect(compareSemver('1.0.4', '1.0.5'), lessThan(0));
      expect(compareSemver('1.0.5', '1.0.5'), 0);
      expect(compareSemver('1.1.0', '1.0.9'), greaterThan(0));
    });

    test('ignores build metadata', () {
      expect(compareSemver('1.0.5+9', '1.0.5'), 0);
      expect(isVersionBelow('1.0.4+8', '1.0.5'), isTrue);
      expect(isVersionBelow('1.0.5+1', '1.0.5'), isFalse);
    });

    test('empty minimum never forces', () {
      expect(isVersionBelow('1.0.0', ''), isFalse);
      expect(isVersionBelow('1.0.0', '   '), isFalse);
    });
  });

  group('AppUpdateConfig', () {
    test('parses android block and defaults store url', () {
      final config = AppUpdateConfig.fromJson({
        'android': {
          'min_version': '1.0.5',
          'latest_version': '1.0.6',
        },
      });
      expect(config.android.minVersion, '1.0.5');
      expect(config.android.latestVersion, '1.0.6');
      expect(config.android.storeUrl, contains('com.codefest.clockme'));
    });

    test('treats blank versions as null', () {
      final config = AppUpdateConfig.fromJson({
        'android': {
          'min_version': '  ',
          'store_url': 'https://example.com/app',
        },
      });
      expect(config.android.minVersion, isNull);
      expect(config.android.storeUrl, 'https://example.com/app');
    });
  });
}
