import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_swipeable_photo_box.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/widgets/home/popular_organizations_home.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'app_lang': 'Русский'});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    await StorageService.init();
  });

  group('DirectorySwipeablePhotoBox', () {
    testWidgets('0 photos shows fallback without PageView', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 120,
              height: 120,
              child: DirectorySwipeablePhotoBox(
                photos: [],
                fallback: Text('NO_PHOTO'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('NO_PHOTO'), findsOneWidget);
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('1 photo skips PageView and fires onTap(0)', (tester) async {
      int? tappedIndex;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 120,
              height: 120,
              child: DirectorySwipeablePhotoBox(
                photos: const ['https://example.com/only.jpg'],
                fallback: const Text('FALLBACK'),
                onTap: (i) => tappedIndex = i,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(PageView), findsNothing);
      expect(find.byType(CachedNetworkImage), findsOneWidget);

      await tester.tap(find.byType(DirectorySwipeablePhotoBox));
      await tester.pump();
      expect(tappedIndex, 0);
    });

    testWidgets('3 photos swipe horizontally and report current index on tap',
        (tester) async {
      int? tappedIndex;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                height: 160,
                child: DirectorySwipeablePhotoBox(
                  photos: const [
                    'https://example.com/1.jpg',
                    'https://example.com/2.jpg',
                    'https://example.com/3.jpg',
                  ],
                  fallback: const ColoredBox(color: Colors.grey),
                  showCounterBadge: true,
                  onTap: (i) => tappedIndex = i,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(PageView), findsOneWidget);
      expect(find.text('1/3'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-180, 0));
      await tester.pumpAndSettle();

      expect(find.text('2/3'), findsOneWidget);

      await tester.tap(find.byType(PageView));
      await tester.pump();
      expect(tappedIndex, 1);
    });
  });

  testWidgets(
      'PopularOrganizationsHome thumbnail swipes without opening card and fits 320x640/1.10x with admin badge',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final now = DateTime(2026, 12, 29);
    final org = DirectoryItemModel(
      id: 'org_swipe_1',
      section: DirectorySection.cafe,
      subCategory: 'Кафе',
      title: 'Кафе Восток',
      city: 'Чунджа',
      photos: const [
        'https://example.com/a.jpg',
        'https://example.com/b.jpg',
        'https://example.com/c.jpg',
      ],
      status: 'approved',
      authorId: 'u1',
      views: 15,
      createdAt: now,
      updatedAt: now,
    );

    int cardTaps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.10),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: PopularOrganizationsHome(
                items: [org],
                isLoading: false,
                lang: 'Русский',
                isAdmin: true,
                onRetry: () {},
                onAddTap: () {},
                onViewAllTap: () {},
                onItemTap: (_) => cardTaps++,
                onViewsTap: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final pv = find.byType(PageView);
    expect(pv, findsOneWidget);
    expect(find.byKey(ValueKey('popular_org_admin_views_${org.id}')),
        findsOneWidget);

    await tester.drag(pv, const Offset(-90, 0));
    await tester.pumpAndSettle();
    expect(cardTaps, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'DirectoryDetailScreen swipes photos in-place for cafe dishes, medicine services, and hotel rooms',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final now = DateTime(2026, 12, 29);

    final cases = <({
      String label,
      DirectorySection section,
      String subCategory,
      String itemName,
      List<String> photos,
      String initialCounter,
      String nextCounter,
    })>[
      (
        label: 'cafe',
        section: DirectorySection.cafe,
        subCategory: 'Кафе',
        itemName: 'Лагман',
        photos: const [
          'https://example.com/d1.jpg',
          'https://example.com/d2.jpg',
          'https://example.com/d3.jpg',
        ],
        initialCounter: '1/3',
        nextCounter: '2/3',
      ),
      (
        label: 'medicine',
        section: DirectorySection.medicine,
        subCategory: 'Частная клиника',
        itemName: 'УЗИ брюшной полости',
        photos: const [
          'https://example.com/m1.jpg',
          'https://example.com/m2.jpg',
        ],
        initialCounter: '1/2',
        nextCounter: '2/2',
      ),
      (
        label: 'hotels',
        section: DirectorySection.hotels,
        subCategory: 'Гостиница',
        itemName: 'Люкс 2-местный',
        photos: const [
          'https://example.com/h1.jpg',
          'https://example.com/h2.jpg',
        ],
        initialCounter: '1/2',
        nextCounter: '2/2',
      ),
    ];

    for (final c in cases) {
      final org = DirectoryItemModel(
        id: 'swipe_${c.label}',
        section: c.section,
        subCategory: c.subCategory,
        title: 'Тест ${c.label}',
        city: 'Чунджа',
        menuItems: [
          DirectoryMenuItem(
            id: 'item_${c.label}',
            name: c.itemName,
            category: '',
            price: 5000,
            photoUrl: c.photos.first,
            photoUrls: c.photos,
          ),
        ],
        status: 'approved',
        authorId: 'u1',
        createdAt: now,
        updatedAt: now,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppConfigProvider>.value(
          value: config,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.10),
              ),
              child: child!,
            ),
            home: DirectoryDetailScreen(
              key: ValueKey('detail_${c.label}'),
              item: org,
              initialReviews: const [],
              trackViews: false,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      final photoBox = find.byType(DirectorySwipeablePhotoBox).first;
      expect(photoBox, findsOneWidget, reason: 'Missing photo box for ${c.label}');
      expect(find.text(c.initialCounter), findsOneWidget,
          reason: 'Expected ${c.initialCounter} for ${c.label}');

      final pv = find.descendant(
        of: photoBox,
        matching: find.byType(PageView),
      );
      await tester.drag(pv, const Offset(-200, 0));
      await tester.pumpAndSettle();

      expect(find.text(c.nextCounter), findsOneWidget,
          reason: 'Expected ${c.nextCounter} after swipe for ${c.label}');
      expect(tester.takeException(), isNull,
          reason: 'Overflow for ${c.label}');
    }
  });
}
