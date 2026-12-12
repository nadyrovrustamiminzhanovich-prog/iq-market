import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/services/ad_share_service.dart';
import 'package:iqmarket/services/deep_link_service.dart';

void main() {
  AdModel makeAd({
    String id = 'ad_123',
    String title = 'iPhone 15 Pro',
    String description = 'В отличном состоянии, полный комплект',
    double price = 450000,
    String category = 'Электроника',
    List<String> images = const ['https://example.com/photo.jpg'],
    String location = 'Чунджа',
  }) {
    return AdModel(
      id: id,
      title: title,
      description: description,
      price: price,
      category: category,
      images: images,
      userId: 'user_1',
      userName: 'Алишер',
      userEmail: 'test@example.com',
      timestamp: DateTime(2026, 12, 12),
      location: location,
    );
  }

  group('AdShareService helpers', () {
    test('sanitizeFileSlug cleans unsafe chars and caps length', () {
      expect(AdShareService.sanitizeFileSlug('ad/123?foo=bar'), 'ad_123_foo_bar');
      expect(AdShareService.sanitizeFileSlug('***'), '___');
      expect(AdShareService.sanitizeFileSlug(''), 'ad');
      final longId = 'a' * 60;
      expect(AdShareService.sanitizeFileSlug(longId).length, 40);
    });

    test('detectImageExtensionFromBytes identifies JPEG, PNG and rejects unknown', () {
      expect(
        AdShareService.detectImageExtensionFromBytes(
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        ),
        'jpg',
      );
      expect(
        AdShareService.detectImageExtensionFromBytes(
          Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D]),
        ),
        'png',
      );
      expect(
        AdShareService.detectImageExtensionFromBytes(
          Uint8List.fromList([0x52, 0x49, 0x46, 0x46]), // RIFF (WebP)
        ),
        isNull,
      );
      expect(
        AdShareService.detectImageExtensionFromBytes(Uint8List(0)),
        isNull,
      );
    });

    test('firstValidImageUrl skips empty entries and trims', () {
      expect(AdShareService.firstValidImageUrl([]), isNull);
      expect(AdShareService.firstValidImageUrl(['  ', '']), isNull);
      expect(
        AdShareService.firstValidImageUrl([' ', ' https://example.com/1.jpg ', 'https://example.com/2.jpg']),
        'https://example.com/1.jpg',
      );
    });
  });

  group('DeepLinkService.extractAdIdFromUri', () {
    test('extracts valid IDs from https and custom scheme links', () {
      expect(
        DeepLinkService.extractAdIdFromUri(
          Uri.parse('https://iq-market-3dc07.web.app/ad?id=abc123'),
        ),
        'abc123',
      );
      expect(
        DeepLinkService.extractAdIdFromUri(
          Uri.parse('https://iq-market-3dc07.web.app/ad/abc123'),
        ),
        'abc123',
      );
      expect(
        DeepLinkService.extractAdIdFromUri(
          Uri.parse('iqmarket://ad?id=abc_123-XYZ'),
        ),
        'abc_123-XYZ',
      );
      expect(
        DeepLinkService.extractAdIdFromUri(
          Uri.parse('iqmarket://ad/abc123'),
        ),
        'abc123',
      );
    });

    test('rejects OG image proxy URLs and invalid IDs', () {
      expect(
        DeepLinkService.extractAdIdFromUri(
          Uri.parse('https://iq-market-3dc07.web.app/ad/og-image.jpg?id=abc123'),
        ),
        isNull,
      );
      expect(
        DeepLinkService.extractAdIdFromUri(
          Uri.parse('https://iq-market-3dc07.web.app/ad?id=abc123&og_image=1'),
        ),
        isNull,
      );
      expect(
        DeepLinkService.extractAdIdFromUri(
          Uri.parse('https://iq-market-3dc07.web.app/ad/image?id=abc123'),
        ),
        isNull,
      );
      expect(
        DeepLinkService.extractAdIdFromUri(
          Uri.parse('https://iq-market-3dc07.web.app/ad?id=bad/id'),
        ),
        isNull,
      );
    });
  });

  group('DeepLinkService.formatShareMessage', () {
    test('formats regular priced ad in Russian, Kazakh, and Uyghur', () {
      final ad = makeAd(price: 15000);
      final ru = DeepLinkService.formatShareMessage(ad: ad, lang: 'Русский');
      expect(ru, contains('💰 Цена: 15'));
      expect(ru, contains('https://iq-market-3dc07.web.app/ad?id=ad_123'));

      final kz = DeepLinkService.formatShareMessage(ad: ad, lang: 'Қазақша');
      expect(kz, contains('💰 Бағасы: 15'));

      final ug = DeepLinkService.formatShareMessage(ad: ad, lang: 'Уйғурчә');
      expect(ug, contains('💰 Баһаси: 15'));
    });

    test('formats Отдам даром with localized free label', () {
      final freeAd = makeAd(price: 0, category: 'Отдам даром');
      expect(
        DeepLinkService.formatShareMessage(ad: freeAd, lang: 'Русский'),
        contains('Бесплатно'),
      );
      expect(
        DeepLinkService.formatShareMessage(ad: freeAd, lang: 'Қазақша'),
        contains('Тегін'),
      );
      expect(
        DeepLinkService.formatShareMessage(ad: freeAd, lang: 'Уйғурчә'),
        contains('Һәқсиз'),
      );
    });

    test('omits price line for Бюро находок across all languages', () {
      final lostAd = makeAd(price: 0, category: 'Бюро находок');
      for (final lang in ['Русский', 'Қазақша', 'Уйғурчә']) {
        final msg = DeepLinkService.formatShareMessage(ad: lostAd, lang: lang);
        expect(msg, isNot(contains('💰')));
        expect(msg, contains('Бюро находок'));
      }
    });

    test('formats zero-price regular ad as Договорная (not Бесплатно) in RU, KZ, UG', () {
      final negotiableAd = makeAd(price: 0, category: 'Авто');
      final ru = DeepLinkService.formatShareMessage(ad: negotiableAd, lang: 'Русский');
      expect(ru, contains('Договорная'));
      expect(ru, isNot(contains('Бесплатно')));

      final kz = DeepLinkService.formatShareMessage(ad: negotiableAd, lang: 'Қазақша');
      expect(kz, contains('Келісімді'));
      expect(kz, isNot(contains('Тегін')));

      final ug = DeepLinkService.formatShareMessage(ad: negotiableAd, lang: 'Уйғурчә');
      expect(ug, contains('Келишимлик'));
      expect(ug, isNot(contains('Һәқсиз')));
    });
  });
}
