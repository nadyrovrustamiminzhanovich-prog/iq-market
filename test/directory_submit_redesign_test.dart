import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/data/category_data.dart';
import 'package:iqmarket/features/directory/data/directory_draft_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/widgets/post_ad/category_selector.dart';
import 'package:iqmarket/widgets/post_ad/post_ad_components.dart';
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
    expect(find.text('Еда'), findsOneWidget);
    expect(find.text('Кафе'), findsOneWidget);
    expect(find.text('Название организации *'), findsOneWidget);
    expect(find.text('Город *'), findsOneWidget);
    expect(find.text('Чунджа'), findsOneWidget);
    expect(find.text('Адрес'), findsOneWidget);
    expect(find.text('Телефон *'), findsOneWidget);
    expect(find.text('Фотографии (до 3 шт.)'), findsOneWidget);

    // Menu moved onto Tab 0 with exact subtitle and optional badge
    expect(find.text('Меню и блюда'), findsOneWidget);
    expect(find.text('необязательно'), findsOneWidget);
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

    // Tapping "Далее" with empty required fields stays on Tab 0 and highlights them in red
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

    final redTitleError = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.data == 'Введите название' &&
          w.style?.color == const Color(0xFFE11D48),
    );
    final redPhoneError = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.data == 'Введите 10 цифр номера после +7' &&
          w.style?.color == const Color(0xFFE11D48),
    );
    expect(redTitleError, findsOneWidget);
    expect(redPhoneError, findsOneWidget);
    expect(find.text('Способы оплаты'), findsNothing);

    // Fill Title and Phone -> validation errors clear live
    final textFields = find.byType(TextFormField);
    await tester.scrollUntilVisible(
      textFields.at(0),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.enterText(textFields.at(0), 'Кафе Тест');
    await tester.pumpAndSettle();
    expect(redTitleError, findsNothing);

    await tester.scrollUntilVisible(
      textFields.at(2),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.enterText(textFields.at(2), '7071234567');
    await tester.pumpAndSettle();
    expect(redPhoneError, findsNothing);

    // Dismiss SnackBar before tapping "Далее" again
    ScaffoldMessenger.of(tester.element(nextBtn)).hideCurrentSnackBar();
    await tester.pumpAndSettle();

    // Now navigate to Tab 1 via "Далее" button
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
    expect(find.text('Freedom Bank'), findsOneWidget);
    expect(find.text('Народный банк'), findsOneWidget);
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
    expect(find.text('Перерыв'), findsOneWidget);
    expect(find.byKey(const ValueKey('dir_sched_break_switch')), findsOneWidget);
    expect(find.byKey(const ValueKey('dir_sched_break_start_btn')), findsNothing);

    // Toggle break switch on and verify default 13:00 / 14:00 pickers appear
    await tester.tap(find.byKey(const ValueKey('dir_sched_break_switch')));
    await tester.pumpAndSettle();
    expect(find.text('Начало'), findsOneWidget);
    expect(find.text('Конец'), findsOneWidget);
    expect(find.text('13:00'), findsOneWidget);
    expect(find.text('14:00'), findsOneWidget);
    expect(find.byKey(const ValueKey('dir_sched_break_start_btn')), findsOneWidget);
    expect(find.byKey(const ValueKey('dir_sched_break_end_btn')), findsOneWidget);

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

    // Expand Schedule and toggle break on
    await tester.tap(find.text('График работы'));
    await tester.pumpAndSettle();
    final breakSwitch = find.byKey(const ValueKey('dir_sched_break_switch'));
    await tester.ensureVisible(breakSwitch);
    await tester.pumpAndSettle();
    await tester.tap(breakSwitch);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(breakSwitch).value, isTrue);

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

  testWidgets(
      'Medicine submit shows medicine banner, Tab 1 optional services card, and medicine service editor without overflow at 320px/1.10x',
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
          home: const DirectorySubmitScreen(
            initialSection: DirectorySection.medicine,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Заполните основные данные клиники, аптеки или кабинета'),
      findsOneWidget,
    );
    expect(find.text('Добавить блюдо'), findsNothing);
    expect(tester.takeException(), isNull);

    // Go to Tab 1
    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();

    expect(find.text('Услуги и врачи (необязательно)'), findsOneWidget);
    final addServiceBtn = find.text('Добавить услугу / приём');
    expect(addServiceBtn, findsOneWidget);
    expect(tester.takeException(), isNull);

    // Open Medicine service editor sheet
    await tester.ensureVisible(addServiceBtn);
    await tester.pumpAndSettle();
    await tester.tap(addServiceBtn);
    await tester.pumpAndSettle();

    expect(find.text('Добавить услугу'), findsOneWidget);
    expect(find.text('Название услуги / приёма *'), findsOneWidget);
    expect(find.text('Цена (₸) (необязательно)'), findsOneWidget);
    expect(find.text('Приём врача'), findsNothing);
    expect(find.text('Сохранить услугу'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tapping Save with empty name shows inline red error without closing the sheet
    await tester.tap(find.text('Сохранить услугу'));
    await tester.pumpAndSettle();
    expect(find.text('Укажите название услуги'), findsOneWidget);
    expect(find.text('Добавить услугу'), findsOneWidget);

    // Enter name only (no price) -> error clears and service saves as negotiable
    final medNameField = find
        .descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(medNameField, 'Осмотр терапевта');
    await tester.pumpAndSettle();
    expect(find.text('Укажите название услуги'), findsNothing);

    await tester.tap(find.text('Сохранить услугу'));
    await tester.pumpAndSettle();
    expect(find.text('Добавить услугу'), findsNothing);
    expect(find.text('Осмотр терапевта'), findsOneWidget);
    expect(find.textContaining('По договорённости'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'AutoServices submit allows adding service with optional price showing negotiable label at 320px/1.10x',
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
          home: const DirectorySubmitScreen(
            initialSection: DirectorySection.autoServices,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Заполните основные данные СТО, автозапчастей или сервиса'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // Go to Tab 1
    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();

    expect(find.text('Услуги и прайс-лист (необязательно)'), findsOneWidget);
    final addServiceBtn = find.text('Добавить услугу / работу');
    await tester.ensureVisible(addServiceBtn);
    await tester.pumpAndSettle();
    await tester.tap(addServiceBtn);
    await tester.pumpAndSettle();

    expect(find.text('Название услуги / работы *'), findsOneWidget);
    expect(find.text('Цена (₸) (необязательно)'), findsOneWidget);

    // Enter name only (leave price empty) and save
    final nameField = find
        .descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        )
        .first;
    await tester.ensureVisible(nameField);
    await tester.pumpAndSettle();
    await tester.enterText(nameField, 'Компьютерная диагностика');

    final saveServiceBtn = find.text('Сохранить услугу');
    await tester.ensureVisible(saveServiceBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveServiceBtn);
    await tester.pumpAndSettle();

    expect(find.text('Добавить услугу'), findsNothing);
    expect(find.text('Компьютерная диагностика'), findsOneWidget);
    expect(find.textContaining('По договорённости'), findsOneWidget);
    expect(find.textContaining('0 ₸'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Masters submit shows tailored labels and adds service with optional price at 320px/1.10x',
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
          home: const DirectorySubmitScreen(
            initialSection: DirectorySection.masters,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Заполните основные данные о себе и своих услугах'),
      findsOneWidget,
    );
    expect(find.text('Имя мастера / Название *'), findsOneWidget);
    expect(find.text('Фотографии работ (до 3 шт.)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();

    final addServiceBtn = find.text('Добавить услугу / работу');
    await tester.ensureVisible(addServiceBtn);
    await tester.pumpAndSettle();
    await tester.tap(addServiceBtn);
    await tester.pumpAndSettle();

    final nameField = find
        .descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        )
        .first;
    await tester.ensureVisible(nameField);
    await tester.pumpAndSettle();
    await tester.enterText(nameField, 'Установка и подключение бойлера');

    final saveBtn = find.text('Сохранить услугу');
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Добавить услугу'), findsNothing);
    expect(find.text('Установка и подключение бойлера'), findsOneWidget);
    expect(find.textContaining('По договорённости'), findsOneWidget);
    expect(find.textContaining('0 ₸'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Emergency submit hides short number checkbox and department contacts, shows extra phone + and socials at 320px/1.10x',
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
          home: const DirectorySubmitScreen(
            initialSection: DirectorySection.emergency,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Укажите основные данные государственной службы, органа или организации',
      ),
      findsOneWidget,
    );
    expect(find.text('Название организации / службы *'), findsOneWidget);
    expect(
      find.text('Короткий экстренный номер (101, 103, 112)'),
      findsNothing,
    );
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();

    expect(find.text('Добавить номер / отдел'), findsNothing);
    final socialsCard = find.text('Соцсети и 2GIS');
    await tester.scrollUntilVisible(
      socialsCard,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(socialsCard);
    await tester.pumpAndSettle();

    expect(find.text('Instagram'), findsOneWidget);
    expect(find.text('TikTok'), findsOneWidget);
    expect(find.textContaining('2GIS'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'HotSprings submit shows tailored labels and adds room with optional price at 320px/1.10x',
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
          home: const DirectorySubmitScreen(
            initialSection: DirectorySection.hotSprings,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Заполните основные данные зоны отдыха или горячего источника'),
      findsOneWidget,
    );
    expect(find.text('Название зоны отдыха *'), findsOneWidget);
    expect(find.text('Адрес'), findsOneWidget);
    expect(find.text('Адрес / Километраж'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();

    expect(find.text('Номера и цены (необязательно)'), findsOneWidget);
    final addRoomBtn = find.text('Добавить номер / коттедж');
    await tester.ensureVisible(addRoomBtn);
    await tester.pumpAndSettle();
    await tester.tap(addRoomBtn);
    await tester.pumpAndSettle();

    final nameField = find
        .descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        )
        .first;
    await tester.ensureVisible(nameField);
    await tester.enterText(nameField, '2-местный стандарт');

    await tester.tap(find.text('Сохранить номер'));
    await tester.pumpAndSettle();

    expect(find.text('Добавить номер'), findsNothing);
    expect(find.text('2-местный стандарт'), findsOneWidget);
    expect(find.textContaining('По договорённости'), findsOneWidget);
    expect(find.textContaining('0 ₸'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Editing existing item with break restores break switch ON and shows 13:00 / 14:00',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final now = DateTime(2026, 12, 20);
    final existing = DirectoryItemModel(
      id: 'cafe_break',
      section: DirectorySection.cafe,
      subCategory: 'Кафе',
      title: 'Кафе С Перерывом',
      city: 'Чунджа',
      phone: '+77071112233',
      workingHours: 'Пн–Пт, 09:00 – 18:00, перерыв 13:00 – 14:00',
      authorId: 'u1',
      status: 'approved',
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: DirectorySubmitScreen(
            initialSection: DirectorySection.cafe,
            existingItem: existing,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();

    final switchFinder = find.byKey(const ValueKey('dir_sched_break_switch'));
    expect(switchFinder, findsOneWidget);
    final switchWidget = tester.widget<Switch>(switchFinder);
    expect(switchWidget.value, isTrue);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('18:00'), findsOneWidget);
    expect(find.text('13:00'), findsOneWidget);
    expect(find.text('14:00'), findsOneWidget);
    expect(
      find.text('Пн–Пт, 09:00 – 18:00, перерыв 13:00 – 14:00'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Submitting from Tab 1 with empty required fields jumps back to Tab 0 with red errors',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');

    await tester.pumpWidget(buildApp(config));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Отправить на проверку'));
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.data == 'Введите название' &&
            w.style?.color == const Color(0xFFE11D48),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.data == 'Введите 10 цифр номера после +7' &&
            w.style?.color == const Color(0xFFE11D48),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'PostAdInput and CategorySelector render red error states cleanly at 320px/1.10x',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);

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
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  CategorySelector(
                    categories: CategoryData.categories,
                    selectedCategoryId: 'all',
                    isRequired: true,
                    errorText: 'Выберите категорию',
                    onCategorySelected: (_) {},
                    onSubCategorySelected: (_) {},
                  ),
                  const SizedBox(height: 16),
                  PostAdInput(
                    label: 'Заголовок',
                    controller: ctrl,
                    hint: 'Введите заголовок',
                    isRequired: true,
                    errorText: 'Минимум 5 символов',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Выберите категорию'), findsOneWidget);
    expect(find.text('Минимум 5 символов'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
