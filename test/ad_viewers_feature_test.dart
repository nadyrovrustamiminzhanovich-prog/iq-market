import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/ad_viewer_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/widgets/admin/ad_viewers_sheet.dart';
import 'package:iqmarket/widgets/product/product_main_info_section.dart';
import 'package:iqmarket/widgets/product_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

AdModel _sampleAd({int views = 12}) => AdModel(
      id: 'ad_test_1',
      title: 'iPhone 15 Pro Max 256GB идеальное состояние',
      description: 'Продаю телефон в отличном состоянии',
      price: 520000,
      category: 'Электроника',
      images: const [],
      userId: 'owner_uid',
      userName: 'Айбек',
      userEmail: 'aibek@example.com',
      userPhone: '+77001112233',
      timestamp: DateTime(2026, 12, 20, 14, 30),
      views: views,
      favoritesCount: 3,
      location: 'Чунджа',
      condition: 'Б/у',
      isBargainAllowed: true,
      active: true,
      status: 'active',
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'app_lang': 'Русский'});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    await StorageService.init();
  });

  testWidgets('ProductCard hides views badge for regular users and handles admin tap independently',
      (tester) async {
    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final ad = _sampleAd(views: 42);
    int cardTaps = 0;
    int viewsTaps = 0;

    // Regular user
    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 180,
              height: 240,
              child: ProductCard(
                ad: ad,
                isFavorite: false,
                isAdmin: false,
                onTap: () => cardTaps++,
                onToggleFavorite: () {},
                onViewsTap: () => viewsTaps++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(ValueKey('product_card_admin_views_${ad.id}')), findsNothing);

    // Admin user
    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 180,
              height: 240,
              child: ProductCard(
                ad: ad,
                isFavorite: false,
                isAdmin: true,
                onTap: () => cardTaps++,
                onToggleFavorite: () {},
                onViewsTap: () => viewsTaps++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final badge = find.byKey(ValueKey('product_card_admin_views_${ad.id}'));
    expect(badge, findsOneWidget);
    expect(find.text('42'), findsOneWidget);

    await tester.tap(badge);
    await tester.pumpAndSettle();

    expect(viewsTaps, 1);
    expect(cardTaps, 0);
  });

  testWidgets('ProductMainInfoSection admin views pill works without overflow at 320x640 across RU/KZ/UG',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final ad = _sampleAd(views: 128);
    for (final lang in ['Русский', 'Қазақша', 'Уйғурчә']) {
      int tapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.10),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: ProductMainInfoSection(
                  ad: ad,
                  isFree: false,
                  isMyAd: false,
                  isArchived: false,
                  isAdmin: true,
                  lang: lang,
                  onBargainTap: () {},
                  onViewsTap: () => tapped++,
                  formatDate: (dt) => '20.12.2026 14:30',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pill = find.byKey(ValueKey('product_details_admin_views_${ad.id}'));
      expect(pill, findsOneWidget);
      expect(find.text('128'), findsOneWidget);

      await tester.tap(pill);
      await tester.pumpAndSettle();
      expect(tapped, 1);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('AdViewersSheet displays viewers, filters, empty/error states with zero overflow at 320x640',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final ad = _sampleAd(views: 5);
    final viewers = <AdViewerRecord>[
      AdViewerRecord(
        logId: 'owner_uid_ad_test_1',
        userId: 'owner_uid',
        displayName: 'Айбек Нурланов',
        phone: '+7 700 111 22 33',
        accountType: 'user',
        viewedAt: DateTime.now().subtract(const Duration(minutes: 10)),
      ),
      AdViewerRecord(
        logId: 'admin_uid_ad_test_1',
        userId: 'admin_uid',
        displayName: 'Модератор',
        email: 'admin@iqmarket.kz',
        accountType: 'admin',
        viewedAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      AdViewerRecord(
        logId: 'guest_abc12345_ad_test_1',
        userId: null,
        viewerId: 'install-uuid-9876',
        accountType: 'guest',
        viewedAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    ];

    for (final lang in ['Русский', 'Қазақша', 'Уйғурчә']) {
      String? openedUid;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.10),
            ),
            child: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: AdViewersSheet(
                  key: ValueKey('sheet_$lang'),
                  ad: ad,
                  lang: lang,
                  viewersLoader: (_) async => viewers,
                  onOpenUserCard: (uid) => openedUid = uid,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Header & summary stats
      expect(find.text(TranslationService.t('who_viewed_title', lang)), findsOneWidget);
      expect(find.text('5'), findsOneWidget); // total
      expect(find.text('2'), findsOneWidget); // registered
      expect(find.text('1'), findsOneWidget); // guests

      // Unlogged legacy note (5 - 3 = 2)
      expect(
        find.text(TranslationService.t('views_unlogged_note', lang).replaceAll('{count}', '2')),
        findsOneWidget,
      );

      // Registered viewer badges & tap
      expect(find.text(TranslationService.t('views_author_badge', lang)), findsOneWidget);
      expect(find.text(TranslationService.t('views_admin_badge', lang)), findsOneWidget);
      expect(find.text('+7 700 111 22 33'), findsOneWidget);
      expect(find.text('admin@iqmarket.kz'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ad_viewer_user_owner_uid')));
      await tester.pumpAndSettle();
      expect(openedUid, 'owner_uid');

      await tester.scrollUntilVisible(
        find.text(TranslationService.t('views_guest_user', lang)),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.text(TranslationService.t('views_guest_user', lang)), findsOneWidget);

      // Filter: Users only
      await tester.tap(find.byKey(const ValueKey('ad_viewers_filter_users')));
      await tester.pumpAndSettle();
      expect(find.text('Айбек Нурланов'), findsOneWidget);
      expect(find.text(TranslationService.t('views_guest_user', lang)), findsNothing);

      // Filter: Guests only
      await tester.tap(find.byKey(const ValueKey('ad_viewers_filter_guests')));
      await tester.pumpAndSettle();
      expect(find.text('Айбек Нурланов'), findsNothing);
      expect(find.text(TranslationService.t('views_guest_user', lang)), findsOneWidget);

      // Filter: All
      await tester.tap(find.byKey(const ValueKey('ad_viewers_filter_all')));
      await tester.pumpAndSettle();
      expect(find.text('Айбек Нурланов'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(TranslationService.t('views_guest_user', lang)),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.text(TranslationService.t('views_guest_user', lang)), findsOneWidget);

      expect(tester.takeException(), isNull);
    }

    // Empty state
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.10),
          ),
          child: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: AdViewersSheet(
                key: const ValueKey('sheet_empty'),
                ad: _sampleAd(views: 0),
                lang: 'Русский',
                viewersLoader: (_) async => const [],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Пока нет данных о просмотрах'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Error + Retry state
    int attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.10),
          ),
          child: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: AdViewersSheet(
                key: const ValueKey('sheet_error'),
                ad: ad,
                lang: 'Русский',
                viewersLoader: (_) async {
                  attempts++;
                  if (attempts == 1) throw Exception('permission-denied');
                  return viewers;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Не удалось загрузить список просмотров'), findsOneWidget);

    await tester.tap(find.text(TranslationService.t('try_again', 'Русский')));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Айбек Нурланов'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
