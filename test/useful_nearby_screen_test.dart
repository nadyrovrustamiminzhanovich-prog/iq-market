import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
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

    // 3x2 grid tiles
    expect(find.text('Кафе\nи еда'), findsOneWidget);
    expect(find.text('Медицина'), findsOneWidget);
    expect(find.text('Автоуслуги'), findsOneWidget);
    expect(find.text('Мастера'), findsOneWidget);
    expect(find.text('Справочник'), findsOneWidget);
    expect(find.text('Базы\nотдыха'), findsOneWidget);

    // Verify 2-row geometry: row 1 above row 2
    expect(
      tester.getTopLeft(find.text('Кафе\nи еда')).dy,
      lessThan(tester.getTopLeft(find.text('Мастера')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Кафе\nи еда')).dx,
      lessThan(tester.getTopLeft(find.text('Медицина')).dx),
    );
    expect(
      tester.getTopLeft(find.text('Медицина')).dx,
      lessThan(tester.getTopLeft(find.text('Автоуслуги')).dx),
    );

    // Tap "Все" -> opens UsefulNearbyScreen
    await tester.tap(find.text('Все'));
    await tester.pumpAndSettle();

    expect(find.byType(UsefulNearbyScreen), findsOneWidget);
    expect(find.text('Поиск по категориям...'), findsOneWidget);

    // Exact titles & updated subtitles
    final titles = [
      'Кафе и еда',
      'Медицина',
      'Автоуслуги',
      'Мастера',
      'Справочник',
      'Базы отдыха',
    ];
    for (int i = 0; i < titles.length; i++) {
      expect(find.text(titles[i]), findsOneWidget);
      if (i > 0) {
        expect(
          tester.getTopLeft(find.text(titles[i - 1])).dy,
          lessThan(tester.getTopLeft(find.text(titles[i])).dy),
        );
      }
    }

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
}
