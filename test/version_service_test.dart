import 'package:flutter_test/flutter_test.dart';
import 'package:iqmarket/services/version_service.dart';

void main() {
  group('VersionService.evaluateVersionData', () {
    test('returns empty result when app is up to date', () {
      final result = VersionService.evaluateVersionData(
        {
          'min_version_code': 1,
          'latest_version_code': 5,
          'latest_version_name': '1.0.2',
        },
        currentCode: 5,
      );
      expect(result.forceUpdateStoreUrl, isNull);
      expect(result.optionalUpdate, isNull);
    });

    test('returns optionalUpdate when currentCode < latestVersionCode and >= min', () {
      final result = VersionService.evaluateVersionData(
        {
          'min_version_code': 1,
          'latest_version_code': 6,
          'latest_version_name': '1.0.3',
          'store_url': 'https://play.google.com/store/apps/details?id=com.iqmarket.app',
          'changelog_ru': 'Новое фото в WhatsApp\nФикс чатов',
        },
        currentCode: 5,
      );
      expect(result.forceUpdateStoreUrl, isNull);
      expect(result.optionalUpdate, isNotNull);
      expect(result.optionalUpdate!.latestVersionCode, 6);
      expect(result.optionalUpdate!.latestVersionName, '1.0.3');
      expect(
        result.optionalUpdate!.linesFor('Русский'),
        ['Новое фото в WhatsApp', 'Фикс чатов'],
      );
    });

    test('suppresses optionalUpdate within 24h cooldown for same latestVersionCode', () {
      final now = DateTime(2026, 12, 12, 18, 0);
      final dismissedAt23hAgo =
          now.subtract(const Duration(hours: 23, minutes: 59)).millisecondsSinceEpoch;

      final suppressed = VersionService.evaluateVersionData(
        {
          'min_version_code': 1,
          'latest_version_code': 6,
        },
        currentCode: 5,
        dismissedCode: 6,
        dismissedAtMs: dismissedAt23hAgo,
        now: now,
      );
      expect(suppressed.optionalUpdate, isNull);

      final dismissedAt25hAgo =
          now.subtract(const Duration(hours: 25)).millisecondsSinceEpoch;
      final shownAfter24h = VersionService.evaluateVersionData(
        {
          'min_version_code': 1,
          'latest_version_code': 6,
        },
        currentCode: 5,
        dismissedCode: 6,
        dismissedAtMs: dismissedAt25hAgo,
        now: now,
      );
      expect(shownAfter24h.optionalUpdate, isNotNull);

      final shownForNewerRelease = VersionService.evaluateVersionData(
        {
          'min_version_code': 1,
          'latest_version_code': 7,
        },
        currentCode: 5,
        dismissedCode: 6,
        dismissedAtMs: dismissedAt23hAgo,
        now: now,
      );
      expect(shownForNewerRelease.optionalUpdate?.latestVersionCode, 7);
    });

    test('returns forceUpdateStoreUrl when below min_version_code even if dismissed', () {
      final now = DateTime(2026, 12, 12, 18, 0);
      final result = VersionService.evaluateVersionData(
        {
          'min_supported_version_code': 5,
          'latest_version_code': 6,
          'store_url': 'https://play.google.com/store/apps/details?id=com.iqmarket.app',
        },
        currentCode: 4,
        dismissedCode: 6,
        dismissedAtMs: now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch,
        now: now,
      );
      expect(result.forceUpdateStoreUrl, isNotNull);
      expect(result.optionalUpdate, isNull);
    });
  });

  group('UpdateChangelog.linesFor', () {
    test('handles both List and String across RU, KZ, and UG with fallback', () {
      const changelog = UpdateChangelog(
        storeUrl: 'https://play.google.com/store/apps/details?id=com.iqmarket.app',
        latestVersionCode: 6,
        latestVersionName: '1.0.3',
        changelogByLang: {
          'changelog_ru': 'Пункт 1\n\nПункт 2',
          'changelog_kk': ['Жаңалық 1', 'Жаңалық 2'],
          'changelog_ug': 'Йеңилиқ 1',
        },
      );

      expect(changelog.linesFor('Русский'), ['Пункт 1', 'Пункт 2']);
      expect(changelog.linesFor('Қазақша'), ['Жаңалық 1', 'Жаңалық 2']);
      expect(changelog.linesFor('Уйғурчә'), ['Йеңилиқ 1']);

      const emptyChangelog = UpdateChangelog(
        storeUrl: 'https://play.google.com/store/apps/details?id=com.iqmarket.app',
        latestVersionCode: 6,
        changelogByLang: {},
      );
      expect(emptyChangelog.linesFor('Русский'), isNotEmpty);
      expect(emptyChangelog.linesFor('Қазақша'), isNotEmpty);
      expect(emptyChangelog.linesFor('Уйғурчә'), isNotEmpty);
    });
  });
}
