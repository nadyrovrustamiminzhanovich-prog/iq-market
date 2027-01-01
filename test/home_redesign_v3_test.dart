import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/data/category_data.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/widgets/category_3d_icon.dart';
import 'package:iqmarket/widgets/home/categories_home.dart';
import 'package:iqmarket/widgets/home/home_promo_banner.dart';
import 'package:iqmarket/widgets/home/home_tab_switcher.dart';
import 'package:iqmarket/widgets/home/popular_organizations_home.dart';
import 'package:iqmarket/widgets/home/search_bar_home.dart';
import 'package:iqmarket/widgets/home/useful_nearby_home.dart';
import 'package:iqmarket/widgets/post_ad/category_selector.dart';
import 'package:iqmarket/widgets/whatsapp_icon.dart';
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

  testWidgets('HomeTabSwitcher switches tabs and fits 320px/390px RU/KZ/UG at 1.10x',
      (tester) async {
    int selected = 0;

    for (final width in const [320.0, 390.0]) {
      await tester.binding.setSurfaceSize(Size(width, 640));
      for (final lang in const ['Русский', 'Қазақша', 'Уйғурчә']) {
        selected = 0;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQueryData(
                size: Size(width, 640),
                textScaler: const TextScaler.linear(1.10),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: StatefulBuilder(
                  builder: (context, setState) => HomeTabSwitcher(
                    selectedIndex: selected,
                    lang: lang,
                    onChanged: (idx) => setState(() => selected = idx),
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
          reason: 'Overflow on HomeTabSwitcher width=$width lang=$lang',
        );

        await tester.tap(find.byIcon(Icons.location_on_rounded));
        await tester.pumpAndSettle();
        expect(selected, 1);
      }
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('HomePromoBanner ads & usefulNearby fire onTap without overflow',
      (tester) async {
    int adsTaps = 0;
    int usefulTaps = 0;

    for (final width in const [320.0, 390.0]) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      for (final lang in const ['Русский', 'Қазақша', 'Уйғурчә']) {
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQueryData(
                size: Size(width, 800),
                textScaler: const TextScaler.linear(1.10),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    HomePromoBanner.ads(
                      lang: lang,
                      onTap: () => adsTaps++,
                    ),
                    const SizedBox(height: 12),
                    HomePromoBanner.usefulNearby(
                      lang: lang,
                      onTap: () => usefulTaps++,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow on HomePromoBanner width=$width lang=$lang',
        );
        if (lang == 'Русский') {
          expect(find.text('Подать объявление бесплатно'), findsOneWidget);
          expect(find.text('Разместить'), findsOneWidget);
          expect(find.text('Разместить объявление'), findsNothing);
          expect(find.text('Услуги и организации рядом'), findsOneWidget);
          expect(find.text('Найдите кафе или сервис'), findsOneWidget);
          expect(find.text('Добавить'), findsOneWidget);
          expect(find.text('Добавить организацию'), findsNothing);
          expect(find.text('Найдите мастера, кафе или сервис'), findsNothing);
        }
      }
    }

    await tester.tap(find.byType(HomePromoBanner).first);
    await tester.tap(find.byType(HomePromoBanner).last);
    expect(adsTaps, 1);
    expect(usefulTaps, 1);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'Monochrome blue CategoriesHome and headerless UsefulNearbyHome fit 320px/390px RU/KZ/UG at 1.10x',
      (tester) async {
    final config = AppConfigProvider(useFirebase: false);

    for (final width in const [320.0, 390.0]) {
      await tester.binding.setSurfaceSize(Size(width, 844));
      for (final lang in const ['Русский', 'Қазақша', 'Уйғурчә']) {
        config.setLanguage(lang);
        await tester.pumpWidget(
          ChangeNotifierProvider<AppConfigProvider>.value(
            value: config,
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 844),
                  textScaler: const TextScaler.linear(1.10),
                ),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      CategoriesHome(
                        monochromeBlue: true,
                        onCategorySelected: (_) {},
                        onTaxiTap: () {},
                      ),
                      const SizedBox(height: 16),
                      UsefulNearbyHome(
                        showHeader: false,
                        monochromeBlue: true,
                        singleLineTitles: true,
                        onSectionTap: (_) {},
                        onAddTap: () {},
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
          reason: 'Overflow on blue grids width=$width lang=$lang',
        );

        final expectedTileHeight = width < 360 ? 88.0 : 94.0;
        final catTileFinder = find.descendant(
          of: find.byType(CategoriesHome),
          matching: find.byType(AnimatedContainer),
        );
        expect(catTileFinder, findsNWidgets(CategoryData.categories.length + 1));
        for (int i = 0; i < catTileFinder.evaluate().length; i++) {
          final box = catTileFinder.evaluate().elementAt(i).widget as AnimatedContainer;
          final dec = box.decoration as BoxDecoration;
          if (i < CategoryData.categories.length) {
            expect(dec.color, const Color(0xFFF1F5FD));
            expect(dec.borderRadius, BorderRadius.circular(16));
            expect(
              dec.border,
              Border.all(color: const Color(0xFFE4ECF8), width: 1),
            );
          } else {
            expect(dec.gradient, isA<LinearGradient>());
            expect(dec.borderRadius, BorderRadius.circular(16));
          }
          expect(tester.getSize(find.byWidget(box)).height, expectedTileHeight);
        }

        final expectedDirTileHeight = width < 360 ? 92.0 : 102.0;
        final dirTileFinder = find.descendant(
          of: find.byType(UsefulNearbyHome),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).gradient is LinearGradient &&
                ((w.decoration as BoxDecoration).gradient as LinearGradient)
                        .colors
                        .length ==
                    2 &&
                ((w.decoration as BoxDecoration).gradient as LinearGradient)
                        .colors
                        .first ==
                    const Color(0xFFFFFFFF) &&
                ((w.decoration as BoxDecoration).gradient as LinearGradient)
                        .colors
                        .last ==
                    const Color(0xFFF6F8FC),
          ),
        );
        expect(dirTileFinder, findsNWidgets(6));
        for (final el in dirTileFinder.evaluate()) {
          final box = el.widget as Container;
          final dec = box.decoration as BoxDecoration;
          expect(dec.borderRadius, BorderRadius.circular(18));
          expect(
            dec.border,
            Border.all(color: const Color(0xFFE2E8F0), width: 1),
          );
          expect(
            tester.getSize(find.byWidget(box)).height,
            expectedDirTileHeight,
          );
        }

        final allImages = find.byType(Image);
        expect(
          allImages,
          findsNWidgets(CategoryData.categories.length + 1 + 6),
        );
        for (final el in allImages.evaluate()) {
          final img = el.widget as Image;
          expect(img.filterQuality, FilterQuality.high);
          expect(img.fit, BoxFit.contain);
        }
      }
    }

    // Headerless single-line UsefulNearbyHome shows flat titles on Page 0
    // and Hotels / Flowers / Все категории on Page 1 after swiping
    config.setLanguage('Русский');
    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: Scaffold(
            body: UsefulNearbyHome(
              showHeader: false,
              monochromeBlue: true,
              singleLineTitles: true,
              onSectionTap: (_) {},
              onAddTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Полезное рядом'), findsNothing);
    expect(find.text('Еда'), findsOneWidget);
    expect(find.text('Базы отдыха'), findsOneWidget);
    expect(find.byKey(const ValueKey('useful_nearby_dot_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('useful_nearby_dot_1')), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('Гостиницы'), findsOneWidget);
    expect(find.text('Цветы и подарки'), findsOneWidget);
    expect(find.text('Все категории'), findsOneWidget);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'PopularOrganizationsHome renders 1-column cards and fires callbacks',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final now = DateTime(2026, 12, 23);
    final items = [
      DirectoryItemModel(
        id: 'org_1',
        section: DirectorySection.cafe,
        subCategory: 'Кафе',
        title: 'Кафе «Арай»',
        city: 'Чунджа',
        address: 'Ул. Абая',
        phone: '+77001112233',
        whatsapp: '+77001112233',
        workingHours: '09:00–23:00',
        ratingAvg: 4.8,
        reviewsCount: 12,
        authorId: 'u1',
        status: 'approved',
        createdAt: now,
        updatedAt: now,
      ),
      DirectoryItemModel(
        id: 'org_2',
        section: DirectorySection.medicine,
        subCategory: 'Аптека',
        title: 'Аптека №1',
        city: 'Чунджа',
        is24Hours: true,
        ratingAvg: 0.0,
        authorId: 'u2',
        status: 'approved',
        createdAt: now,
        updatedAt: now,
      ),
    ];

    DirectoryItemModel? tapped;
    bool viewedAll = false;

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.10),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PopularOrganizationsHome(
              items: items,
              isLoading: false,
              lang: 'Русский',
              onRetry: () {},
              onAddTap: () {},
              onItemTap: (item) => tapped = item,
              onViewAllTap: () => viewedAll = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Популярные организации'), findsOneWidget);
    expect(find.text('Кафе «Арай»'), findsOneWidget);
    expect(find.text('4.8'), findsOneWidget);
    expect(find.text('Позвонить'), findsOneWidget);
    expect(find.byType(WhatsAppIcon), findsOneWidget);
    expect(find.text('Аптека №1'), findsOneWidget);
    expect(find.text('Открыто'), findsWidgets);
    // Do NOT fake a star/rating when ratingAvg is 0
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Кафе «Арай»'));
    await tester.pumpAndSettle();
    expect(tapped?.id, 'org_1');

    await tester.tap(find.text('Все'));
    await tester.pumpAndSettle();
    expect(viewedAll, isTrue);
  });

  testWidgets(
      'CategoriesHome sheet and CategorySelector show 3D icons without overflow at 320x640/1.10x',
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
          home: Scaffold(
            body: Column(
              children: [
                CategoriesHome(
                  monochromeBlue: true,
                  onCategorySelected: (_) {},
                  onTaxiTap: () {},
                ),
                const SizedBox(height: 16),
                CategorySelector(
                  categories: CategoryData.categories,
                  selectedCategoryId: 'Авто',
                  onCategorySelected: (_) {},
                  onSubCategorySelected: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Category3dIcon), findsWidgets);
    expect(tester.takeException(), isNull);

    // Open Home "Все категории" sheet at end of horizontal carousel
    final allCatsEndTile = find.descendant(
      of: find.byType(CategoriesHome),
      matching: find.text('Все категории'),
    );
    await tester.ensureVisible(allCatsEndTile);
    await tester.pumpAndSettle();
    await tester.tap(allCatsEndTile);
    await tester.pumpAndSettle();
    expect(find.text('Все категории'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    // Open Post Ad "Все категории" sheet
    await tester.tap(find.text('Все категории').first);
    await tester.pumpAndSettle();
    expect(find.text('Авто'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SearchBarHome renders custom hint and fires all callbacks',
      (tester) async {
    final config = AppConfigProvider(useFirebase: false);
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    int micTaps = 0;
    int filterTaps = 0;
    String? changed;
    String? submitted;

    await tester.pumpWidget(
      ChangeNotifierProvider<AppConfigProvider>.value(
        value: config,
        child: MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: SearchBarHome(
                controller: controller,
                hintText: 'Поиск в Полезном',
                onChanged: (v) => changed = v,
                onSubmitted: (v) => submitted = v,
                onMicTap: () => micTaps++,
                onFilterTap: () => filterTaps++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Поиск в Полезном'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Кафе');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(changed, 'Кафе');
    expect(submitted, 'Кафе');

    final iconButtons = find.byType(IconButton);
    // When non-empty: close, mic, filter
    await tester.tap(iconButtons.at(1));
    await tester.tap(iconButtons.at(2));
    expect(micTaps, 1);
    expect(filterTaps, 1);
  });
}
