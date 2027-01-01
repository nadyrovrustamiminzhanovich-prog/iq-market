import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/directory_draft_service.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_global_search_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_list_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_dish_editor_sheet.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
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

  setUp(() async {
    await DirectoryDraftService.clear();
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
          'Фастфуд',
          'Домашняя еда / Полуфабрикаты',
          'Торты и выпечка',
          'Банкетный зал',
          'Мясная лавка / Халяль',
          'Другое',
        ],
      );
      expect(
        DirectorySection.cafe.subCategories.contains('Самса и тандыр'),
        isFalse,
      );
      expect(
        DirectorySection.cafe.subCategories.contains('Суши и пицца'),
        isFalse,
      );
      expect(
        DirectorySection.cafe.subCategories.contains('Донер и фастфуд'),
        isFalse,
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
          'Оптика',
          'Ветеринария',
          'Массаж',
          'Другое',
        ],
      );
      expect(DirectorySection.medicine.subCategories.contains('Медсестра / Капельницы'), isFalse);
      expect(DirectorySection.cafe.presetTags, isEmpty);
      expect(DirectorySection.medicine.presetTags, isEmpty);
      expect(DirectorySection.autoServices.presetTags, isEmpty);
      expect(DirectorySection.masters.presetTags, isEmpty);
      expect(DirectorySection.emergency.presetTags, isEmpty);
      expect(DirectorySection.hotSprings.presetTags.contains('Коттеджи'), isFalse);
      expect(DirectorySection.hotSprings.presetTags.contains('Баня / Сауна'), isFalse);

      // Schedule formatting & roundtrip
      expect(
        DirectoryScheduleHelpers.formatSchedule(
          {1, 2, 3, 4, 5, 6, 7},
          const TimeOfDay(hour: 9, minute: 0),
          const TimeOfDay(hour: 22, minute: 0),
        ),
        'Ежедневно, 09:00 – 22:00',
      );
      expect(
        DirectoryScheduleHelpers.formatSchedule(
          {1, 2, 3, 4, 5},
          const TimeOfDay(hour: 9, minute: 0),
          const TimeOfDay(hour: 18, minute: 0),
        ),
        'Пн–Пт, 09:00 – 18:00',
      );
      final parsedMonFri =
          DirectoryScheduleHelpers.parseSchedule('Пн–Пт, 09:00 – 18:00');
      expect(parsedMonFri.days, {1, 2, 3, 4, 5});
      expect(parsedMonFri.open, const TimeOfDay(hour: 9, minute: 0));
      expect(parsedMonFri.close, const TimeOfDay(hour: 18, minute: 0));
      final parsedCustom =
          DirectoryScheduleHelpers.parseSchedule('Пн, Ср, Пт, 10:00 – 19:00');
      expect(parsedCustom.days, {1, 3, 5});
      expect(parsedCustom.open, const TimeOfDay(hour: 10, minute: 0));
      expect(parsedCustom.close, const TimeOfDay(hour: 19, minute: 0));
      expect(parsedCustom.breakStart, isNull);
      expect(parsedCustom.breakEnd, isNull);

      // Schedule formatting & roundtrip with break
      final formattedWithBreak = DirectoryScheduleHelpers.formatSchedule(
        {1, 2, 3, 4, 5},
        const TimeOfDay(hour: 9, minute: 0),
        const TimeOfDay(hour: 18, minute: 0),
        breakStart: const TimeOfDay(hour: 13, minute: 0),
        breakEnd: const TimeOfDay(hour: 14, minute: 0),
      );
      expect(formattedWithBreak, 'Пн–Пт, 09:00 – 18:00, перерыв 13:00 – 14:00');

      final parsedWithBreak =
          DirectoryScheduleHelpers.parseSchedule(formattedWithBreak);
      expect(parsedWithBreak.days, {1, 2, 3, 4, 5});
      expect(parsedWithBreak.open, const TimeOfDay(hour: 9, minute: 0));
      expect(parsedWithBreak.close, const TimeOfDay(hour: 18, minute: 0));
      expect(parsedWithBreak.breakStart, const TimeOfDay(hour: 13, minute: 0));
      expect(parsedWithBreak.breakEnd, const TimeOfDay(hour: 14, minute: 0));

      // Equal break start & end is ignored in formatSchedule
      expect(
        DirectoryScheduleHelpers.formatSchedule(
          {1, 2, 3, 4, 5},
          const TimeOfDay(hour: 9, minute: 0),
          const TimeOfDay(hour: 18, minute: 0),
          breakStart: const TimeOfDay(hour: 13, minute: 0),
          breakEnd: const TimeOfDay(hour: 13, minute: 0),
        ),
        'Пн–Пт, 09:00 – 18:00',
      );

      // Alternate break wording variants
      final parsedObed = DirectoryScheduleHelpers.parseSchedule(
        'Пн–Сб, 09:00 – 19:00, обед 13:00-14:00',
      );
      expect(parsedObed.days, {1, 2, 3, 4, 5, 6});
      expect(parsedObed.open, const TimeOfDay(hour: 9, minute: 0));
      expect(parsedObed.close, const TimeOfDay(hour: 19, minute: 0));
      expect(parsedObed.breakStart, const TimeOfDay(hour: 13, minute: 0));
      expect(parsedObed.breakEnd, const TimeOfDay(hour: 14, minute: 0));

      final parsedFromTo = DirectoryScheduleHelpers.parseSchedule(
        'Ежедневно, 08:00 – 20:00, перерыв с 13:00 до 14:00',
      );
      expect(parsedFromTo.days, {1, 2, 3, 4, 5, 6, 7});
      expect(parsedFromTo.open, const TimeOfDay(hour: 8, minute: 0));
      expect(parsedFromTo.close, const TimeOfDay(hour: 20, minute: 0));
      expect(parsedFromTo.breakStart, const TimeOfDay(hour: 13, minute: 0));
      expect(parsedFromTo.breakEnd, const TimeOfDay(hour: 14, minute: 0));
    });

    test('AutoServices and Masters subcategories are separated with 2 groups in Masters and 5 payment methods', () {
      expect(
        DirectorySection.autoServices.subCategories,
        const [
          'Все',
          'СТО',
          'Автозапчасти',
          'Автоэлектрик',
          'Автострахование',
          'Эвакуатор',
          'Другое',
        ],
      );
      expect(
        DirectorySection.emergency.subCategories,
        const [
          'Все',
          'Больница / Регистратура',
          'Казпочта',
          'Акимат',
          'ЦОН',
          'Газ',
          'Водоканал',
          'ГЭС / Свет',
          'Интернет',
          'Ассенизатор / Откачка',
          'Стирка ковров',
          'Отопление и котлы',
          'Строительство и ремонт',
          'Другое',
        ],
      );
      final allChips = <String>{
        for (final sec in DirectorySection.values) ...sec.subCategories,
        for (final sec in DirectorySection.values) ...sec.presetTags,
        ...DirectoryDishEditorSheet.defaultCategories,
        ...DirectoryDishEditorSheet.hotSpringsCategories,
        ...DirectoryDishEditorSheet.hotelsCategories,
        ...DirectoryDishEditorSheet.flowersCategories,
        ...DirectoryDishEditorSheet.medicineCategories,
        ...DirectoryDishEditorSheet.autoServicesCategories,
        ...DirectoryDishEditorSheet.mastersCategories,
        ...DirectoryDishEditorSheet.emergencyCategories,
      };
      for (final chip in allChips) {
        expect(
          TranslationService.translateDirectorySubCategory(chip, 'Қазақша')
              .isNotEmpty,
          isTrue,
          reason: 'Empty KZ translation for $chip',
        );
        expect(
          TranslationService.translateDirectorySubCategory(chip, 'Уйғурчә')
              .isNotEmpty,
          isTrue,
          reason: 'Empty UG translation for $chip',
        );
      }
      expect(
        DirectorySection.flowers.subCategories,
        const [
          'Все',
          'Букеты',
          'Цветочный магазин',
          'Комнатные растения',
          'Шары и подарки',
          'Свадебная флористика',
          'Оформление праздников',
          'Другое',
        ],
      );
      expect(
        DirectorySection.flowers.presetTags.contains('Доставка за 1 час'),
        isTrue,
      );
      expect(
        DirectoryItemModel(
          id: 'fl_test',
          section: DirectorySection.flowers,
          subCategory: 'Букеты',
          title: 'Цветочный рай',
          description: '',
          city: 'Чунджа',
          phone: '+7 700 111 22 33',
          deliveryType: 'free',
          status: 'approved',
          authorId: 'u1',
          createdAt: DateTime(2026, 12, 31),
          updatedAt: DateTime(2026, 12, 31),
        ).hasDelivery,
        isTrue,
      );
      expect(
        DirectoryItemModel(
          id: 'fl_test_courier',
          section: DirectorySection.flowers,
          subCategory: 'Букеты',
          title: 'Цветочный рай',
          description: '',
          city: 'Чунджа',
          phone: '+7 700 111 22 33',
          deliveryType: 'courier',
          status: 'approved',
          authorId: 'u1',
          createdAt: DateTime(2026, 12, 31),
          updatedAt: DateTime(2026, 12, 31),
        ).hasDelivery,
        isTrue,
      );
      expect(
        DirectorySection.masters.subCategories,
        const [
          'Все',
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
          const ['tech', 'home']);
      expect(DirectorySectionX.mastersGroups[0].subCategories,
          const ['Бытовая техника', 'Телефоны и ПК']);
      expect(
        DirectoryItemModel.standardPaymentMethods,
        const [
          'Наличные',
          'Kaspi QR',
          'Freedom Bank',
          'Народный банк',
          'Банковская карта',
        ],
      );

      final legacyAuto = DirectoryItemModel.fromMap(
        {
          'section': 'masters',
          'subCategory': 'СТО и авто',
          'title': 'СТО «Тулпар»',
          'city': 'Чунджа',
          'authorId': 'u1',
        },
        'legacy_auto_1',
      );
      expect(legacyAuto.section, DirectorySection.autoServices);

      final medWithCourier = DirectoryItemModel.fromMap(
        {
          'section': 'medicine',
          'subCategory': 'Аптека',
          'title': 'Аптека «Шипа»',
          'city': 'Чунджа',
          'deliveryType': 'courier',
          'authorId': 'u2',
        },
        'med_delivery_1',
      );
      expect(medWithCourier.hasDelivery, isFalse);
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
      expect(find.text('Добавить'), findsNothing);
      expect(find.text('Еда'), findsOneWidget);
      expect(find.text('Медицина'), findsOneWidget);
      expect(find.textContaining('Авто'), findsOneWidget);
      expect(find.textContaining('Мастера'), findsOneWidget);
      expect(find.textContaining('Базы'), findsOneWidget);
      expect(find.text('Справочник'), findsOneWidget);
      expect(find.text('Горячие источники, цены и бронь'), findsNothing);

      await tester.tap(find.text('Медицина'));
      expect(tappedSection, DirectorySection.medicine);

      await tester.tap(find.text('Полезное рядом'));
      await tester.pumpAndSettle();
      expect(find.text('Базы отдыха'), findsOneWidget);
      expect(find.text('Автоуслуги'), findsOneWidget);
      expect(find.text('Добавить'), findsOneWidget);

      await tester.tap(find.text('Добавить'));
      await tester.pumpAndSettle();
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

      final chipList = find.byType(ListView).first;
      expect(find.text('Аптека «Шипа»'), findsOneWidget);
      expect(find.text('Медцентр «Денсаулық»'), findsOneWidget);
      expect(find.descendant(of: chipList, matching: find.text('Аптека 24/7')), findsNothing);
      expect(find.descendant(of: chipList, matching: find.text('УЗИ и анализы')), findsNothing);
      expect(find.descendant(of: chipList, matching: find.text('Анализы / Лаборатория')), findsNothing);
      expect(find.descendant(of: chipList, matching: find.text('Массаж / Массажист')), findsNothing);

      final pharmacyTab = find.descendant(of: chipList, matching: find.text('Аптека'));
      await tester.tap(pharmacyTab);
      await tester.pumpAndSettle();
      expect(find.text('Аптека «Шипа»'), findsOneWidget);
      expect(find.text('Медцентр «Денсаулық»'), findsNothing);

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
        'DirectorySubmitScreen hides delivery in Medicine and shows 5 payment methods',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1400));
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

      // Delivery is completely removed from Medicine (including Аптека)
      expect(find.text('Доставка'), findsNothing);

      await tester.tap(find.text('Аптека'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Стоматология').last);
      await tester.pumpAndSettle();
      expect(find.text('Доставка'), findsNothing);

      await tester.tap(find.text('Стоматология'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Аптека').last);
      await tester.pumpAndSettle();
      expect(find.text('Доставка'), findsNothing);

      // Switch to Tab 1 and expand payment methods: 5 standard options
      await tester.tap(find.text('Дополнительная'));
      await tester.pumpAndSettle();
      expect(find.text('Доставка'), findsNothing);
      await tester.tap(find.text('Способы оплаты'));
      await tester.pumpAndSettle();
      expect(find.text('Наличные'), findsOneWidget);
      expect(find.text('Kaspi QR'), findsOneWidget);
      expect(find.text('Freedom Bank'), findsOneWidget);
      expect(find.text('Народный банк'), findsOneWidget);
      expect(find.text('Карта'), findsOneWidget);
      expect(find.text('Перевод на карту'), findsNothing);
      expect(find.text('+ Свой вариант'), findsNothing);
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
      // Catalog tab displays sticky order bar; Reviews tab hides it
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).bottomNavigationBar,
        isNotNull,
      );
      expect(find.text('Оценить'), findsNothing);
      await tester.tap(find.text('Отзывы (2)'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).bottomNavigationBar,
        isNull,
      );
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
      expect(find.text('Ул. абая 10 • Чунджа'), findsOneWidget);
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
          find.widgetWithText(TextFormField, '(___) ___-__-__');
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
      expect(DirectoryDishEditorSheet.defaultCategories.last, 'Другое');
      expect(DirectoryDishEditorSheet.hotSpringsCategories.last, 'Другое');

      await tester.enterText(
        find.widgetWithText(TextField, 'Описание блюда (необязательно)'),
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
      final addedDishRow = find.text('Плов по-домашнему • 1 800 ₸');
      await tester.ensureVisible(addedDishRow);
      await tester.pumpAndSettle();
      await tester.tap(addedDishRow);
      await tester.pumpAndSettle();
      expect(find.text('Редактировать блюдо'), findsOneWidget);
      expect(
        find.text('Баранина, лазерный рис, морковь, 450 г'),
        findsOneWidget,
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Описание блюда (необязательно)'),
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
        'DirectorySubmitScreen shows delivery switch with free/courier checkboxes without own or none',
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

      await tester.tap(find.text('Дополнительная'));
      await tester.pumpAndSettle();

      final freeOptFinder = find.byKey(const ValueKey('delivery_opt_free'));
      await tester.scrollUntilVisible(
        freeOptFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(freeOptFinder, findsOneWidget);
      expect(
        find.byKey(const ValueKey('delivery_opt_courier')),
        findsOneWidget,
      );
      expect(find.text('Бесплатная доставка'), findsOneWidget);
      expect(find.text('Через курьера (за счёт клиента)'), findsOneWidget);
      expect(find.text('Своя доставка'), findsNothing);
      expect(find.text('Нет доставки'), findsNothing);

      final switchFinder = find.byType(Switch).first;
      // Initially off; tapping free option enables switch & selects free
      expect(tester.widget<Switch>(switchFinder).value, isFalse);
      await tester.tap(freeOptFinder);
      await tester.pump();
      expect(tester.widget<Switch>(switchFinder).value, isTrue);
      // Tap again to deselect back to none
      await tester.tap(freeOptFinder);
      await tester.pump();
      expect(tester.widget<Switch>(switchFinder).value, isFalse);
    });

    testWidgets(
        'DirectoryListScreen for cafe shows Фастфуд and matches legacy fast food items',
        (tester) async {
      final now = DateTime(2026, 12, 20);
      final items = [
        DirectoryItemModel(
          id: 'ff_1',
          section: DirectorySection.cafe,
          subCategory: 'Самса и тандыр',
          title: 'Тандыр у дома',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u1',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'ff_2',
          section: DirectorySection.cafe,
          subCategory: 'Суши и пицца',
          title: 'Пицца Микс',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u2',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'ff_3',
          section: DirectorySection.cafe,
          subCategory: 'Донер и фастфуд',
          title: 'Донер Хаус',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u3',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'ff_4',
          section: DirectorySection.cafe,
          subCategory: 'Столовая',
          title: 'Столовая Центральная',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u4',
          createdAt: now,
          updatedAt: now,
        ),
      ];

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppConfigProvider(useFirebase: false),
          child: MaterialApp(
            home: DirectoryListScreen(
              section: DirectorySection.cafe,
              initialCity: 'Чунджа',
              initialItems: items,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chipList = find.byType(ListView).first;
      final fastFoodChip = find.descendant(of: chipList, matching: find.text('Фастфуд'));
      expect(fastFoodChip, findsOneWidget);
      expect(find.descendant(of: chipList, matching: find.text('Самса и тандыр')), findsNothing);
      expect(find.descendant(of: chipList, matching: find.text('Суши и пицца')), findsNothing);
      expect(find.descendant(of: chipList, matching: find.text('Донер и фастфуд')), findsNothing);

      await tester.tap(fastFoodChip);
      await tester.pumpAndSettle();

      expect(find.text('Тандыр у дома'), findsOneWidget);
      expect(find.text('Пицца Микс'), findsOneWidget);
      expect(find.text('Донер Хаус'), findsOneWidget);
      expect(find.text('Столовая Центральная'), findsNothing);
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
        'DirectorySubmitScreen for masters shows 2 groups without Авто',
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

      await tester.tap(find.text('Бытовая техника'));
      await tester.pumpAndSettle();

      expect(find.text('Авто'), findsNothing);
      expect(find.text('Техника'), findsOneWidget);
      expect(find.text('Дом и услуги'), findsOneWidget);
      expect(find.text('Бытовая техника'), findsWidgets);
      expect(find.text('Телефоны и ПК'), findsOneWidget);
      expect(find.text('СТО и авто'), findsNothing);
      expect(find.text('Холодильники'), findsNothing);
      expect(find.text('Стиральные машины'), findsNothing);
      expect(find.text('Кондиционеры'), findsNothing);
      expect(find.text('Ремонт телефонов и ПК'), findsNothing);
      expect(find.text('Шиномонтаж'), findsNothing);
      expect(find.text('Автомойка'), findsNothing);
      expect(find.text('Мебельщик'), findsNothing);
    });

    testWidgets(
        'DirectoryListScreen for masters groups filters into 2 blocks and supports smart appliance search',
        (tester) async {
      final now = DateTime(2026, 12, 20);
      final items = [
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

      // 2 group tabs visible (Авто moved to separate section)
      expect(find.text('Авто'), findsNothing);
      expect(find.text('Техника'), findsOneWidget);
      expect(find.text('Дом и услуги'), findsOneWidget);

      // Tap Техника -> reveals Бытовая техника and Телефоны и ПК, filters list
      await tester.tap(find.text('Техника'));
      await tester.pumpAndSettle();
      expect(find.text('Бытовая техника'), findsWidgets);
      expect(find.text('Телефоны и ПК'), findsWidgets);
      expect(find.text('Мастер Рустам'), findsOneWidget);
      expect(find.text('Сервис «Комфорт»'), findsOneWidget);
      expect(find.text('Айс Мастер'), findsOneWidget);
      expect(find.text('СТО «Тулпар»'), findsNothing);
      expect(find.text('Электрик Бауыржан'), findsNothing);

      // Tap Бытовая техника -> keeps both new & legacy fridge items
      await tester.tap(find.text('Бытовая техника').first);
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
            description: 'гуйру лагман',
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
      // Button order matches new card mockup: wide Позвонить -> WhatsApp icon -> 2GIS icon
      expect(
        tester.getTopLeft(find.text('Позвонить')).dx,
        lessThan(tester.getTopLeft(find.byTooltip('WhatsApp')).dx),
      );
      expect(find.text('Проверено администратором'), findsNothing);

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
      expect(find.text('Описание блюда'), findsNothing);
      Navigator.of(tester.element(find.text('Горячее'))).pop();
      await tester.pumpAndSettle();

      // Tap "О заведении" tab and verify structured contact rows without overflow
      await tester.tap(find.text('О заведении'));
      await tester.pumpAndSettle();
      expect(find.text('Телефон'), findsOneWidget);
      expect(find.text('+7 (707) 123-45-67'), findsWidgets);
      expect(find.text('График'), findsOneWidget);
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
      expect(priceWidget.style?.color, const Color(0xFF2864E8));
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

      // 1) User mode: title is 'Добавить организацию', no 'Админ' badge
      await tester.pumpWidget(
        wrapScaled(const DirectorySubmitScreen(), config),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Добавить организацию'),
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

      // 2) Admin mode at 320px + 1.10x font: 'Добавить организацию' + 'Админ' badge, no overflow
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
          matching: find.text('Добавить организацию'),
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

      // 3) Check default city and title field maxLength == 100
      final titleFormFinder = find.widgetWithText(TextFormField, 'Введите название');
      await tester.scrollUntilVisible(
        titleFormFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Чунджа'), findsOneWidget);
      expect(find.textContaining('Населённый пункт'), findsNothing);
      final titleField = tester.widget<TextField>(
        find.descendant(
          of: titleFormFinder,
          matching: find.byType(TextField),
        ),
      );
      expect(titleField.maxLength, 100);

      // 4) Switch to Tab 1: expand schedule card, verify fields & desc maxLength == 2000
      await tester.tap(find.text('Дополнительная'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('График работы'));
      await tester.pumpAndSettle();

      expect(find.text('24/7'), findsOneWidget);
      expect(find.text('Открытие'), findsOneWidget);
      expect(find.text('Закрытие'), findsOneWidget);
      expect(find.text('Другие особенности'), findsNothing);

      final descFormFinder = find.widgetWithText(
        TextFormField,
        'Например: уйгурская и европейская кухня, халяль, уютный зал',
      );
      await tester.scrollUntilVisible(
        descFormFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final descField = tester.widget<TextField>(
        find.descendant(
          of: descFormFinder,
          matching: find.byType(TextField),
        ),
      );
      expect(descField.maxLength, 2000);

      // 5) Switch back to Tab 0: check cover photos limit label and dish editor sheet name/desc limits
      await tester.tap(find.text('Основная информация'));
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpAndSettle();
      final photosLabelFinder = find.text('Фотографии (до 3 шт.)');
      await tester.scrollUntilVisible(
        photosLabelFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(photosLabelFinder, findsOneWidget);

      final addDishBtn = find.text('Добавить блюдо');
      await tester.scrollUntilVisible(
        addDishBtn,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(addDishBtn);
      await tester.pumpAndSettle();

      final dishNameField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Название блюда *'),
      );
      final dishDescField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Описание блюда (необязательно)'),
      );
      expect(dishNameField.maxLength, 100);
      expect(dishDescField.maxLength, 2000);
    });
  });

  group('Directory upgrades: schedule status, reviews, gallery, global search',
      () {
    test('evaluateOpenStatus handles open, closed, weekday, overnight, 24/7',
        () {
      // Понедельник 2026-12-21
      final openTime = DateTime(2026, 12, 21, 14, 30);
      final closedTime = DateTime(2026, 12, 21, 23, 0);
      final sundayNoon = DateTime(2026, 12, 20, 12, 0);

      final stOpen = DirectoryScheduleHelpers.evaluateOpenStatus(
        'Ежедневно, 09:00 – 22:00',
        now: openTime,
      );
      expect(stOpen.isOpen, true);
      expect(stOpen.is24Hours, false);

      final stClosed = DirectoryScheduleHelpers.evaluateOpenStatus(
        'Ежедневно, 09:00 – 22:00',
        now: closedTime,
      );
      expect(stClosed.isOpen, false);
      expect(stClosed.is24Hours, false);

      final stSunday = DirectoryScheduleHelpers.evaluateOpenStatus(
        'Пн–Пт, 09:00 – 18:00',
        now: sundayNoon,
      );
      expect(stSunday.isOpen, false);

      final stNightOpen = DirectoryScheduleHelpers.evaluateOpenStatus(
        'Ежедневно, 18:00 – 03:00',
        now: DateTime(2026, 12, 21, 1, 30),
      );
      expect(stNightOpen.isOpen, true);

      final stNightClosed = DirectoryScheduleHelpers.evaluateOpenStatus(
        'Ежедневно, 18:00 – 03:00',
        now: DateTime(2026, 12, 21, 10, 0),
      );
      expect(stNightClosed.isOpen, false);

      final stMidnightEnd = DirectoryScheduleHelpers.evaluateOpenStatus(
        'Ежедневно, 09:00 – 00:00',
        now: DateTime(2026, 12, 21, 23, 30),
      );
      expect(stMidnightEnd.isOpen, true);

      final st24 = DirectoryScheduleHelpers.evaluateOpenStatus(
        '',
        is24Hours: true,
        now: closedTime,
      );
      expect(st24.isOpen, true);
      expect(st24.is24Hours, true);

      final stEmpty = DirectoryScheduleHelpers.evaluateOpenStatus(
        '',
        now: openTime,
      );
      expect(stEmpty.isOpen, isNull);
      expect(stEmpty.is24Hours, false);
      expect(stEmpty.isOnBreak, false);

      // Break handling
      const schedWithBreak = 'Пн–Пт, 09:00 – 18:00, перерыв 13:00 – 14:00';
      final stBeforeBreak = DirectoryScheduleHelpers.evaluateOpenStatus(
        schedWithBreak,
        now: DateTime(2026, 12, 21, 12, 30),
      );
      expect(stBeforeBreak.isOpen, true);
      expect(stBeforeBreak.isOnBreak, false);

      final stOnBreak = DirectoryScheduleHelpers.evaluateOpenStatus(
        schedWithBreak,
        now: DateTime(2026, 12, 21, 13, 30),
      );
      expect(stOnBreak.isOpen, false);
      expect(stOnBreak.isOnBreak, true);
      expect(stOnBreak.breakStartsAt, '13:00');
      expect(stOnBreak.breakEndsAt, '14:00');
      expect(stOnBreak.opensAt, '14:00');

      final stAfterBreak = DirectoryScheduleHelpers.evaluateOpenStatus(
        schedWithBreak,
        now: DateTime(2026, 12, 21, 14, 0),
      );
      expect(stAfterBreak.isOpen, true);
      expect(stAfterBreak.isOnBreak, false);

      // Day off during break hours must be closed, NOT on break
      final stDayOffBreak = DirectoryScheduleHelpers.evaluateOpenStatus(
        schedWithBreak,
        now: DateTime(2026, 12, 20, 13, 30),
      );
      expect(stDayOffBreak.isOpen, false);
      expect(stDayOffBreak.isOnBreak, false);

      // Overnight shift with midnight-crossing break
      const overnightBreak = 'Ежедневно, 18:00 – 03:00, перерыв 23:30 – 00:30';
      final stOvernightOnBreak = DirectoryScheduleHelpers.evaluateOpenStatus(
        overnightBreak,
        now: DateTime(2026, 12, 21, 0, 15),
      );
      expect(stOvernightOnBreak.isOpen, false);
      expect(stOvernightOnBreak.isOnBreak, true);
      expect(stOvernightOnBreak.breakEndsAt, '00:30');
      expect(stOvernightOnBreak.opensAt, '00:30');

      final stOvernightAfterBreak = DirectoryScheduleHelpers.evaluateOpenStatus(
        overnightBreak,
        now: DateTime(2026, 12, 21, 0, 30),
      );
      expect(stOvernightAfterBreak.isOpen, true);
      expect(stOvernightAfterBreak.isOnBreak, false);
    });

    test('DirectoryReviewModel roundtrip with photos and ownerReply', () {
      final created = DateTime(2026, 12, 19, 15, 0);
      final replied = DateTime(2026, 12, 20, 10, 0);
      final rev = DirectoryReviewModel(
        id: 'r1',
        itemId: 'cafe_1',
        userId: 'u1',
        userName: 'Алия',
        rating: 5,
        comment: 'Очень вкусный лагман!',
        photos: const [
          'https://example.com/1.jpg',
          'https://example.com/2.jpg',
          'https://example.com/3.jpg',
          'https://example.com/4.jpg',
        ],
        ownerReply: 'Спасибо за отзыв, ждём вас снова!',
        ownerReplyAt: replied,
        ownerReplyAuthorName: 'Кафе Восток',
        createdAt: created,
      );
      final map = rev.toMap();
      final decoded = DirectoryReviewModel.fromMap(map, 'r1');
      expect(decoded.photos.length, 3);
      expect(decoded.ownerReply, 'Спасибо за отзыв, ждём вас снова!');
      expect(decoded.ownerReplyAuthorName, 'Кафе Восток');
      expect(decoded.ownerReplyAt, isNotNull);

      // Обратная совместимость со старыми отзывами без photos/ownerReply
      final legacy = DirectoryReviewModel.fromMap(
        {
          'itemId': 'cafe_1',
          'userId': 'u2',
          'userName': 'Марат',
          'rating': 4,
          'comment': 'Хорошо',
        },
        'r2',
      );
      expect(legacy.photos, isEmpty);
      expect(legacy.ownerReply, isEmpty);
      expect(legacy.ownerReplyAt, isNull);
    });

    testWidgets(
        'DirectoryDetailScreen shows closed status, hides unverified badge, shows review date/reply/button',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage('Русский');
      final now = DateTime.now();
      // Выбираем заведомо прошедший 1-минутный интервал, чтобы статус был «Закрыто»
      final closedHour = (now.hour + 2) % 24;
      final openHour = (now.hour + 1) % 24;
      final item = DirectoryItemModel(
        id: 'cafe_closed_test',
        section: DirectorySection.cafe,
        subCategory: 'Кафе',
        title: 'Тестовое кафе',
        description: 'Описание',
        city: 'Чунджа',
        address: 'ул. Абая, 10',
        phone: '+77001112233',
        workingHours:
            'Ежедневно, ${openHour.toString().padLeft(2, '0')}:00 – ${closedHour.toString().padLeft(2, '0')}:00',
        is24Hours: false,
        photos: const [
          'https://example.com/a.jpg',
          'https://example.com/b.jpg',
        ],
        status: 'approved',
        authorId: 'owner_uid',
        isVerified: false,
        ratingAvg: 5.0,
        reviewsCount: 1,
        createdAt: DateTime(2026, 12, 10),
        updatedAt: DateTime(2026, 12, 10),
      );

      final review = DirectoryReviewModel(
        id: 'u9_cafe_closed_test',
        itemId: item.id,
        userId: 'u9',
        userName: 'Айгуль',
        rating: 5,
        comment: 'Уютное место',
        photos: const ['https://example.com/rev1.jpg'],
        ownerReply: 'Благодарим за визит!',
        ownerReplyAt: DateTime(2026, 12, 15),
        ownerReplyAuthorName: 'Тестовое кафе',
        createdAt: DateTime(2026, 12, 14),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppConfigProvider>.value(
          value: config,
          child: MaterialApp(
            home: DirectoryDetailScreen(
              item: item,
              initialReviews: [review],
              currentUserIdOverride: 'owner_uid',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Статус автоматически «Закрыто» и галочка «Проверено» скрыта (isVerified == false)
      expect(find.text('Закрыто'), findsWidgets);
      expect(find.byIcon(Icons.verified_rounded), findsNothing);
      // Индикатор фотогалереи 1/2
      expect(find.text('1/2'), findsOneWidget);

      // Переходим на вкладку «Отзывы (1)»
      await tester.tap(find.text('Отзывы (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Айгуль'), findsOneWidget);
      expect(find.text('14.12.2026'), findsOneWidget);
      expect(find.text('Ответ заведения'), findsOneWidget);
      expect(find.text('Благодарим за визит!'), findsOneWidget);
      expect(find.text('Изменить ответ'), findsOneWidget);
    });

    testWidgets(
        'DirectoryGlobalSearchScreen searches across sections and filters by chip',
        (tester) async {
      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage('Русский');
      final now = DateTime(2026, 12, 15);
      final items = [
        DirectoryItemModel(
          id: 'c1',
          section: DirectorySection.cafe,
          subCategory: 'Кафе',
          title: 'Нармина',
          city: 'Чунджа',
          phone: '+77001111111',
          status: 'approved',
          authorId: 'u1',
          isVerified: true,
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'm1',
          section: DirectorySection.medicine,
          subCategory: 'Аптека',
          title: 'Еврофарма',
          city: 'Чунджа',
          phone: '+77002222222',
          status: 'approved',
          authorId: 'u2',
          isVerified: true,
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 's1',
          section: DirectorySection.masters,
          subCategory: 'Бытовая техника',
          title: 'Мастер Марат',
          description: 'Ремонт холодильников и стиралок',
          city: 'Чунджа',
          phone: '+77003333333',
          status: 'approved',
          authorId: 'u3',
          isVerified: false,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      await tester.pumpWidget(
        ChangeNotifierProvider<AppConfigProvider>.value(
          value: config,
          child: MaterialApp(
            home: DirectoryGlobalSearchScreen(initialItems: items),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Нармина'), findsOneWidget);
      expect(find.text('Еврофарма'), findsOneWidget);
      expect(find.text('Мастер Марат'), findsOneWidget);

      // Умный поиск по слову «холодильник» находит мастера по бытовой технике
      await tester.enterText(find.byType(TextField), 'холодильник');
      await tester.pumpAndSettle();
      expect(find.text('Мастер Марат'), findsOneWidget);
      expect(find.text('Нармина'), findsNothing);
      expect(find.text('Еврофарма'), findsNothing);

      // Сброс поиска и фильтр по чипу «Медицина»
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Медицина').first);
      await tester.pumpAndSettle();
      expect(find.text('Еврофарма'), findsOneWidget);
      expect(find.text('Нармина'), findsNothing);
      expect(find.text('Мастер Марат'), findsNothing);
    });

    testWidgets(
        'DirectorySubmitScreen isolates section fields and opens live Preview',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage('Русский');

      await tester.pumpWidget(
        ChangeNotifierProvider<AppConfigProvider>.value(
          value: config,
          child: const MaterialApp(
            home: DirectorySubmitScreen(
              initialSection: DirectorySection.cafe,
              isAdminMode: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tab 0: enter title & verify menu dish button exists for Cafe
      final titleField = find.widgetWithText(TextFormField, 'Введите название');
      await tester.scrollUntilVisible(
        titleField,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(titleField, 'Кафе Самал');
      await tester.pumpAndSettle();

      final addDishBtn = find.text('Добавить блюдо');
      await tester.scrollUntilVisible(
        addDishBtn,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(addDishBtn, findsOneWidget);

      // Tab 1: verify delivery & cafe description hint
      await tester.tap(find.text('Дополнительная'));
      await tester.pumpAndSettle();

      final freeDelivery = find.text('Бесплатная доставка');
      await tester.scrollUntilVisible(
        freeDelivery,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(freeDelivery, findsOneWidget);

      final cafeHint = find.text(
        'Например: уйгурская и европейская кухня, халяль, уютный зал',
      );
      await tester.scrollUntilVisible(
        cafeHint,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(cafeHint, findsOneWidget);
      expect(
        find.text('Например: лекарства, приём врачей, анализы, консультация'),
        findsNothing,
      );

      // Переходим к кнопке «Предпросмотр»
      final previewBtn = find.text('Предпросмотр');
      await tester.scrollUntilVisible(
        previewBtn,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(previewBtn);
      await tester.pumpAndSettle();
      await tester.tap(previewBtn);
      await tester.pumpAndSettle();

      expect(find.text('Предпросмотр карточки'), findsOneWidget);
      expect(find.text('Так вашу карточку увидят пользователи'), findsOneWidget);
      expect(find.text('Кафе Самал'), findsOneWidget);

      // Возвращаемся кнопкой «Изменить»
      await tester.tap(find.text('Изменить'));
      await tester.pumpAndSettle();
      expect(find.text('Предпросмотр карточки'), findsNothing);

      // Возвращаемся на первую вкладку и переключаемся на «Медицина»
      await tester.tap(find.text('Основная информация'));
      await tester.pumpAndSettle();
      final categorySelector = find.text('Еда');
      await tester.scrollUntilVisible(
        categorySelector,
        -350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(categorySelector);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Медицина').last);
      await tester.pumpAndSettle();

      expect(find.text('Добавить блюдо'), findsNothing);

      await tester.tap(find.text('Дополнительная'));
      await tester.pumpAndSettle();
      expect(find.text('Бесплатная доставка'), findsNothing);
      final medHint = find.text(
        'Например: лекарства, приём врачей, анализы, консультация',
      );
      await tester.scrollUntilVisible(
        medHint,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(medHint, findsOneWidget);
    });

    testWidgets(
        'DirectoryDetailScreen uses mockup layout without verified badge or Проверено pill',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage('Русский');
      final now = DateTime(2026, 12, 20);
      final clinic = DirectoryItemModel(
        id: 'med_dental_mockup',
        section: DirectorySection.medicine,
        subCategory: 'Стоматология',
        title: 'Зубы на заказ',
        description:
            'Современная стоматология с качественным лечением и доступными ценами.',
        city: 'Чунджа',
        address: 'Аль-Фараби, 158',
        phone: '+7 707 111 22 33',
        whatsapp: '+7 707 111 22 33',
        photos: const [
          'https://example.com/p1.jpg',
          'https://example.com/p2.jpg',
          'https://example.com/p3.jpg',
        ],
        status: 'approved',
        authorId: 'u_clinic',
        isVerified: true,
        ratingAvg: 4.9,
        reviewsCount: 12,
        ratingSum: 59,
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
              item: clinic,
              initialReviews: const [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = origOnErr;

      expect(tester.takeException(), isNull,
          reason: 'Overflow on redesigned DirectoryDetailScreen: ${captured.join('\n')}');
      expect(find.byIcon(Icons.verified_rounded), findsNothing);
      expect(find.text('Проверено'), findsNothing);
      expect(find.text('Зубы на заказ'), findsOneWidget);
      expect(find.text('Стоматология'), findsOneWidget);
      expect(find.text('Аль-Фараби, 158 • Чунджа'), findsOneWidget);
      expect(find.text('Информация'), findsOneWidget);
      expect(find.text('Отзывы (12)'), findsOneWidget);
      final callPos = tester.getTopLeft(find.text('Позвонить'));
      final waPos = tester.getTopLeft(find.byTooltip('WhatsApp'));
      final gisPos = tester.getTopLeft(find.byTooltip('2GIS'));
      expect(callPos.dx, lessThan(waPos.dx));
      expect(waPos.dx, lessThan(gisPos.dx));

      await tester.drag(find.byType(NestedScrollView), const Offset(0, -320));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Современная стоматология с качественным лечением и доступными ценами.',
        ),
        findsOneWidget,
      );
    });
  });

  group('DirectoryService offline cache-first', () {
    tearDown(() async {
      DirectoryService.clearMemoryCache();
      await StorageService.remove('cached_directory_items_v1');
      await StorageService.remove('cached_directory_version_v1');
    });

    test(
        'getCachedApprovedItems reads persisted cache synchronously and filters by section/city/status',
        () async {
      final now = DateTime(2027, 1, 1);
      final items = [
        DirectoryItemModel(
          id: 'c1',
          section: DirectorySection.cafe,
          subCategory: 'Кафе',
          title: 'Кафе Чунджа',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u1',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'c2',
          section: DirectorySection.cafe,
          subCategory: 'Кафе',
          title: 'Кафе Все Города',
          city: 'Все',
          status: 'approved',
          authorId: 'u1',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'c3',
          section: DirectorySection.cafe,
          subCategory: 'Кафе',
          title: 'Кафе Алматы',
          city: 'Алматы',
          status: 'approved',
          authorId: 'u1',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'c4',
          section: DirectorySection.cafe,
          subCategory: 'Кафе',
          title: 'Кафе На Модерации',
          city: 'Чунджа',
          status: 'pending',
          authorId: 'u1',
          createdAt: now,
          updatedAt: now,
        ),
        DirectoryItemModel(
          id: 'f1',
          section: DirectorySection.flowers,
          subCategory: 'Букеты',
          title: 'Цветы Чунджа',
          city: 'Чунджа',
          status: 'approved',
          authorId: 'u1',
          createdAt: now,
          updatedAt: now,
        ),
      ];

      await StorageService.setString(
        'cached_directory_items_v1',
        jsonEncode(items.map((e) => e.toJsonMap()).toList()),
      );
      await StorageService.setInt('cached_directory_version_v1', 0);

      // Simulate cold app restart (in-memory cache wiped)
      DirectoryService.clearMemoryCache();

      expect(DirectoryService.hasLocalCache, isTrue);

      final chundjaCafes = DirectoryService.getCachedApprovedItems(
        section: DirectorySection.cafe,
        city: 'Чунджа',
      );
      expect(chundjaCafes.map((e) => e.id).toSet(), {'c1', 'c2'});

      final chundjaAll = DirectoryService.getCachedApprovedItems(
        section: null,
        city: 'Чунджа',
      );
      expect(chundjaAll.map((e) => e.id).toSet(), {'c1', 'c2', 'f1'});

      final flowersOnly = DirectoryService.getCachedApprovedItems(
        section: DirectorySection.flowers,
        city: 'Чунджа',
      );
      expect(flowersOnly.map((e) => e.id).toList(), ['f1']);
    });
  });
}
