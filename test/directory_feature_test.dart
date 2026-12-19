import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_list_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/widgets/home/useful_nearby_home.dart';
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

  group('DirectoryItemModel', () {
    test('JSON roundtrip preserves menuItems, rating, and status', () {
      final now = DateTime(2026, 12, 13, 12, 0);
      final original = DirectoryItemModel(
        id: 'cafe_1',
        section: DirectorySection.cafe,
        subCategory: 'Кафе',
        title: 'Кафе «Восток»',
        description: 'Уйгурская и восточная кухня',
        city: 'Чунджа',
        address: 'ул. Аль-Фараби, 42',
        phone: '+7 777 111 22 33',
        whatsapp: '+7 777 111 22 33',
        workingHours: '09:00 – 23:00',
        tags: const ['Халяль', 'Доставка'],
        paymentMethods: const ['Наличные', 'Kaspi QR'],
        menuItems: const [
          DirectoryMenuItem(
            id: 'm1',
            name: 'Гуйру лагман',
            category: 'Горячее',
            price: 1600,
            description: '400 г • домашняя лапша',
          ),
        ],
        status: 'approved',
        authorId: 'u1',
        authorName: 'Рустам',
        isVerified: true,
        ratingAvg: 4.8,
        reviewsCount: 15,
        ratingSum: 72,
        createdAt: now,
        updatedAt: now,
      );

      final restored = DirectoryItemModel.fromJsonMap(original.toJsonMap());
      expect(restored.id, 'cafe_1');
      expect(restored.section, DirectorySection.cafe);
      expect(restored.title, 'Кафе «Восток»');
      expect(restored.menuItems.length, 1);
      expect(restored.menuItems.first.name, 'Гуйру лагман');
      expect(restored.menuItems.first.price, 1600);
      expect(restored.ratingAvg, 4.8);
      expect(restored.reviewsCount, 15);
      expect(restored.status, 'approved');
      expect(restored.isVerified, isTrue);
      expect(restored.paymentMethods, const ['Наличные', 'Kaspi QR']);
    });

    test('Cafe subcategories match exact updated list without Своя доставка', () {
      expect(
        DirectorySection.cafe.subCategories,
        const [
          'Все',
          'Кафе',
          'Столовая',
          'Самса и тандыр',
          'Суши и пицца',
          'Донер и фастфуд',
          'Домашняя еда / Полуфабрикаты',
          'Торты и выпечка',
          'Банкетный зал',
          'Мясная лавка / Халяль',
          'Другое',
        ],
      );
      expect(
        DirectorySection.cafe.subCategories.contains('Своя доставка'),
        isFalse,
      );
      expect(
        DirectorySection.cafe.presetTags.contains('Своя доставка'),
        isFalse,
      );
    });
  });

  group('UsefulNearbyHome widget', () {
    testWidgets('renders all 4 section cards without overflow on 360px width',
        (tester) async {
      DirectorySection? tappedSection;
      bool addTapped = false;

      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: UsefulNearbyHome(
                  onSectionTap: (s) => tappedSection = s,
                  onAddTap: () => addTapped = true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Полезное рядом'), findsOneWidget);
      expect(find.text('Добавить'), findsOneWidget);
      expect(find.textContaining('Кафе'), findsOneWidget);
      expect(find.text('Медицина'), findsOneWidget);
      expect(find.textContaining('Мастера'), findsOneWidget);
      expect(find.text('Справочник'), findsOneWidget);

      await tester.tap(find.text('Медицина'));
      expect(tappedSection, DirectorySection.medicine);

      await tester.tap(find.text('Добавить'));
      expect(addTapped, isTrue);
    });
  });

  group('DirectoryListScreen and DirectoryDetailScreen', () {
    testWidgets('DirectoryListScreen displays medicine items and filters',
        (tester) async {
      final now = DateTime(2026, 12, 13);
      final items = [
        DirectoryItemModel(
          id: 'med_1',
          section: DirectorySection.medicine,
          subCategory: 'Аптека 24/7',
          title: 'Аптека «Шипа»',
          city: 'Чунджа',
          address: 'ул. Искандерова, 15',
          phone: '+7 777 000 11 22',
          whatsapp: '+7 777 000 11 22',
          is24Hours: true,
          status: 'approved',
          authorId: 'u1',
          isVerified: true,
          ratingAvg: 4.9,
          reviewsCount: 18,
          ratingSum: 88,
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'med_2',
          section: DirectorySection.medicine,
          subCategory: 'УЗИ и анализы',
          title: 'Медцентр «Денсаулық»',
          city: 'Чунджа',
          address: 'ул. Абая, 8',
          phone: '+7 777 222 33 44',
          workingHours: '08:00 – 19:00',
          tags: const ['УЗИ', 'Анализы', 'Терапевт'],
          status: 'approved',
          authorId: 'u2',
          ratingAvg: 4.7,
          reviewsCount: 29,
          ratingSum: 136,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: MaterialApp(
            home: DirectoryListScreen(
              section: DirectorySection.medicine,
              initialCity: 'Чунджа',
              initialItems: items,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Аптека «Шипа»'), findsOneWidget);
      expect(find.text('Медцентр «Денсаулық»'), findsOneWidget);

      await tester.tap(find.text('Аптека 24/7'));
      await tester.pumpAndSettle();
      expect(find.text('Аптека «Шипа»'), findsOneWidget);
      expect(find.text('Медцентр «Денсаулық»'), findsNothing);
    });

    testWidgets('DirectoryDetailScreen renders cafe menu and tabs cleanly',
        (tester) async {
      final now = DateTime(2026, 12, 13);
      final cafe = DirectoryItemModel(
        id: 'cafe_1',
        section: DirectorySection.cafe,
        subCategory: 'Кафе',
        title: 'Кафе «Восток»',
        description: 'Домашний лагман и шашлык на углях',
        city: 'Чунджа',
        address: 'ул. Аль-Фараби, 42',
        phone: '+7 777 111 22 33',
        whatsapp: '+7 777 111 22 33',
        workingHours: '09:00 – 23:00',
        menuItems: const [
          DirectoryMenuItem(
            id: '1',
            name: 'Гуйру лагман',
            category: 'Горячее',
            price: 1600,
            description: '400 г • домашняя лапша',
          ),
          DirectoryMenuItem(
            id: '2',
            name: 'Шашлык из баранины',
            category: 'Шашлык',
            price: 1400,
            description: '1 палочка • с луком',
          ),
        ],
        status: 'approved',
        authorId: 'u1',
        isVerified: true,
        ratingAvg: 4.8,
        reviewsCount: 2,
        ratingSum: 10,
        createdAt: now,
        updatedAt: now,
      );

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: MaterialApp(
            home: DirectoryDetailScreen(
              item: cafe,
              initialReviews: [
                DirectoryReviewModel(
                  id: 'r1',
                  itemId: 'cafe_1',
                  userId: 'u2',
                  userName: 'Дильмурат',
                  rating: 5,
                  comment: 'Очень вкусный лагман!',
                  createdAt: now,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Кафе «Восток»'), findsOneWidget);
      expect(find.text('Гуйру лагман'), findsOneWidget);
      expect(find.text('1 600 ₸'), findsOneWidget);
      expect(find.text('Шашлык из баранины'), findsOneWidget);
    });

    testWidgets('DirectorySubmitScreen shows +7 prefix, masks digits, blocks leading 8',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: const MaterialApp(
            home: DirectorySubmitScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final phoneField =
          find.widgetWithText(TextFormField, 'Телефон для звонка *');
      await tester.scrollUntilVisible(
        phoneField,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('+7'), findsOneWidget);

      await tester.ensureVisible(phoneField);
      await tester.enterText(phoneField, '8');
      await tester.pump();
      expect(find.text('8'), findsNothing);

      await tester.enterText(phoneField, '87071234567');
      await tester.pump();
      expect(find.text('(707) 123-45-67'), findsOneWidget);
    });

    testWidgets(
        'Tapping cafe menu dish opens dish detail sheet and photo viewer',
        (tester) async {
      final now = DateTime(2026, 12, 13);
      final cafe = DirectoryItemModel(
        id: 'cafe_dish_tap',
        section: DirectorySection.cafe,
        subCategory: 'Кафе',
        title: 'Кафе «Восток»',
        city: 'Чунджа',
        phone: '+7 (707) 123-45-67',
        whatsapp: '+7 (707) 123-45-67',
        photos: const [
          'https://example.com/cafe1.jpg',
          'https://example.com/cafe2.jpg',
        ],
        menuItems: const [
          DirectoryMenuItem(
            id: 'dish_1',
            name: 'Гуйру лагман',
            category: 'Горячее',
            price: 1600,
            description: 'Домашняя тянутая лапша с говядиной и свежими овощами, 400 г.',
            photoUrl: 'https://example.com/lagman.jpg',
          ),
        ],
        status: 'approved',
        authorId: 'u1',
        createdAt: now,
        updatedAt: now,
      );

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: MaterialApp(
            home: DirectoryDetailScreen(
              item: cafe,
              initialReviews: const [],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Tap hero photo -> opens DirectoryPhotoViewer
      await tester.tap(find.byType(PageView).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(DirectoryPhotoViewer), findsOneWidget);
      expect(find.text('1/2'), findsWidgets);

      // Close hero photo viewer
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(DirectoryPhotoViewer), findsNothing);

      // Tap cafe menu dish -> opens Dish Detail Sheet
      await tester.tap(find.text('Гуйру лагман'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Описание блюда'), findsOneWidget);
      expect(
        find.text(
          'Домашняя тянутая лапша с говядиной и свежими овощами, 400 г.',
        ),
        findsWidgets,
      );
      expect(find.text('Горячее'), findsOneWidget);
      expect(find.text('1 600 ₸'), findsWidgets);

      // Tap dish photo inside bottom sheet -> opens DirectoryPhotoViewer
      await tester.tap(find.byIcon(Icons.fullscreen_rounded).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(DirectoryPhotoViewer), findsOneWidget);
    });

    testWidgets(
        'Tapping item thumbnail in DirectoryListScreen opens DirectoryPhotoViewer',
        (tester) async {
      final now = DateTime(2026, 12, 13);
      final cafe = DirectoryItemModel(
        id: 'cafe_thumb',
        section: DirectorySection.cafe,
        subCategory: 'Кафе',
        title: 'Шашлычная «Али»',
        city: 'Чунджа',
        photos: const [
          'https://example.com/shashlik1.jpg',
          'https://example.com/shashlik2.jpg',
        ],
        status: 'approved',
        authorId: 'u1',
        createdAt: now,
        updatedAt: now,
      );

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: MaterialApp(
            home: DirectoryListScreen(
              section: DirectorySection.cafe,
              initialCity: 'Чунджа',
              initialItems: [cafe],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byType(CachedNetworkImage).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(DirectoryPhotoViewer), findsOneWidget);
    });

    testWidgets(
        'DirectorySubmitScreen adds dish with description and reopens it for editing',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: const MaterialApp(
            home: DirectorySubmitScreen(initialSection: DirectorySection.cafe),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final addDishBtn = find.text('Добавить блюдо');
      await tester.scrollUntilVisible(
        addDishBtn,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(addDishBtn);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Название блюда *'),
        'Плов по-домашнему',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Цена (₸) *'),
        '1800',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Описание блюда (состав, вес)'),
        'Баранина, лазерный рис, морковь, 450 г',
      );

      final submitDishBtn = find.widgetWithText(ElevatedButton, 'Добавить');
      await tester.ensureVisible(submitDishBtn);
      await tester.tap(submitDishBtn);
      await tester.pumpAndSettle();

      expect(find.text('Плов по-домашнему • 1 800 ₸'), findsOneWidget);
      expect(
        find.textContaining('Баранина, лазерный рис, морковь, 450 г'),
        findsOneWidget,
      );

      // Reopen dish for editing by tapping the dish row
      await tester.tap(find.text('Плов по-домашнему • 1 800 ₸'));
      await tester.pumpAndSettle();
      expect(find.text('Редактировать блюдо'), findsOneWidget);
      expect(
        find.text('Баранина, лазерный рис, морковь, 450 г'),
        findsOneWidget,
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Описание блюда (состав, вес)'),
        'Обновлённое описание: с чесноком и айвой, 450 г',
      );
      final saveDishBtn = find.widgetWithText(ElevatedButton, 'Сохранить');
      await tester.ensureVisible(saveDishBtn);
      await tester.tap(saveDishBtn);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Обновлённое описание: с чесноком и айвой, 450 г'),
        findsOneWidget,
      );
    });
  });

  group('Responsive & TextScaler 1.10x stress tests (320px width, RU/KZ/UG)', () {
    Widget wrapScaled(Widget child, AppConfigProvider config) {
      return ChangeNotifierProvider.value(
        value: config,
        child: MaterialApp(
          builder: (context, c) => MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.10),
            ),
            child: c!,
          ),
          home: child,
        ),
      );
    }

    testWidgets('UsefulNearbyHome fits 320px width with 1.10x font across RU/KZ/UG',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final config = AppConfigProvider(useFirebase: false);
      for (final lang in const ['Русский', 'Қазақша', 'Уйғурчә']) {
        config.setLanguage(lang);
        await tester.pumpWidget(
          wrapScaled(
            Scaffold(
              body: SingleChildScrollView(
                child: UsefulNearbyHome(
                  onSectionTap: (_) {},
                  onAddTap: () {},
                ),
              ),
            ),
            config,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull,
            reason: 'Overflow on UsefulNearbyHome for $lang');
      }
    });

    testWidgets('DirectoryList, Detail & Submit fit 320px width with 1.10x font',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage('Русский');
      final now = DateTime(2026, 12, 13);
      final cafe = DirectoryItemModel(
        id: 'cafe_stress',
        section: DirectorySection.cafe,
        subCategory: 'Донер и фастфуд',
        title: 'Кафе «Восток» Чунджа',
        city: 'Чунджа',
        address: 'ул. Аль-Фараби, 42',
        phone: '+7 (707) 123-45-67',
        whatsapp: '+7 (707) 123-45-67',
        workingHours: '09:00 – 23:00',
        deliveryType: 'own',
        allowChat: true,
        tags: const ['Халяль', 'Кабинки'],
        paymentMethods: const ['Наличные', 'Kaspi QR'],
        menuItems: const [
          DirectoryMenuItem(
            id: 'm1',
            name: 'Гуйру лагман',
            category: 'Горячее',
            price: 1600,
          ),
        ],
        status: 'approved',
        authorId: 'owner_1',
        isVerified: true,
        ratingAvg: 4.9,
        reviewsCount: 10,
        ratingSum: 49,
        createdAt: now,
        updatedAt: now,
      );

      final origOnErr = FlutterError.onError;
      final captured = <String>[];
      FlutterError.onError = (details) {
        captured.add(details.toString());
        origOnErr?.call(details);
      };
      await tester.pumpWidget(
        wrapScaled(
          DirectoryListScreen(
            section: DirectorySection.cafe,
            initialCity: 'Чунджа',
            initialItems: [cafe],
          ),
          config,
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = origOnErr;
      final listErr = tester.takeException();
      expect(listErr, isNull,
          reason: 'Overflow on DirectoryListScreen: ${captured.join('\n')}');

      final origDetailErr = FlutterError.onError;
      final detailCaptured = <String>[];
      FlutterError.onError = (details) {
        detailCaptured.add(details.toString());
        origDetailErr?.call(details);
      };
      await tester.pumpWidget(
        wrapScaled(
          DirectoryDetailScreen(
            item: cafe,
            initialReviews: const [],
          ),
          config,
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = origDetailErr;
      expect(tester.takeException(), isNull,
          reason: 'Overflow on DirectoryDetailScreen: ${detailCaptured.join('\n')}');

      // Open Dish Detail Sheet on 320px width + 1.10x font scale
      await tester.drag(find.byType(NestedScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Гуйру лагман'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'Overflow on Dish Detail Sheet');
      Navigator.of(tester.element(find.text('Описание блюда'))).pop();
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        wrapScaled(const DirectorySubmitScreen(), config),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'Overflow on DirectorySubmitScreen');
    });
  });
}
