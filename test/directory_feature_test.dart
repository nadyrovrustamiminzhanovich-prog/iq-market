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
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/widgets/home/useful_nearby_home.dart';
import 'package:iqmarket/widgets/product_card.dart';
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

    test('Hot springs subcategories merge hot springs and resorts with Другое', () {
      expect(
        DirectorySection.hotSprings.subCategories,
        const [
          'Все',
          'Горячие источники и базы отдыха',
          'Другое',
        ],
      );
    });

    test('Medicine subcategories leave Аптека, Лаборатория, Массаж without УЗИ or Анализы', () {
      expect(
        DirectorySection.medicine.subCategories,
        const [
          'Все',
          'Аптека',
          'Частная клиника',
          'Лаборатория',
          'Стоматология',
          'Медсестра / Капельницы',
          'Оптика',
          'Ветеринар',
          'Массаж',
          'Другое',
        ],
      );
    });

    test('Masters subcategories merge appliances and group into Авто / Техника / Дом и услуги', () {
      expect(
        DirectorySection.masters.subCategories,
        const [
          'Все',
          'СТО и авто',
          'Автоэлектрик',
          'Автострахование',
          'Эвакуатор',
          'Автозапчасти',
          'Бытовая техника',
          'Телефоны и ПК',
          'Электрик',
          'Сантехник',
          'Сварщик',
          'Грузоперевозки / Спецтехника',
          'Другое',
        ],
      );
      expect(DirectorySectionX.mastersGroups.map((g) => g.id).toList(),
          const ['auto', 'tech', 'home']);
      expect(DirectorySectionX.mastersGroups[1].subCategories,
          const ['Бытовая техника', 'Телефоны и ПК']);
    });

    test('fromMap normalizes legacy deliveryType own to none', () {
      final legacy = DirectoryItemModel.fromMap(
        {
          'section': 'cafe',
          'subCategory': 'Кафе',
          'title': 'Кафе «Тест»',
          'city': 'Чунджа',
          'deliveryType': 'own',
          'authorId': 'u1',
        },
        'legacy_1',
      );
      expect(legacy.deliveryType, 'none');
      expect(legacy.hasDelivery, isFalse);

      final freeItem = legacy.copyWith(deliveryType: 'free');
      expect(freeItem.hasDelivery, isTrue);

      final courierItem = legacy.copyWith(deliveryType: 'courier');
      expect(courierItem.hasDelivery, isTrue);
    });

    test('capitalizeFirst capitalizes words and skips URLs, handles, and phones', () {
      expect(
        DirectoryActionHelpers.capitalizeFirst('  кафе восток  '),
        'Кафе восток',
      );
      expect(
        DirectoryActionHelpers.capitalizeFirst('дәмді тағамдар'),
        'Дәмді тағамдар',
      );
      expect(
        DirectoryActionHelpers.capitalizeFirst('йеңи кафе'),
        'Йеңи кафе',
      );
      expect(
        DirectoryActionHelpers.capitalizeFirst('cafe nomoi'),
        'Cafe nomoi',
      );
      expect(
        DirectoryActionHelpers.capitalizeFirst('iPhone 15 Pro'),
        'IPhone 15 Pro',
      );
      expect(
        DirectoryActionHelpers.capitalizeFirst('https://go.2gis.com/abc'),
        'https://go.2gis.com/abc',
      );
      expect(
        DirectoryActionHelpers.capitalizeFirst('@cafe_nomoi'),
        '@cafe_nomoi',
      );
      expect(
        DirectoryActionHelpers.capitalizeFirst('+7 707 123 45 67'),
        '+7 707 123 45 67',
      );
      expect(DirectoryActionHelpers.capitalizeFirst('   '), '');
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
      expect(find.text('Аптека 24/7'), findsNothing);
      expect(find.text('УЗИ и анализы'), findsNothing);
      expect(find.text('Анализы / Лаборатория'), findsNothing);
      expect(find.text('Массаж / Массажист'), findsNothing);

      final pharmacyTab = find.text('Аптека');
      await tester.tap(pharmacyTab);
      await tester.pumpAndSettle();
      expect(find.text('Аптека «Шипа»'), findsOneWidget);
      expect(find.text('Медцентр «Денсаулық»'), findsNothing);

      final chipList = find.byType(ListView).first;
      final chipScrollable = find
          .descendant(of: chipList, matching: find.byType(Scrollable))
          .first;
      expect(find.descendant(of: chipList, matching: find.text('УЗИ')), findsNothing);
      final labTab = find.descendant(
        of: chipList,
        matching: find.text('Лаборатория'),
      );
      await tester.scrollUntilVisible(
        labTab,
        150,
        scrollable: chipScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(labTab);
      await tester.pumpAndSettle();
      expect(find.text('Медцентр «Денсаулық»'), findsOneWidget);
      expect(find.text('Аптека «Шипа»'), findsNothing);
    });

    testWidgets(
        'DirectorySubmitScreen shows delivery only for Аптека inside Medicine',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: const MaterialApp(
            home: DirectorySubmitScreen(
              initialSection: DirectorySection.medicine,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default subcategory in Medicine is Аптека -> Доставка is visible
      expect(find.text('Доставка'), findsOneWidget);

      // Switch to Стоматология -> Доставка disappears
      final dentistChip = find.widgetWithText(ChoiceChip, 'Стоматология');
      await tester.tap(dentistChip);
      await tester.pumpAndSettle();
      expect(find.text('Доставка'), findsNothing);

      // Switch to Частная клиника -> Доставка stays hidden
      final clinicChip = find.widgetWithText(ChoiceChip, 'Частная клиника');
      await tester.tap(clinicChip);
      await tester.pumpAndSettle();
      expect(find.text('Доставка'), findsNothing);

      // Switch back to Аптека -> Доставка reappears
      final pharmacyChip = find.widgetWithText(ChoiceChip, 'Аптека');
      await tester.tap(pharmacyChip);
      await tester.pumpAndSettle();
      expect(find.text('Доставка'), findsOneWidget);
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
      // Rate button moved inside Reviews tab (no sticky bottomNavigationBar)
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).bottomNavigationBar,
        isNull,
      );
      expect(find.text('Оценить'), findsNothing);
      await tester.tap(find.text('Отзывы (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Оценить'), findsOneWidget);
    });

    testWidgets(
        'DirectoryDetailScreen capitalizes lowercase title and description',
        (tester) async {
      final now = DateTime(2026, 12, 20);
      final cafe = DirectoryItemModel(
        id: 'cafe_cap',
        section: DirectorySection.cafe,
        subCategory: 'Кафе',
        title: 'кафе восток',
        description: 'вкусная домашняя еда каждый день',
        city: 'Чунджа',
        address: 'ул. абая 10',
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
      await tester.pumpAndSettle();

      expect(find.text('Кафе восток'), findsOneWidget);
      expect(find.text('Чунджа, Ул. абая 10'), findsOneWidget);
      await tester.tap(find.text('О заведении'));
      await tester.pumpAndSettle();
      expect(find.text('Вкусная домашняя еда каждый день'), findsOneWidget);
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

    testWidgets(
        'DirectorySubmitScreen shows only optional free/courier delivery chips without own or none',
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

      final freeChipFinder = find.widgetWithText(ChoiceChip, 'Бесплатная доставка');
      await tester.scrollUntilVisible(
        freeChipFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(freeChipFinder, findsOneWidget);
      expect(
        find.widgetWithText(ChoiceChip, 'Через курьера (за счёт клиента)'),
        findsOneWidget,
      );
      expect(find.text('Своя доставка'), findsNothing);
      expect(find.text('Нет доставки'), findsNothing);

      // Tap to select, tap again to deselect back to none
      expect(tester.widget<ChoiceChip>(freeChipFinder).selected, isFalse);
      await tester.tap(freeChipFinder);
      await tester.pump();
      expect(tester.widget<ChoiceChip>(freeChipFinder).selected, isTrue);
      await tester.tap(freeChipFinder);
      await tester.pump();
      expect(tester.widget<ChoiceChip>(freeChipFinder).selected, isFalse);
    });

    testWidgets(
        'DirectoryListScreen for hotSprings shows merged tab and matches legacy items',
        (tester) async {
      final now = DateTime(2026, 12, 20);
      final items = [
        DirectoryItemModel(
          id: 'hs_1',
          section: DirectorySection.hotSprings,
          subCategory: 'Горячие источники',
          title: 'Источник «Арасан»',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u1',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'hs_2',
          section: DirectorySection.hotSprings,
          subCategory: 'Базы отдыха',
          title: 'База «Мираж»',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u2',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'hs_3',
          section: DirectorySection.hotSprings,
          subCategory: 'Другое',
          title: 'Юрточный городок',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u3',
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
              section: DirectorySection.hotSprings,
              initialCity: 'Чунджа',
              initialItems: items,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final mergedTab = find.text('Горячие источники и базы отдыха');
      final otherTab = find.text('Другое');
      expect(mergedTab, findsOneWidget);

      await tester.tap(mergedTab);
      await tester.pumpAndSettle();
      expect(find.text('Источник «Арасан»'), findsOneWidget);
      expect(find.text('База «Мираж»'), findsOneWidget);
      expect(find.text('Юрточный городок'), findsNothing);

      await tester.scrollUntilVisible(
        otherTab,
        150,
        scrollable: find
            .ancestor(of: mergedTab, matching: find.byType(Scrollable))
            .first,
      );
      await tester.pumpAndSettle();
      expect(otherTab, findsOneWidget);
      await tester.tap(otherTab);
      await tester.pumpAndSettle();
      expect(find.text('Юрточный городок'), findsOneWidget);
      expect(find.text('Источник «Арасан»'), findsNothing);
    });

    testWidgets(
        'DirectorySubmitScreen for masters shows 3 groups with Бытовая техника and Телефоны и ПК',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: const MaterialApp(
            home: DirectorySubmitScreen(
              initialSection: DirectorySection.masters,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Авто'), findsOneWidget);
      expect(find.text('Техника'), findsOneWidget);
      expect(find.text('Дом и услуги'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Бытовая техника'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Телефоны и ПК'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Холодильники'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Стиральные машины'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Кондиционеры'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Ремонт телефонов и ПК'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Шиномонтаж'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Автомойка'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Мебельщик'), findsNothing);
    });

    testWidgets(
        'DirectoryListScreen for masters groups filters into 3 blocks and supports smart appliance search',
        (tester) async {
      final now = DateTime(2026, 12, 20);
      final items = [
        DirectoryItemModel(
          id: 'm_auto',
          section: DirectorySection.masters,
          subCategory: 'СТО и авто',
          title: 'СТО «Тулпар»',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u1',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'm_fridge',
          section: DirectorySection.masters,
          subCategory: 'Бытовая техника',
          title: 'Мастер Рустам',
          description: 'Ремонт холодильников и морозильников на дому',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u2',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'm_washer_ac',
          section: DirectorySection.masters,
          subCategory: 'Бытовая техника',
          title: 'Сервис «Комфорт»',
          description: 'Чиним стиральные машины и заправка сплит-систем, кондиционеров',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u3',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'm_legacy_fridge',
          section: DirectorySection.masters,
          subCategory: 'Холодильники',
          title: 'Айс Мастер',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u4',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'm_electric',
          section: DirectorySection.masters,
          subCategory: 'Электрик',
          title: 'Электрик Бауыржан',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u5',
          createdAt: now,
          updatedAt: now,
        ),
      ];

      await tester.binding.setSurfaceSize(const Size(390, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: MaterialApp(
            home: DirectoryListScreen(
              section: DirectorySection.masters,
              initialCity: 'Чунджа',
              initialItems: items,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 3 group tabs visible
      expect(find.text('Авто'), findsOneWidget);
      expect(find.text('Техника'), findsOneWidget);
      expect(find.text('Дом и услуги'), findsOneWidget);

      // Tap Техника -> reveals Бытовая техника and Телефоны и ПК, filters list
      await tester.tap(find.text('Техника'));
      await tester.pumpAndSettle();
      expect(find.text('Бытовая техника'), findsOneWidget);
      expect(find.text('Телефоны и ПК'), findsOneWidget);
      expect(find.text('Мастер Рустам'), findsOneWidget);
      expect(find.text('Сервис «Комфорт»'), findsOneWidget);
      expect(find.text('Айс Мастер'), findsOneWidget);
      expect(find.text('СТО «Тулпар»'), findsNothing);
      expect(find.text('Электрик Бауыржан'), findsNothing);

      // Tap Бытовая техника -> keeps both new & legacy fridge items
      await tester.tap(find.text('Бытовая техника'));
      await tester.pumpAndSettle();
      expect(find.text('Мастер Рустам'), findsOneWidget);
      expect(find.text('Айс Мастер'), findsOneWidget);

      // Smart search: холодильник
      final searchField = find.byType(TextField).first;
      await tester.enterText(searchField, 'холодильник');
      await tester.pumpAndSettle();
      expect(find.text('Мастер Рустам'), findsOneWidget);
      expect(find.text('Айс Мастер'), findsOneWidget);
      expect(find.text('Сервис «Комфорт»'), findsNothing);

      // Smart search: стиралка
      await tester.enterText(searchField, 'стиралка');
      await tester.pumpAndSettle();
      expect(find.text('Сервис «Комфорт»'), findsOneWidget);
      expect(find.text('Мастер Рустам'), findsNothing);

      // Smart search: кондиционер
      await tester.enterText(searchField, 'кондиционер');
      await tester.pumpAndSettle();
      expect(find.text('Сервис «Комфорт»'), findsOneWidget);
      expect(find.text('Мастер Рустам'), findsNothing);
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
        deliveryType: 'courier',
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
      final moderationText = tester.widget<Text>(
        find.text('Все организации и мастера проходят проверку администратора'),
      );
      expect(moderationText.maxLines, isNull);
      expect(moderationText.overflow, isNull);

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

      // Verify tab order: Меню -> Отзывы (10) -> О заведении
      final tabLabels = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(TabBar),
              matching: find.byType(Text),
            ),
          )
          .map((t) => t.data)
          .toList();
      expect(tabLabels, const ['Меню', 'Отзывы (10)', 'О заведении']);

      // Open Dish Detail Sheet on 320px width + 1.10x font scale
      await tester.drag(find.byType(NestedScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Гуйру лагман'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'Overflow on Dish Detail Sheet');
      Navigator.of(tester.element(find.text('Описание блюда'))).pop();
      await tester.pumpAndSettle();

      // Tap "О заведении" tab and verify structured contact rows without overflow
      await tester.tap(find.text('О заведении'));
      await tester.pumpAndSettle();
      expect(find.text('Телефон'), findsOneWidget);
      expect(find.text('+7 (707) 123-45-67'), findsWidgets);
      expect(find.text('Режим работы'), findsOneWidget);
      expect(find.text('Адрес'), findsOneWidget);
      expect(tester.takeException(), isNull,
          reason: 'Overflow on О заведении tab');

      await tester.pumpWidget(
        wrapScaled(
          DirectoryListScreen(
            section: DirectorySection.masters,
            initialCity: 'Чунджа',
            initialItems: [
              cafe.copyWith(
                id: 'm_stress',
                section: DirectorySection.masters,
                subCategory: 'Бытовая техника',
                title: 'Мастер «Техника»',
                description: 'Ремонт холодильников, стиральных машин и кондиционеров',
              ),
            ],
          ),
          config,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Техника'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'Overflow on masters grouped DirectoryListScreen');

      await tester.pumpWidget(
        wrapScaled(const DirectorySubmitScreen(), config),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'Overflow on DirectorySubmitScreen');
    });

    testWidgets(
        'ProductCard renders Новое badge, blue price, title, and location pin cleanly at 320px with 1.10x font',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage('Русский');

      final ad = AdModel(
        id: 'ad_card_test',
        title: 'Микровелвет чушак премиум',
        description: 'Новое поступление',
        price: 10000,
        category: 'Дом и сад',
        images: const [],
        userId: 'u1',
        userName: 'Продавец',
        userEmail: 'seller@example.com',
        timestamp: DateTime.now(),
        location: 'Чунджа',
      );

      const double cellWidth = (320 - 24 - 10) / 2;
      const double mainAxisExtent = cellWidth * 0.80 + 92;

      await tester.pumpWidget(
        wrapScaled(
          Scaffold(
            body: SizedBox(
              width: cellWidth,
              height: mainAxisExtent,
              child: ProductCard(
                ad: ad,
                isFavorite: false,
                onTap: () {},
                onToggleFavorite: () {},
              ),
            ),
          ),
          config,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Новое'), findsOneWidget);
      final priceFinder = find.textContaining(RegExp(r'10[\s\u00A0]000 ₸'));
      expect(priceFinder, findsOneWidget);
      expect(find.text('Микровелвет чушак премиум'), findsOneWidget);
      expect(find.byIcon(Icons.location_on_rounded), findsOneWidget);
      expect(find.textContaining('Чунджа'), findsOneWidget);
      final priceWidget = tester.widget<Text>(priceFinder);
      expect(priceWidget.style?.color, const Color(0xFF2563EB));
      expect(tester.takeException(), isNull,
          reason: 'Overflow on ProductCard at 320px + 1.10x font');
    });

    testWidgets(
        'DirectorySubmitScreen uses Добавить контакт title with admin badge and enforces 100/2000 limits',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage('Русский');

      // 1) User mode: title is 'Добавить контакт', no 'Админ' badge
      await tester.pumpWidget(
        wrapScaled(const DirectorySubmitScreen(), config),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Добавить контакт'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Админ'),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull,
          reason: 'Overflow on user DirectorySubmitScreen at 320px + 1.10x');

      // 2) Admin mode at 320px + 1.10x font: 'Добавить контакт' + 'Админ' badge, no overflow
      await tester.pumpWidget(
        wrapScaled(
          const DirectorySubmitScreen(
            initialSection: DirectorySection.cafe,
            isAdminMode: true,
          ),
          config,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Добавить контакт'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Админ'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull,
          reason: 'Overflow on admin DirectorySubmitScreen at 320px + 1.10x');

      // 3) Check title field maxLength == 100
      final titleFormFinder = find.widgetWithText(TextFormField, 'Название *');
      await tester.scrollUntilVisible(
        titleFormFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final titleField = tester.widget<TextField>(
        find.descendant(
          of: titleFormFinder,
          matching: find.byType(TextField),
        ),
      );
      expect(titleField.maxLength, 100);

      // 4) Expand optional section and check description field maxLength == 2000
      final optionalFinder =
          find.text('Дополнительно (график, соцсети, 2GIS)');
      await tester.scrollUntilVisible(
        optionalFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(optionalFinder);
      await tester.pumpAndSettle();

      final descFinder = find.widgetWithText(TextFormField, 'Описание');
      await tester.scrollUntilVisible(
        descFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final descField = tester.widget<TextField>(
        find.descendant(
          of: descFinder,
          matching: find.byType(TextField),
        ),
      );
      expect(descField.maxLength, 2000);

      // 5) Check dish editor sheet name maxLength == 100 and description maxLength == 2000
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpAndSettle();
      final addDishBtn = find.text('Добавить блюдо');
      await tester.scrollUntilVisible(
        addDishBtn,
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(addDishBtn);
      await tester.pumpAndSettle();

      final dishNameField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Название блюда *'),
      );
      final dishDescField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Описание блюда (состав, вес)'),
      );
      expect(dishNameField.maxLength, 100);
      expect(dishDescField.maxLength, 2000);
    });
  });
}
