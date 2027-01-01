import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_detail_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/features/directory/presentation/screens/useful_nearby_screen.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/widgets/home/categories_home.dart';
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

  testWidgets(
      'UsefulNearbyHome renders 3x2 grid with Все button and opens UsefulNearbyScreen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    DirectorySection? selected;
    bool addTapped = false;

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: Scaffold(
            body: UsefulNearbyHome(
              onSectionTap: (s) => selected = s,
              onAddTap: () => addTapped = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Полезное рядом'), findsOneWidget);
    expect(find.text('Все'), findsOneWidget);

    // Paged 3x2 grid: Page 0 shows first 6 sections + indicator dots
    expect(find.text('Еда'), findsOneWidget);
    expect(find.text('Медицина'), findsOneWidget);
    expect(find.text('Автоуслуги'), findsOneWidget);
    expect(find.text('Мастера'), findsOneWidget);
    expect(find.text('Справочник'), findsOneWidget);
    expect(find.text('Базы\nотдыха'), findsOneWidget);
    expect(find.byKey(const ValueKey('useful_nearby_dot_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('useful_nearby_dot_1')), findsOneWidget);

    // Verify 2-row geometry: row 1 above row 2
    expect(
      tester.getTopLeft(find.text('Еда')).dy,
      lessThan(tester.getTopLeft(find.text('Мастера')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Еда')).dx,
      lessThan(tester.getTopLeft(find.text('Медицина')).dx),
    );
    expect(
      tester.getTopLeft(find.text('Медицина')).dx,
      lessThan(tester.getTopLeft(find.text('Автоуслуги')).dx),
    );

    // Swipe to Page 1 -> reveals Hotels, Flowers, and Все категории
    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('Гостиницы'), findsOneWidget);
    expect(find.text('Цветы и подарки'), findsOneWidget);
    expect(find.text('Все категории'), findsOneWidget);

    // Swipe back to Page 0 before tapping "Все"
    await tester.drag(find.byType(PageView), const Offset(400, 0));
    await tester.pumpAndSettle();

    // Tap "Все" -> opens UsefulNearbyScreen
    await tester.tap(find.text('Все'));
    await tester.pumpAndSettle();

    expect(find.byType(UsefulNearbyScreen), findsOneWidget);
    expect(find.text('Поиск по категориям...'), findsOneWidget);

    // Exact titles & updated subtitles (all 8 categories including Hotels & Flowers)
    final titles = [
      'Еда',
      'Медицина',
      'Автоуслуги',
      'Мастера',
      'Справочник',
      'Базы отдыха',
      'Гостиницы',
      'Цветы и подарки',
    ];
    for (int i = 0; i < titles.length; i++) {
      final finder = find.text(titles[i]);
      if (finder.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          finder,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
      }
      expect(finder, findsOneWidget);
    }

    expect(find.text('Букеты, комнатные растения, подарки'), findsOneWidget);
    expect(find.text('Отели, хостелы, гостевые дома'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Кафе, столовые, доставка'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Кафе, столовые, доставка'), findsOneWidget);
    expect(find.text('Аптеки, клиники, оптика'), findsOneWidget);
    expect(find.text('СТО, автострахование, эвакуатор'), findsOneWidget);
    expect(find.text('Ремонт, сантехника, электрик'), findsOneWidget);
    expect(find.text('Полезные номера и услуги'), findsOneWidget);
    expect(find.text('Горячие источники, отдых'), findsOneWidget);

    // Old words must be absent
    expect(find.textContaining('УЗИ'), findsNothing);
    expect(find.textContaining('шиномонтаж'), findsNothing);

    // Bottom Добавить button triggers callback
    final addBtn = find.text('Добавить');
    expect(addBtn, findsOneWidget);
    await tester.tap(addBtn);
    await tester.pumpAndSettle();
    expect(addTapped, isTrue);

    // Re-open and tap a section
    await tester.tap(find.text('Полезное рядом'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Медицина'));
    await tester.pumpAndSettle();
    expect(selected, DirectorySection.medicine);
  });

  testWidgets(
      'UsefulNearbyHome + CategoriesHome fit 320px width with 1.10x font across RU/KZ/UG',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    for (final lang in const ['Русский', 'Қазақша', 'Уйғурчә']) {
      config.setLanguage(lang);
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
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    UsefulNearbyHome(
                      onSectionTap: (_) {},
                      onAddTap: () {},
                    ),
                    const SizedBox(height: 10),
                    CategoriesHome(
                      onCategorySelected: (_) {},
                      onTaxiTap: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Overflow on UsefulNearbyHome + CategoriesHome for $lang',
      );
    }
  });

  testWidgets(
      'UsefulNearbyScreen fits 320px width with 1.10x font without overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');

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
          home: UsefulNearbyScreen(
            onSectionTap: (_) {},
            onAddTap: () {},
            onSearchTap: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    FlutterError.onError = origOnErr;

    expect(
      tester.takeException(),
      isNull,
      reason: 'Overflow on UsefulNearbyScreen: ${captured.join('\n')}',
    );
  });

  testWidgets(
      'Hotels section round-trips, submits with room editor, and renders detail screen cleanly at 320x640/1.10x',
      (tester) async {
    expect(DirectorySectionX.fromId('hotels'), DirectorySection.hotels);
    expect(DirectorySection.hotels.id, 'hotels');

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
          home: const DirectorySubmitScreen(
            initialSection: DirectorySection.hotels,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Гостиницы'), findsOneWidget);
    expect(find.text('Название гостиницы *'), findsOneWidget);

    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();
    final addRoomBtn = find.text('Добавить номер');
    await tester.scrollUntilVisible(
      addRoomBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(addRoomBtn, findsOneWidget);
    expect(tester.takeException(), isNull);

    final now = DateTime(2026, 12, 29);
    final hotel = DirectoryItemModel(
      id: 'hotel_1',
      section: DirectorySection.hotels,
      subCategory: 'Гостиница',
      title: 'Гостиница Достык',
      description: 'Уютные номера в центре',
      city: 'Чунджа',
      phone: '+7 700 111 22 33',
      tags: const ['Wi-Fi', 'Парковка'],
      menuItems: const [
        DirectoryMenuItem(
          id: 'r1',
          name: 'Стандарт 2-местный',
          category: 'Стандарт',
          price: 15000,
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
            item: hotel,
            initialReviews: const [],
            trackViews: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Номера и цены'), findsWidgets);
    expect(find.text('О гостинице'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Flowers section round-trips, submits with catalog/delivery/tags, and renders detail screen cleanly at 320x640/1.10x',
      (tester) async {
    expect(DirectorySectionX.fromId('flowers'), DirectorySection.flowers);
    expect(DirectorySection.flowers.id, 'flowers');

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
          home: const DirectorySubmitScreen(
            initialSection: DirectorySection.flowers,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Цветы и подарки'), findsOneWidget);
    expect(find.text('Название магазина / салона *'), findsOneWidget);
    final addItemBtn = find.text('Добавить букет / подарок');
    await tester.scrollUntilVisible(
      addItemBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(addItemBtn, findsOneWidget);

    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();
    final deliveryLabel = find.text('Доставка');
    await tester.scrollUntilVisible(
      deliveryLabel,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(deliveryLabel, findsOneWidget);

    final fastTag = find.text('Доставка за 1 час');
    await tester.scrollUntilVisible(
      fastTag,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(fastTag, findsOneWidget);
    expect(tester.takeException(), isNull);

    final now = DateTime(2026, 12, 31);
    final flowerShop = DirectoryItemModel(
      id: 'flower_1',
      section: DirectorySection.flowers,
      subCategory: 'Букеты',
      title: 'Цветы и Подарки Алия',
      description: 'Свежие букеты каждый день',
      city: 'Чунджа',
      phone: '+7 700 111 22 33',
      deliveryType: 'free',
      tags: const ['Доставка за 1 час', 'Открытка в подарок'],
      menuItems: const [
        DirectoryMenuItem(
          id: 'b1',
          name: 'Букет из 25 роз',
          category: 'Розы',
          price: 25000,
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
            item: flowerShop,
            initialReviews: const [],
            trackViews: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Каталог'), findsWidgets);
    expect(find.text('Отзывы (0)'), findsOneWidget);
    expect(find.text('О магазине'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
