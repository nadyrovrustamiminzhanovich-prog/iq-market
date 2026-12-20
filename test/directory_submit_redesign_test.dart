import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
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

  Widget buildApp(AppConfigProvider config, {bool stress = false}) {
    return ChangeNotifierProvider<AppConfigProvider>.value(
      value: config,
      child: MaterialApp(
        builder: stress
            ? (context, child) => MediaQuery(
                  data: const MediaQueryData(
                    size: Size(320, 640),
                    textScaler: TextScaler.linear(1.10),
                  ),
                  child: child!,
                )
            : null,
        home: const DirectorySubmitScreen(
          initialSection: DirectorySection.cafe,
        ),
      ),
    );
  }

  testWidgets(
      'Cafe submit Tab 0 shows main fields and menu card, Tab 1 has collapsible payment/schedule/socials and open description',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');

    await tester.pumpWidget(buildApp(config));
    await tester.pumpAndSettle();

    // AppBar title and 2-tab pill switcher
    expect(find.text('Добавить организацию'), findsOneWidget);
    expect(find.text('Основная информация'), findsOneWidget);
    expect(find.text('Дополнительная'), findsOneWidget);

    // Tab 0 fields
    expect(find.text('Кафе и еда'), findsOneWidget);
    expect(find.text('Кафе'), findsOneWidget);
    expect(find.text('Название организации *'), findsOneWidget);
    expect(find.text('Город *'), findsOneWidget);
    expect(find.text('Чунджа'), findsOneWidget);
    expect(find.text('Адрес'), findsOneWidget);
    expect(find.text('Телефон *'), findsOneWidget);
    expect(find.text('Фотографии (до 3 шт.)'), findsOneWidget);

    // Menu moved onto Tab 0 with exact subtitle
    expect(find.text('Меню и блюда'), findsOneWidget);
    expect(
      find.text('Добавьте меню вашего заведения • до 10 фото'),
      findsOneWidget,
    );
    expect(find.text('Добавить блюдо'), findsOneWidget);

    // Payment, schedule, description, and socials are NOT on Tab 0
    expect(find.text('Способы оплаты'), findsNothing);
    expect(find.text('График работы'), findsNothing);
    expect(find.text('Описание'), findsNothing);
    expect(find.text('Соцсети и 2GIS'), findsNothing);

    // Navigate to Tab 1 via "Далее" button
    final nextBtn = find.text('Далее');
    await tester.scrollUntilVisible(
      nextBtn,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(nextBtn);
    await tester.pumpAndSettle();
    await tester.tap(nextBtn);
    await tester.pumpAndSettle();

    // Payment starts collapsed
    expect(find.text('Способы оплаты'), findsOneWidget);
    expect(find.text('Наличные, Kaspi QR и др.'), findsOneWidget);
    expect(find.text('Kaspi QR'), findsNothing);

    // Expand payment and select options
    await tester.tap(find.text('Способы оплаты'));
    await tester.pumpAndSettle();
    expect(find.text('Как можно оплатить'), findsOneWidget);
    expect(find.text('Наличные'), findsOneWidget);
    expect(find.text('Kaspi QR'), findsOneWidget);
    expect(find.text('Карта'), findsOneWidget);

    await tester.tap(find.text('Наличные'));
    await tester.tap(find.text('Карта'));
    await tester.pumpAndSettle();

    // Collapse payment and verify summary updates
    await tester.tap(find.text('Способы оплаты'));
    await tester.pumpAndSettle();
    expect(find.text('Наличные, Карта'), findsOneWidget);

    // Schedule starts collapsed
    expect(find.text('График работы'), findsOneWidget);
    expect(find.text('Выберите режим работы'), findsOneWidget);
    expect(find.text('24/7'), findsNothing);

    // Expand schedule and verify Photo 2 layout
    await tester.tap(find.text('График работы'));
    await tester.pumpAndSettle();
    expect(find.text('Когда вы работаете'), findsOneWidget);
    expect(find.text('24/7'), findsOneWidget);
    for (final day in const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс']) {
      expect(find.text(day), findsOneWidget);
    }
    expect(find.text('Открытие'), findsOneWidget);
    expect(find.text('Закрытие'), findsOneWidget);

    // Description is directly open on Tab 1
    expect(find.text('Описание'), findsOneWidget);
    expect(find.text('Кратко о вашем заведении'), findsOneWidget);

    // Socials & 2GIS starts collapsed and expands on tap
    final socialsHeader = find.text('Соцсети и 2GIS');
    await tester.scrollUntilVisible(
      socialsHeader,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(socialsHeader);
    await tester.pumpAndSettle();
    expect(find.text('Instagram, TikTok и ссылка 2GIS'), findsOneWidget);
    expect(find.text('Instagram'), findsNothing);

    await tester.tap(socialsHeader);
    await tester.pumpAndSettle();
    expect(find.text('Instagram'), findsOneWidget);
    expect(find.text('TikTok'), findsOneWidget);
    expect(find.text('Ссылка на 2GIS (необязательно)'), findsOneWidget);
  });

  testWidgets(
      'Cafe submit fits 320px width with 1.10x font on both tabs with accordions expanded',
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

    await tester.pumpWidget(buildApp(config, stress: true));
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Overflow on Tab 0: ${captured.join('\n')}',
    );

    // Switch to Tab 1
    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();

    // Expand Payment
    await tester.tap(find.text('Способы оплаты'));
    await tester.pumpAndSettle();

    // Expand Schedule
    await tester.tap(find.text('График работы'));
    await tester.pumpAndSettle();

    // Scroll to and expand Socials & 2GIS
    final socialsHeader = find.text('Соцсети и 2GIS');
    await tester.scrollUntilVisible(
      socialsHeader,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(socialsHeader);
    await tester.pumpAndSettle();
    await tester.tap(socialsHeader);
    await tester.pumpAndSettle();

    FlutterError.onError = origOnErr;
    expect(
      tester.takeException(),
      isNull,
      reason: 'Overflow on Tab 1 expanded: ${captured.join('\n')}',
    );
  });

  testWidgets(
      'Cafe submit with 3 photos renders without overflow at 320px and 1.10x font',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final now = DateTime(2026, 12, 20);
    final existing = DirectoryItemModel(
      id: 'cafe_3_photos',
      section: DirectorySection.cafe,
      subCategory: 'Кафе',
      title: 'Кафе Тест',
      city: 'Чунджа',
      address: 'ул. Абая, 15',
      phone: '+7 707 123 45 67',
      photos: const [
        'https://example.com/1.jpg',
        'https://example.com/2.jpg',
        'https://example.com/3.jpg',
      ],
      status: 'approved',
      authorId: 'u1',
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
          home: DirectorySubmitScreen(
            initialSection: DirectorySection.cafe,
            existingItem: existing,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final photosLabel = find.text('Фотографии (до 3 шт.)');
    await tester.scrollUntilVisible(
      photosLabel,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    FlutterError.onError = origOnErr;

    expect(
      tester.takeException(),
      isNull,
      reason: 'Overflow with 3 photos: ${captured.join('\n')}',
    );
  });
}
