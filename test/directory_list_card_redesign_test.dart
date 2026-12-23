import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_list_screen.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

DirectoryItemModel _narminaItem({
  String id = 'dir_narmina',
  String description = 'Восточная Европейская кухня',
  String workingHours = 'Ежедневно, 09:00 – 22:00',
  bool is24Hours = false,
  double ratingAvg = 4.9,
  int reviewsCount = 15,
}) =>
    DirectoryItemModel(
      id: id,
      section: DirectorySection.cafe,
      subCategory: 'Кафе',
      title: 'Нармина',
      description: description,
      city: 'Чунджа',
      address: 'Аль-Фараби 152',
      phone: '+77001112233',
      whatsapp: '+77001112233',
      workingHours: workingHours,
      is24Hours: is24Hours,
      deliveryType: 'free',
      twoGisUrl: 'https://2gis.kz/almaty',
      photos: const [],
      tags: const ['Халяль', 'Кабинки'],
      paymentMethods: const ['Наличные', 'Kaspi QR'],
      menuItems: const [
        DirectoryMenuItem(
          id: 'm1',
          name: 'Лагман',
          category: 'Горячее',
          price: 1500,
        ),
      ],
      status: 'approved',
      authorId: 'user_1',
      isVerified: true,
      ratingAvg: ratingAvg,
      reviewsCount: reviewsCount,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 10),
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

  testWidgets('DirectoryListScreen card matches Image 1 redesign cleanly',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: DirectoryListScreen(
            section: DirectorySection.cafe,
            initialItems: [_narminaItem()],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Нармина'), findsOneWidget);
    expect(find.text('Восточная Европейская кухня'), findsOneWidget);
    expect(find.text('Ежедневно, 09:00 – 22:00'), findsOneWidget);
    expect(find.text('Аль-Фараби 152 • Чунджа'), findsOneWidget);
    expect(
      find.text(TranslationService.translateDeliveryLabel('free', 'Русский', compact: true)),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    expect(find.text('4.9'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Позвонить'), findsOneWidget);
    expect(find.text('2GIS'), findsOneWidget);
    // Do NOT show clutter tags or verified checkmark
    expect(find.byIcon(Icons.verified_rounded), findsNothing);
    expect(find.text('Халяль'), findsNothing);
    expect(find.text('Kaspi QR'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Empty description falls back to localized subCategory and hides 0-rating star',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = AppConfigProvider(useFirebase: false);
    config.setLanguage('Русский');

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: DirectoryListScreen(
            section: DirectorySection.cafe,
            initialItems: [
              _narminaItem(
                id: 'dir_uyut',
                description: '',
                workingHours: 'Ежедневно, 09:00 – 21:00',
                ratingAvg: 0.0,
                reviewsCount: 0,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Appears in filter chip + subtitle fallback
    expect(find.text('Кафе'), findsNWidgets(2));
    expect(find.text('Ежедневно, 09:00 – 21:00'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Redesigned card has zero overflow at 320x640 / 1.10x across RU/KZ/UG',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final lang in ['Русский', 'Қазақша', 'Уйғурчә']) {
      final config = AppConfigProvider(useFirebase: false);
      config.setLanguage(lang);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppConfigProvider>.value(
          value: config,
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.10),
              ),
              child: DirectoryListScreen(
                key: ValueKey('dir_list_$lang'),
                section: DirectorySection.cafe,
                initialItems: [
                  _narminaItem(id: 'narmina_$lang'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Нармина'), findsOneWidget);
      expect(find.text(TranslationService.t('dir_whatsapp', lang)), findsOneWidget);
      expect(find.text(TranslationService.t('dir_call', lang)), findsOneWidget);
      expect(find.text(TranslationService.t('dir_2gis', lang)), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
