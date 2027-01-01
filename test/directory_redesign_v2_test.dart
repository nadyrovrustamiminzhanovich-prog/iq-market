import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_list_screen.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

DirectoryItemModel _uyutCafe() => DirectoryItemModel(
      id: 'dir_uyut_v2',
      section: DirectorySection.cafe,
      subCategory: 'Кафе',
      title: 'Уют',
      description:
          'Уютное кафе восточной и домашней кухни в центре Чунджи. Готовим лагман ручной тяги, сочные шашлыки и плов.',
      city: 'Чунджа',
      address: 'Гагарина 15',
      phone: '+77001112233',
      whatsapp: '+77001112233',
      workingHours: 'Ежедневно, 09:00 – 23:00',
      deliveryType: 'free',
      instagramUrl: '@uyut_chundzha',
      twoGisUrl: 'https://2gis.kz/almaty',
      photos: const [
        'https://example.com/cafe1.jpg',
        'https://example.com/cafe2.jpg',
      ],
      menuItems: const [
        DirectoryMenuItem(
          id: 'dish_lagman',
          name: 'Гуйру лагман',
          category: 'Горячее',
          price: 1800,
          description:
              'Свежая домашняя лапша ручной тяги, сочная обжаренная говядина и фирменный соус.',
        ),
        DirectoryMenuItem(
          id: 'dish_shashlyk',
          name: 'Шашлык из баранины',
          category: 'Горячее',
          price: 2200,
          description: 'Порция с луком',
        ),
      ],
      status: 'approved',
      authorId: 'owner_uyut',
      ratingAvg: 4.8,
      reviewsCount: 32,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 20),
    );

DirectoryItemModel _dentalClinic() => DirectoryItemModel(
      id: 'med_dent_1',
      section: DirectorySection.medicine,
      subCategory: 'Стоматология',
      title: 'Стоматология «Дент»',
      description:
          'Современная стоматологическая клиника в Чундже. Все виды услуг.',
      city: 'Чунджа',
      address: 'ул. Абая, 18',
      phone: '+77024123456',
      whatsapp: '+77024123456',
      workingHours: 'Пн–Сб, 09:00 – 19:00',
      photos: const ['https://example.com/dent1.jpg'],
      menuItems: const [
        DirectoryMenuItem(
          id: 'srv_1',
          name: 'Осмотр и консультация врача',
          category: 'Терапия',
          price: 3000,
          description: 'Первичный приём, составление плана лечения',
        ),
        DirectoryMenuItem(
          id: 'srv_2',
          name: 'Лечение кариеса',
          category: 'Терапия',
          price: 12000,
          description: 'Световая пломба, анестезия',
        ),
      ],
      status: 'approved',
      authorId: 'owner_dent',
      ratingAvg: 4.8,
      reviewsCount: 24,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 20),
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

  testWidgets(
      'DirectoryListScreen medicine shows 24/7 pharmacy pill and medicine search hint',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final now = DateTime(2026, 12, 20);
    final pharmacy = DirectoryItemModel(
      id: 'pharm_1',
      section: DirectorySection.medicine,
      subCategory: 'Аптека',
      title: 'Аптека №1',
      description: 'Аптека · Круглосуточно',
      city: 'Чунджа',
      address: 'ул. Ауэзова, 7',
      phone: '+77001112233',
      whatsapp: '+77001112233',
      is24Hours: true,
      ratingAvg: 4.9,
      reviewsCount: 10,
      status: 'approved',
      authorId: 'u_ph',
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: DirectoryListScreen(
            section: DirectorySection.medicine,
            initialItems: [pharmacy],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Поиск аптек, клиник, врачей...'), findsOneWidget);
    expect(find.text('Аптека №1'), findsOneWidget);
    expect(find.text('Открыто'), findsOneWidget);
    expect(find.text('24/7'), findsOneWidget);
    expect(find.text('4.9'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'DirectoryDetailScreen Menu, Dish Detail Sheet, and About tabs match redesign with zero overflow',
      (tester) async {
    for (final size in const [Size(320, 640), Size(390, 844)]) {
      await tester.binding.setSurfaceSize(size);
      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage('Русский');

      await tester.pumpWidget(
        ChangeNotifierProvider<AppConfigProvider>.value(
          value: config,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQueryData(
                size: size,
                padding: const EdgeInsets.only(top: 44),
                textScaler: const TextScaler.linear(1.10),
              ),
              child: child!,
            ),
            home: DirectoryDetailScreen(
              key: ValueKey('uyut_${size.width}'),
              item: _uyutCafe(),
              initialReviews: const [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Summary card
      expect(find.text('Уют'), findsOneWidget);
      expect(
        find.text(TranslationService.translateDeliveryLabel('free', 'Русский',
            compact: true)),
        findsOneWidget,
      );
      expect(find.text('4.8'), findsOneWidget);
      expect(find.text('(32)'), findsOneWidget);
      expect(find.text('Гагарина 15 • Чунджа'), findsOneWidget);
      expect(find.text('Позвонить'), findsOneWidget);
      expect(find.byTooltip('WhatsApp'), findsNWidgets(2));
      expect(find.text('2GIS'), findsOneWidget);
      // Menu grid (scroll slightly on compact 320x640 with 44px status bar)
      await tester.drag(find.byType(NestedScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Все блюда'), findsOneWidget);
      expect(find.text('Гуйру лагман'), findsOneWidget);
      expect(find.text('1 800 ₸'), findsOneWidget);
      expect(tester.takeException(), isNull,
          reason: 'Overflow on Menu tab at $size');

      // Tap dish -> opens redesigned Dish Detail Sheet
      await tester.tap(find.text('Гуйру лагман'));
      await tester.pumpAndSettle();

      expect(find.text('Описание блюда'), findsOneWidget);
      expect(find.text('Позвонить для заказа'), findsOneWidget);
      expect(find.text('Горячее'), findsOneWidget);
      expect(tester.takeException(), isNull,
          reason: 'Overflow on Dish Detail Sheet at $size');

      // Close sheet via close button inside sheet
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();

      // Switch to About tab -> check compact contacts card & pinned header clearance
      await tester.tap(find.text('О заведении'));
      await tester.pumpAndSettle();

      expect(find.text('Описание'), findsOneWidget);
      expect(find.text('Фотографии'), findsOneWidget);
      await tester.drag(find.byType(NestedScrollView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.byType(SliverAppBar), findsOneWidget);
      final tabTop = tester.getTopLeft(find.byType(TabBar)).dy;
      expect(
        tabTop,
        greaterThanOrEqualTo(44 + kToolbarHeight - 1),
        reason: 'Pinned TabBar must stay below status bar + pinned SliverAppBar',
      );
      expect(find.text('Контакты и информация'), findsOneWidget);
      expect(find.text('График'), findsOneWidget);
      expect(find.text('Режим работы'), findsNothing);
      expect(find.text('Чат'), findsNothing);
      expect(find.text('Справочник'), findsNothing);
      await tester.drag(find.byType(ListView).last, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('Мы в соцсетях'), findsOneWidget);
      expect(find.byTooltip('Instagram'), findsOneWidget);
      expect(find.byTooltip('TikTok'), findsNothing);
      expect(find.text('@uyut_chundzha'), findsNothing);
      expect(tester.takeException(), isNull,
          reason: 'Overflow on About tab at $size');
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'Medicine DirectoryDetailScreen with services renders Услуги, Позвонить для записи, and О клинике without overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');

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
            item: _dentalClinic(),
            initialReviews: const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Услуги'), findsOneWidget);
    expect(find.text('Отзывы (24)'), findsOneWidget);
    expect(find.text('О клинике'), findsOneWidget);
    await tester.drag(find.byType(NestedScrollView), const Offset(0, -280));
    await tester.pumpAndSettle();
    expect(find.text('Популярные услуги'), findsOneWidget);
    expect(find.text('Все услуги'), findsOneWidget);
    expect(find.text('Осмотр и консультация врача'), findsOneWidget);
    expect(find.text('3 000 ₸'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tap service -> opens sheet with Позвонить для записи
    await tester.tap(find.text('Осмотр и консультация врача'));
    await tester.pumpAndSettle();

    expect(find.text('Позвонить для записи'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('О клинике'));
    await tester.pumpAndSettle();
    expect(find.text('Описание'), findsOneWidget);
    expect(find.text('Фотографии'), findsOneWidget);
    await tester.drag(find.byType(NestedScrollView), const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(find.text('Контакты и информация'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Masters list and detail show tailored search hint, О мастере, and Фотографии работ',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final now = DateTime(2026, 12, 20);
    final master = DirectoryItemModel(
      id: 'master_murat',
      section: DirectorySection.masters,
      subCategory: 'Сантехник',
      title: 'Мастер Мурат • Сантехник',
      description: 'Сантехника · Отопление · Установка оборудования',
      city: 'Чунджа',
      phone: '+77055432109',
      whatsapp: '+77055432109',
      workingHours: 'Ежедневно, 08:00 – 20:00',
      photos: const ['https://example.com/m1.jpg'],
      ratingAvg: 4.9,
      reviewsCount: 48,
      status: 'approved',
      authorId: 'u_murat',
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: DirectoryListScreen(
            section: DirectorySection.masters,
            initialItems: [master],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Поиск сантехников, электриков, мастеров...'),
      findsOneWidget,
    );
    expect(find.text('Мастер Мурат • Сантехник'), findsOneWidget);
    expect(tester.takeException(), isNull);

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
            item: master,
            initialReviews: const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('О мастере'), findsOneWidget);
    expect(find.text('Отзывы (48)'), findsOneWidget);
    await tester.drag(find.byType(NestedScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Фотографии работ'), findsOneWidget);
    expect(find.text('Контакты и информация'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'AutoServices list and detail show tailored search hint and О сервисе',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final now = DateTime(2026, 12, 20);
    final sto = DirectoryItemModel(
      id: 'auto_sto_1',
      section: DirectorySection.autoServices,
      subCategory: 'СТО и авто',
      title: 'СТО «Автомастер»',
      description: 'Автосервис · Ремонт ходовой, двигателей',
      city: 'Чунджа',
      address: 'ул. Кунаева, 45',
      phone: '+77773214567',
      whatsapp: '+77773214567',
      workingHours: 'Ежедневно, 09:00 – 19:00',
      photos: const ['https://example.com/a1.jpg'],
      ratingAvg: 4.9,
      reviewsCount: 36,
      status: 'approved',
      authorId: 'u_sto',
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: DirectoryListScreen(
            section: DirectorySection.autoServices,
            initialItems: [sto],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Поиск СТО, автоэлектриков, запчастей...'),
      findsOneWidget,
    );
    expect(find.text('СТО «Автомастер»'), findsOneWidget);
    expect(tester.takeException(), isNull);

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
            item: sto,
            initialReviews: const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('О сервисе'), findsOneWidget);
    expect(find.text('Отзывы (36)'), findsOneWidget);
    await tester.drag(find.byType(NestedScrollView), const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(find.text('Фотографии'), findsOneWidget);
    expect(find.text('Контакты и информация'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Emergency list renders compact phonebook row with call circle and search hint',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final now = DateTime(2026, 12, 20);
    final res = DirectoryItemModel(
      id: 'emerg_res',
      section: DirectorySection.emergency,
      subCategory: 'ГЭС / Свет',
      title: 'РЭС (Электросети)',
      city: 'Чунджа',
      phone: '+7 (72778) 2-12-34',
      workingHours: '08:00 – 18:00',
      status: 'approved',
      authorId: 'u_admin',
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: DirectoryListScreen(
            section: DirectorySection.emergency,
            initialItems: [res],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Поиск номеров, служб, гос. органов...'), findsOneWidget);
    expect(find.text('РЭС (Электросети)'), findsOneWidget);
    expect(find.text('+7 (72778) 2-12-34'), findsOneWidget);
    expect(find.byIcon(Icons.call_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'HotSprings list shows min price and detail renders Номера и цены + Выбрать + photo count',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final now = DateTime(2026, 12, 20);
    final resort = DirectoryItemModel(
      id: 'resort_1',
      section: DirectorySection.hotSprings,
      subCategory: 'Горячие источники и базы отдыха',
      title: 'Premium Hot Springs',
      description: 'Комфортабельная круглогодичная зона отдыха.',
      city: 'Чунджа',
      address: 'Трасса Алматы–Чунджа, 98 км',
      phone: '+77019876543',
      whatsapp: '+77019876543',
      is24Hours: true,
      photos: const [
        'https://example.com/r1.jpg',
        'https://example.com/r2.jpg',
      ],
      menuItems: const [
        DirectoryMenuItem(
          id: 'room_1',
          name: '2-местный стандарт',
          category: 'Номера',
          price: 12000,
          description: '1 двуспальная кровать, ТВ, санузел',
        ),
      ],
      ratingAvg: 4.9,
      reviewsCount: 124,
      status: 'approved',
      authorId: 'u_resort',
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: DirectoryListScreen(
            section: DirectorySection.hotSprings,
            initialItems: [resort],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Поиск баз отдыха, горячих источников...'),
      findsOneWidget,
    );
    expect(find.text('от 12 000 ₸'), findsOneWidget);
    expect(tester.takeException(), isNull);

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
            item: resort,
            initialReviews: const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(NestedScrollView), const Offset(0, -280));
    await tester.pumpAndSettle();
    expect(find.text('Номера и цены'), findsWidgets);
    expect(find.text('2-местный стандарт'), findsOneWidget);
    expect(find.text('Выбрать'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('О базе'));
    await tester.pumpAndSettle();
    expect(find.text('Фотографии'), findsOneWidget);
    expect(find.text('(2)'), findsOneWidget);
    expect(find.text('Посмотреть все'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Unified About tab renders Photos + View all + Description + Contacts + On map cleanly across all 5 tabbed categories at 320x640/1.10x',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final now = DateTime(2026, 12, 25);
    for (final sec in DirectorySection.values
        .where((s) => s != DirectorySection.emergency)) {
      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage('Русский');
      final item = DirectoryItemModel(
        id: 'unified_${sec.id}',
        section: sec,
        subCategory: sec.subCategories.firstWhere((c) => c != 'Все'),
        title: 'Тест ${sec.id}',
        description: 'Подробное описание организации для проверки макета.',
        city: 'Чунджа',
        address: 'ул. Аль-Фараби, 1',
        phone: '+7 (72778) 2-11-22',
        whatsapp: '+7 (701) 222-11-22',
        workingHours: 'Пн–Пт, 09:00 – 18:30',
        twoGisUrl: 'https://2gis.kz/almaty',
        photos: const [
          'https://example.com/1.jpg',
          'https://example.com/2.jpg',
          'https://example.com/3.jpg',
        ],
        paymentMethods: const ['Наличные', 'Kaspi QR'],
        status: 'approved',
        authorId: 'owner_1',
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
              key: ValueKey('unified_detail_${sec.id}'),
              item: item,
              initialReviews: const [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to About tab for sections that always have 3 tabs (Cafe & HotSprings)
      if (sec == DirectorySection.cafe) {
        await tester.tap(find.text('О заведении'));
        await tester.pumpAndSettle();
      } else if (sec == DirectorySection.hotSprings) {
        await tester.tap(find.text('О базе'));
        await tester.pumpAndSettle();
      } else if (sec == DirectorySection.hotels) {
        await tester.tap(find.text('О гостинице'));
        await tester.pumpAndSettle();
      } else if (sec == DirectorySection.flowers) {
        await tester.tap(find.text('О магазине'));
        await tester.pumpAndSettle();
      }

      await tester.drag(find.byType(NestedScrollView), const Offset(0, -350));
      await tester.pumpAndSettle();

      expect(
        find.text('Посмотреть все'),
        findsOneWidget,
        reason: 'Missing view-all photos link for $sec',
      );
      expect(
        find.text('Описание'),
        findsOneWidget,
        reason: 'Missing description heading for $sec',
      );
      expect(
        find.text('Контакты и информация'),
        findsOneWidget,
        reason: 'Missing contacts heading for $sec',
      );
      expect(
        find.text('График'),
        findsOneWidget,
        reason: 'Missing short schedule label for $sec',
      );
      expect(
        find.text('На карте'),
        findsOneWidget,
        reason: 'Missing On map action for $sec',
      );
      expect(
        tester.takeException(),
        isNull,
        reason: 'Overflow on unified About tab for $sec',
      );
    }
  });

  testWidgets(
      'Emergency Organization DirectoryDetailScreen matches single-scroll design without overflow at 320x640/1.10x and 390x844',
      (tester) async {
    final now = DateTime(2026, 12, 26);
    final akimat = DirectoryItemModel(
      id: 'emerg_akimat_1',
      section: DirectorySection.emergency,
      subCategory: 'Акимат',
      title: 'Акимат Уйгурского района',
      description:
          'Местный исполнительный орган Уйгурского района Алматинской области. Координация коммунальных служб, благоустройство, социальные вопросы, приём граждан.',
      city: 'Чунджа',
      address: 'ул. Аль-Фараби, 1',
      phone: '+7 (72778) 2-11-22',
      whatsapp: '+7 (701) 222-11-22',
      workingHours:
          'Пн–Пт 09:00 – 18:30 • Обед 13:00 – 14:30\nСб–Вс: выходной',
      twoGisUrl: 'https://2gis.kz/almaty',
      instagramUrl: '@akimat_uigur',
      tiktokUrl: '@akimat_uigur',
      photos: const [
        'https://example.com/akimat1.jpg',
        'https://example.com/akimat2.jpg',
        'https://example.com/akimat3.jpg',
      ],
      status: 'approved',
      authorId: 'admin_1',
      createdAt: now,
      updatedAt: now,
    );

    for (final entry in const [
      (size: Size(320, 640), scale: 1.10),
      (size: Size(390, 844), scale: 1.0),
    ]) {
      await tester.binding.setSurfaceSize(entry.size);
      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage('Русский');

      await tester.pumpWidget(
        ChangeNotifierProvider<AppConfigProvider>.value(
          value: config,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQueryData(
                size: entry.size,
                padding: const EdgeInsets.only(top: 44),
                textScaler: TextScaler.linear(entry.scale),
              ),
              child: child!,
            ),
            home: DirectoryDetailScreen(
              key: ValueKey('org_${entry.size.width}'),
              item: akimat,
              initialReviews: const [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TabBar), findsNothing);
      expect(find.text('Организация'), findsOneWidget);
      expect(find.text('1 из 3'), findsOneWidget);
      expect(find.text('Акимат Уйгурского района'), findsOneWidget);
      expect(find.text('Позвонить'), findsOneWidget);
      expect(find.byTooltip('WhatsApp'), findsOneWidget);
      expect(find.text('2GIS'), findsOneWidget);
      expect(find.text('Фотографии (3)'), findsOneWidget);
      expect(find.text('Все фото'), findsOneWidget);

      await tester.drag(
        find.byType(CustomScrollView),
        const Offset(0, -450),
      );
      await tester.pumpAndSettle();

      expect(find.text('Описание'), findsOneWidget);
      expect(find.text('Контакты и график'), findsOneWidget);
      expect(find.text('На карте'), findsOneWidget);
      expect(find.text('Мы в соцсетях'), findsOneWidget);
      expect(find.byTooltip('Instagram'), findsOneWidget);
      expect(find.byTooltip('TikTok'), findsOneWidget);
      expect(find.text('@akimat_uigur'), findsNothing);
      await tester.drag(
        find.byType(CustomScrollView),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      expect(find.text('Пожаловаться'), findsOneWidget);
      expect(find.text('Сообщить об ошибке'), findsNothing);
      expect(
        tester.takeException(),
        isNull,
        reason: 'Overflow on Organization screen at ${entry.size}',
      );
    }

    // No-photo 24/7 emergency item (built-in 101-112 defaults removed)
    expect(DirectoryDefaultData.baseEmergencyItems, isEmpty);
    await tester.binding.setSurfaceSize(const Size(320, 640));
    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final ambulance = DirectoryItemModel(
      id: 'org_247_test',
      section: DirectorySection.emergency,
      subCategory: 'Экстренные',
      title: 'Дежурная служба',
      city: 'Чунджа',
      phone: '+7 (72778) 2-11-22',
      workingHours: '24/7',
      is24Hours: true,
      status: 'approved',
      authorId: 'admin',
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              padding: EdgeInsets.only(top: 44),
              textScaler: TextScaler.linear(1.10),
            ),
            child: child!,
          ),
          home: DirectoryDetailScreen(
            key: const ValueKey('org_default_103'),
            item: ambulance,
            initialReviews: const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TabBar), findsNothing);
    expect(find.text('Организация'), findsOneWidget);
    expect(find.text('Открыто · 24/7'), findsOneWidget);
    expect(find.text('Позвонить'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'DirectoryDetailScreen exposes Пожаловаться in top menu and bottom card with complaint and error modes at 320x640/1.10x',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              padding: EdgeInsets.only(top: 44),
              textScaler: TextScaler.linear(1.10),
            ),
            child: child!,
          ),
          home: DirectoryDetailScreen(
            item: _uyutCafe(),
            initialReviews: const [],
            currentUserIdOverride: 'viewer_1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Top ⋮ menu is visible immediately on Menu tab
    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Пожаловаться'), findsOneWidget);
    expect(find.text('Сообщить об ошибке'), findsNothing);
    expect(tester.takeException(), isNull);

    // Open complaint sheet
    await tester.tap(find.text('Пожаловаться'));
    await tester.pumpAndSettle();

    expect(find.text('Пожаловаться на организацию'), findsOneWidget);
    expect(find.text('Мошенничество / обман'), findsOneWidget);
    expect(find.text('Плохое качество / обслуживание'), findsOneWidget);
    expect(find.text('Отправить жалобу'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch to Error mode inside the sheet
    await tester.tap(find.text('Ошибка в данных'));
    await tester.pumpAndSettle();

    expect(find.text('Сообщить об ошибке'), findsOneWidget);
    expect(find.text('Заведение закрылось'), findsOneWidget);
    expect(find.text('Отправить администратору'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Dismiss sheet
    Navigator.of(tester.element(find.text('Заведение закрылось'))).pop();
    await tester.pumpAndSettle();

    // Switch to About tab and verify bottom actions card
    await tester.tap(find.text('О заведении'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(NestedScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -800));
    await tester.pumpAndSettle();

    expect(find.text('Пожаловаться'), findsOneWidget);
    expect(find.text('Сообщить об ошибке'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Medicine service detail sheet and editor use service wording instead of dish wording',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final now = DateTime(2026, 12, 29);
    final clinic = DirectoryItemModel(
      id: 'med_service_edit_test',
      section: DirectorySection.medicine,
      subCategory: 'Частная клиника',
      title: 'Клиника Шипа',
      city: 'Чунджа',
      phone: '+7 700 111 22 33',
      menuItems: const [
        DirectoryMenuItem(
          id: 's1',
          name: 'Консультация терапевта',
          category: '',
          price: 5000,
          description: 'Первичный осмотр врача',
        ),
      ],
      status: 'approved',
      authorId: 'owner_med_1',
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: DirectoryDetailScreen(
            item: clinic,
            initialReviews: const [],
            isAdminOverride: true,
            trackViews: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open service detail sheet
    final serviceTile = find.text('Консультация терапевта');
    await tester.scrollUntilVisible(
      serviceTile,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(serviceTile);
    await tester.pumpAndSettle();

    expect(find.text('Описание услуги'), findsOneWidget);
    expect(find.text('Редактировать услугу'), findsOneWidget);
    expect(find.text('Описание блюда'), findsNothing);
    expect(find.text('Редактировать блюдо'), findsNothing);

    // Open editor from detail sheet
    await tester.tap(find.text('Редактировать услугу'));
    await tester.pumpAndSettle();

    expect(find.text('Редактировать услугу'), findsOneWidget);
    expect(find.text('Редактировать блюдо'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
