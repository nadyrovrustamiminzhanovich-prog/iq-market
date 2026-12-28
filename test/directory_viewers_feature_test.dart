import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/models/ad_viewer_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/widgets/admin/ad_viewers_sheet.dart';
import 'package:iqmarket/widgets/home/popular_organizations_home.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

DirectoryItemModel _sampleDirectoryItem({
  String id = 'dir_test_1',
  DirectorySection section = DirectorySection.cafe,
  String subCategory = 'Кафе',
  String title = 'Кафе Арман',
  int views = 17,
}) {
  return DirectoryItemModel(
    id: id,
    section: section,
    subCategory: subCategory,
    title: title,
    description: 'Вкусная кухня и быстрая доставка',
    city: 'Чунджа',
    address: 'ул. Абылай хана 12',
    phone: '+77001112233',
    whatsapp: '+77001112233',
    workingHours: '09:00 - 23:00',
    deliveryType: section == DirectorySection.cafe ? 'free' : 'none',
    status: 'approved',
    authorId: 'owner_dir_uid',
    authorName: 'Айбек',
    ratingAvg: 4.8,
    reviewsCount: 5,
    ratingSum: 24,
    views: views,
    createdAt: DateTime(2026, 12, 20, 12, 0),
    updatedAt: DateTime(2026, 12, 20, 12, 0),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'app_lang': 'Русский'});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    await StorageService.init();
  });

  test('DirectoryItemModel preserves views across serialization and copyWith', () {
    final original = _sampleDirectoryItem(views: 42);
    expect(original.views, 42);

    final firestoreMap = original.toFirestoreMap();
    expect(firestoreMap['views'], 42);
    expect(DirectoryItemModel.fromMap(firestoreMap, original.id).views, 42);

    final jsonMap = original.toJsonMap();
    expect(jsonMap['views'], 42);
    expect(DirectoryItemModel.fromJsonMap(jsonMap).views, 42);

    final copied = original.copyWith(views: 99);
    expect(copied.views, 99);
    expect(original.views, 42);

    // Default when field is absent
    final mapWithoutViews = Map<String, dynamic>.from(firestoreMap)..remove('views');
    expect(DirectoryItemModel.fromMap(mapWithoutViews, 'dir_no_views').views, 0);
  });

  testWidgets('PopularOrganizationsHome hides views badge for regular users and handles admin tap independently',
      (tester) async {
    final item = _sampleDirectoryItem(views: 33);
    int cardTaps = 0;
    DirectoryItemModel? viewsTappedItem;

    // Regular user
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PopularOrganizationsHome(
              items: [item],
              isLoading: false,
              lang: 'Русский',
              isAdmin: false,
              onRetry: () {},
              onAddTap: () {},
              onViewAllTap: () {},
              onItemTap: (_) => cardTaps++,
              onViewsTap: (i) => viewsTappedItem = i,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(ValueKey('popular_org_admin_views_${item.id}')), findsNothing);

    // Admin user
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PopularOrganizationsHome(
              items: [item],
              isLoading: false,
              lang: 'Русский',
              isAdmin: true,
              onRetry: () {},
              onAddTap: () {},
              onViewAllTap: () {},
              onItemTap: (_) => cardTaps++,
              onViewsTap: (i) => viewsTappedItem = i,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final badge = find.byKey(ValueKey('popular_org_admin_views_${item.id}'));
    expect(badge, findsOneWidget);
    expect(find.text('33'), findsOneWidget);

    await tester.tap(badge);
    await tester.pumpAndSettle();

    expect(viewsTappedItem?.id, item.id);
    expect(cardTaps, 0);
  });

  testWidgets('DirectoryDetailScreen (standard & emergency) shows admin views pill only for admin and opens viewers sheet at 320x640',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    final viewers = <AdViewerRecord>[
      AdViewerRecord(
        logId: 'owner_dir_uid_dir_test_1',
        userId: 'owner_dir_uid',
        displayName: 'Айбек Нурланов',
        phone: '+7 700 111 22 33',
        accountType: 'user',
        viewedAt: DateTime.now().subtract(const Duration(minutes: 5)),
      ),
    ];

    for (final section in [DirectorySection.cafe, DirectorySection.emergency]) {
      final item = _sampleDirectoryItem(
        id: 'dir_${section.id}_1',
        section: section,
        subCategory: section == DirectorySection.emergency ? 'Акимат' : 'Кафе',
        title: section == DirectorySection.emergency ? 'Акимат Чунджа' : 'Кафе Арман',
        views: 25,
      );

      // Non-admin: pill hidden
      config.setLanguage('Русский');
      await tester.pumpWidget(
        ChangeNotifierProvider<AppConfigProvider>.value(
          value: config,
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.10),
              ),
              child: DirectoryDetailScreen(
                item: item,
                initialReviews: const [],
                isAdminOverride: false,
                trackViews: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('directory_detail_admin_views_${item.id}')), findsNothing);
      expect(tester.takeException(), isNull);

      // Admin across RU / KZ / UG
      for (final lang in ['Русский', 'Қазақша', 'Уйғурчә']) {
        config.setLanguage(lang);
        await tester.pumpWidget(
          ChangeNotifierProvider<AppConfigProvider>.value(
            value: config,
            child: MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 640),
                  textScaler: TextScaler.linear(1.10),
                ),
                child: DirectoryDetailScreen(
                  key: ValueKey('detail_${section.id}_$lang'),
                  item: item,
                  initialReviews: const [],
                  isAdminOverride: true,
                  trackViews: false,
                  viewersLoaderOverride: (_) async => viewers,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final pill = find.byKey(ValueKey('directory_detail_admin_views_${item.id}'));
        expect(pill, findsOneWidget);
        expect(find.text('25'), findsOneWidget);

        await tester.tap(pill);
        await tester.pumpAndSettle();

        expect(find.text(TranslationService.t('who_viewed_title', lang)), findsOneWidget);
        expect(find.text('Айбек Нурланов'), findsOneWidget);

        // Close sheet
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        final err = tester.takeException();
        expect(err, isNull,
            reason:
                'section=${section.id} lang=$lang error=${err?.toString()}');
      }
    }
  });

  testWidgets('AdViewersSheet.forDirectory displays counts, filters, empty and error states at 320x640 across RU/KZ/UG',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final item = _sampleDirectoryItem(views: 5);
    final viewers = <AdViewerRecord>[
      AdViewerRecord(
        logId: 'owner_dir_uid_dir_test_1',
        userId: 'owner_dir_uid',
        displayName: 'Айбек Нурланов',
        phone: '+7 700 111 22 33',
        accountType: 'user',
        viewedAt: DateTime.now().subtract(const Duration(minutes: 10)),
      ),
      AdViewerRecord(
        logId: 'admin_uid_dir_test_1',
        userId: 'admin_uid',
        displayName: 'Модератор',
        email: 'admin@iqmarket.kz',
        accountType: 'admin',
        viewedAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      AdViewerRecord(
        logId: 'guest_abc12345_dir_test_1',
        userId: null,
        viewerId: 'install-uuid-9876',
        accountType: 'guest',
        viewedAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    ];

    for (final lang in ['Русский', 'Қазақша', 'Уйғурчә']) {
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
                child: AdViewersSheet.forDirectory(
                  key: ValueKey('dir_sheet_$lang'),
                  item: item,
                  lang: lang,
                  viewersLoader: (_) async => viewers,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(TranslationService.t('who_viewed_title', lang)), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(
        find.text(TranslationService.t('views_unlogged_note', lang).replaceAll('{count}', '2')),
        findsOneWidget,
      );
      expect(find.text(TranslationService.t('views_author_badge', lang)), findsOneWidget);
      expect(find.text(TranslationService.t('views_admin_badge', lang)), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ad_viewers_filter_users')));
      await tester.pumpAndSettle();
      expect(find.text('Айбек Нурланов'), findsOneWidget);
      expect(find.text(TranslationService.t('views_guest_user', lang)), findsNothing);

      await tester.tap(find.byKey(const ValueKey('ad_viewers_filter_guests')));
      await tester.pumpAndSettle();
      expect(find.text('Айбек Нурланов'), findsNothing);
      expect(find.text(TranslationService.t('views_guest_user', lang)), findsOneWidget);

      expect(tester.takeException(), isNull);
    }

    // Empty state uses dir_views_empty_sub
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
              child: AdViewersSheet.forDirectory(
                key: const ValueKey('dir_sheet_empty'),
                item: _sampleDirectoryItem(views: 0),
                lang: 'Русский',
                viewersLoader: (_) async => const [],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(TranslationService.t('dir_views_empty_sub', 'Русский')), findsOneWidget);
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
              child: AdViewersSheet.forDirectory(
                key: const ValueKey('dir_sheet_error'),
                item: item,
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
    expect(find.text(TranslationService.t('views_load_error', 'Русский')), findsOneWidget);

    await tester.tap(find.text(TranslationService.t('try_again', 'Русский')));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Айбек Нурланов'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
