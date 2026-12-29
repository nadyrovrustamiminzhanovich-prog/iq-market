import 'dart:convert';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/directory_draft_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_submit_screen.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Minimal valid 1x1 transparent PNG
final List<int> _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/p9sAAAAASUVORK5CYII=',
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

  setUp(() async {
    await DirectoryDraftService.clear();
  });

  group('DirectoryDraftData & DirectoryDraftService', () {
    test('hasMeaningfulContent ignores untouched default form values', () {
      const untouched = DirectoryDraftData(
        sectionId: 'cafe',
        subCategory: 'Кафе',
        city: 'Чунджа',
        workDays: [1, 2, 3, 4, 5, 6, 7],
      );
      expect(untouched.hasMeaningfulContent, isFalse);

      expect(const DirectoryDraftData(title: 'Лагман').hasMeaningfulContent,
          isTrue);
      expect(
          const DirectoryDraftData(phone: '(700) 123-45-67')
              .hasMeaningfulContent,
          isTrue);
      expect(
          const DirectoryDraftData(photoPaths: ['/tmp/cover.png'])
              .hasMeaningfulContent,
          isTrue);
      expect(
          const DirectoryDraftData(is24Hours: true).hasMeaningfulContent,
          isTrue);
      expect(
          const DirectoryDraftData(hasBreak: true).hasMeaningfulContent,
          isTrue);
      expect(
          const DirectoryDraftData(deliveryType: 'free').hasMeaningfulContent,
          isTrue);
      expect(
          const DirectoryDraftData(paymentMethods: ['Kaspi QR'])
              .hasMeaningfulContent,
          isTrue);
      expect(
        const DirectoryDraftData(
          menuItems: [
            DirectoryMenuDraftData(
              item: DirectoryMenuItem(
                id: 'm1',
                name: 'Лагман',
                category: 'Горячее',
                price: 1800,
              ),
              localPhotoPaths: ['/tmp/dish.png'],
            ),
          ],
        ).hasMeaningfulContent,
        isTrue,
      );
    });

    test('encodeDraft and decodeDraft round-trip all fields and photos', () {
      const original = DirectoryDraftData(
        sectionId: 'cafe',
        subCategory: 'Столовая',
        city: 'Алматы',
        title: 'Асхана Арман',
        phone: '(707) 111-22-33',
        extraPhones: ['(701) 555-66-77'],
        sameWhatsApp: false,
        whatsapp: '(705) 999-88-77',
        address: 'ул. Абая, 10',
        is24Hours: false,
        workingHours: 'Пн–Пт 09:00–21:00',
        workDays: [1, 2, 3, 4, 5],
        openHour: 9,
        openMinute: 0,
        closeHour: 21,
        closeMinute: 0,
        hasBreak: true,
        breakStartHour: 13,
        breakStartMinute: 0,
        breakEndHour: 14,
        breakEndMinute: 0,
        deliveryType: 'courier',
        allowChat: false,
        twoGisUrl: 'https://2gis.kz/test',
        instagramUrl: '@arman_cafe',
        tiktokUrl: '@arman_tt',
        tags: 'Халяль, Парковка',
        description: 'Домашняя кухня каждый день',
        paymentMethods: ['Наличные', 'Kaspi QR'],
        photoPaths: ['/tmp/cover1.png', '/tmp/cover2.png'],
        menuItems: [
          DirectoryMenuDraftData(
            item: DirectoryMenuItem(
              id: 'dish_1',
              name: 'Плов',
              category: 'Горячее',
              price: 2000,
              description: 'Узбекский плов',
            ),
            localPhotoPaths: ['/tmp/plov1.png', '/tmp/plov2.png'],
          ),
        ],
        activeTab: 1,
      );

      final encoded = DirectoryDraftService.encodeDraft(original);
      final decoded = DirectoryDraftService.decodeDraft(encoded);

      expect(decoded, isNotNull);
      expect(decoded!.sectionId, 'cafe');
      expect(decoded.subCategory, 'Столовая');
      expect(decoded.city, 'Алматы');
      expect(decoded.title, 'Асхана Арман');
      expect(decoded.phone, '(707) 111-22-33');
      expect(decoded.extraPhones, ['(701) 555-66-77']);
      expect(decoded.sameWhatsApp, isFalse);
      expect(decoded.whatsapp, '(705) 999-88-77');
      expect(decoded.address, 'ул. Абая, 10');
      expect(decoded.workDays, [1, 2, 3, 4, 5]);
      expect(decoded.openHour, 9);
      expect(decoded.closeHour, 21);
      expect(decoded.hasBreak, isTrue);
      expect(decoded.breakStartHour, 13);
      expect(decoded.breakStartMinute, 0);
      expect(decoded.breakEndHour, 14);
      expect(decoded.breakEndMinute, 0);
      expect(decoded.deliveryType, 'courier');
      expect(decoded.allowChat, isFalse);
      expect(decoded.twoGisUrl, 'https://2gis.kz/test');
      expect(decoded.instagramUrl, '@arman_cafe');
      expect(decoded.tiktokUrl, '@arman_tt');
      expect(decoded.tags, 'Халяль, Парковка');
      expect(decoded.description, 'Домашняя кухня каждый день');
      expect(decoded.paymentMethods, ['Наличные', 'Kaspi QR']);
      expect(decoded.photoPaths, ['/tmp/cover1.png', '/tmp/cover2.png']);
      expect(decoded.menuItems.length, 1);
      expect(decoded.menuItems.first.item.name, 'Плов');
      expect(decoded.menuItems.first.localPhotoPaths,
          ['/tmp/plov1.png', '/tmp/plov2.png']);
      expect(decoded.activeTab, 1);
    });

    test('decodeDraft safely returns null on corrupt or empty JSON', () {
      expect(DirectoryDraftService.decodeDraft(null), isNull);
      expect(DirectoryDraftService.decodeDraft(''), isNull);
      expect(DirectoryDraftService.decodeDraft('{broken json'), isNull);
      expect(DirectoryDraftService.decodeDraft('["not", "a", "map"]'), isNull);
      expect(
        DirectoryDraftService.decodeDraft(
          '{"sectionId": "cafe", "city": "Чунджа"}',
        ),
        isNull,
      );
    });
  });

  testWidgets(
      'DirectorySubmitScreen saves on exit, restores fields/photos/menu, and clears draft on confirm',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final tempDir = Directory.systemTemp.createTempSync('dir_draft_test_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final coverFile = File('${tempDir.path}/cover.png')
      ..writeAsBytesSync(_tinyPng);
    final dishFile = File('${tempDir.path}/dish.png')
      ..writeAsBytesSync(_tinyPng);

    // Seed draft containing local cover photo + menu dish with local photo
    await DirectoryDraftService.save(
      DirectoryDraftData(
        sectionId: 'cafe',
        subCategory: 'Кафе',
        city: 'Чунджа',
        title: 'Кафе Восстановленное',
        phone: '(707) 123-45-67',
        address: 'ул. Абылай хана 15',
        is24Hours: true,
        paymentMethods: const ['Наличные', 'Kaspi QR'],
        description: 'Тестовое описание черновика',
        photoPaths: [coverFile.path],
        menuItems: [
          DirectoryMenuDraftData(
            item: const DirectoryMenuItem(
              id: 'm_draft_1',
              name: 'Гуйру лагман',
              category: 'Горячее',
              price: 1900,
            ),
            localPhotoPaths: [dishFile.path],
          ),
        ],
        activeTab: 0,
      ),
    );

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');

    Widget buildSubmit({bool isAdminMode = false}) {
      return ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: DirectorySubmitScreen(
            initialSection: DirectorySection.cafe,
            isAdminMode: isAdminMode,
          ),
        ),
      );
    }

    // Open screen — draft restores immediately
    await tester.pumpWidget(buildSubmit());
    await tester.pumpAndSettle();

    expect(find.text('Кафе Восстановленное'), findsOneWidget);
    expect(find.text('(707) 123-45-67'), findsOneWidget);
    expect(find.text('ул. Абылай хана 15'), findsOneWidget);
    expect(find.byKey(const ValueKey('dir_clear_draft_btn')), findsOneWidget);

    final dishFinder = find.textContaining('Гуйру лагман');
    await tester.scrollUntilVisible(
      dishFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(dishFinder, findsOneWidget);

    // Confirm both restored local cover & dish photos are rendered via FileImage
    final fileImagePaths = tester
        .widgetList<Image>(find.byType(Image))
        .map((img) => img.image)
        .whereType<FileImage>()
        .map((fi) => fi.file.path)
        .toSet();
    expect(fileImagePaths, contains(coverFile.path));
    expect(fileImagePaths, contains(dishFile.path));

    // Verify restored Tab 1 fields & auto-expanded accordions
    await tester.tap(find.text('Дополнительная'));
    await tester.pumpAndSettle();
    expect(find.text('Тестовое описание черновика'), findsOneWidget);
    expect(find.text('Как можно оплатить'), findsOneWidget);
    expect(find.text('Когда вы работаете'), findsOneWidget);

    // Simulate accidental exit & edit on Tab 1 then unmount
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Тестовое описание черновика'),
      'Обновлённое описание',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    // Re-open fresh screen — latest change & activeTab persisted on dispose()
    await tester.pumpWidget(buildSubmit());
    await tester.pumpAndSettle();
    expect(find.text('Обновлённое описание'), findsOneWidget);
    expect(find.byKey(const ValueKey('dir_clear_draft_btn')), findsOneWidget);

    // Tap clear draft button and confirm
    await tester.tap(find.byKey(const ValueKey('dir_clear_draft_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Очистить черновик?'), findsOneWidget);

    await tester.tap(find.text('Очистить'));
    await tester.pumpAndSettle();

    expect(DirectoryDraftService.loadSync(), isNull);
    expect(find.byKey(const ValueKey('dir_clear_draft_btn')), findsNothing);
    expect(find.text('Кафе Восстановленное'), findsNothing);
    expect(find.text('Обновлённое описание'), findsNothing);
  });

  testWidgets(
      'DirectorySubmitScreen with clear-draft AppBar button fits 320x640 at 1.10x in user & admin mode',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');

    await DirectoryDraftService.save(
      const DirectoryDraftData(
        sectionId: 'cafe',
        title: 'Проверка шапки',
      ),
    );

    for (final isAdmin in [false, true]) {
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
              isAdminMode: isAdmin,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('dir_clear_draft_btn')), findsOneWidget);
      expect(
        tester.takeException(),
        isNull,
        reason: 'Overflow with clear draft btn (isAdmin=$isAdmin)',
      );
    }
  });
}
