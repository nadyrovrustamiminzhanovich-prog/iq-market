import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_dish_editor_sheet.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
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

  test('DirectoryMenuItem supports 10 photos and legacy photoUrl backward compatibility', () {
    final urls = List.generate(10, (i) => 'https://example.com/dish_$i.jpg');
    final item = DirectoryMenuItem(
      id: 'd1',
      name: 'Лагман',
      category: 'Горячее',
      price: 1800,
      photoUrl: urls.first,
      photoUrls: urls,
    );

    final map = item.toMap();
    expect(map['photoUrl'], urls.first);
    expect(map['photoUrls'], urls);

    final restored = DirectoryMenuItem.fromMap(map);
    expect(restored.allPhotos.length, 10);
    expect(restored.photoUrl, urls.first);
    expect(restored.photoUrls, urls);

    // Legacy document with only photoUrl
    final legacy = DirectoryMenuItem.fromMap({
      'id': 'd_old',
      'name': 'Плов',
      'category': 'Горячее',
      'price': 2000,
      'photoUrl': 'https://example.com/plov.jpg',
    });
    expect(legacy.allPhotos, ['https://example.com/plov.jpg']);
    expect(legacy.photoUrl, 'https://example.com/plov.jpg');
    expect(legacy.photoUrls, ['https://example.com/plov.jpg']);
  });

  testWidgets(
      'DirectoryDishEditorSheet handles 10 photos, remove 1 -> 9/10, zero overflow at 320x640 / 1.10x across RU/KZ/UG',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final tenUrls = List.generate(10, (i) => 'https://example.com/p_$i.jpg');
    final dish = DirectoryMenuItem(
      id: 'dish_10',
      name: 'Шашлык',
      category: 'Шашлык',
      price: 2500,
      photoUrl: tenUrls.first,
      photoUrls: tenUrls,
    );

    for (final lang in ['Русский', 'Қазақша', 'Уйғурчә']) {
      DirectoryDishDraft? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.10),
            ),
            child: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  key: ValueKey('open_$lang'),
                  onPressed: () async {
                    saved = await DirectoryDishEditorSheet.show(
                      ctx,
                      lang: lang,
                      existingDish: dish,
                      maxPhotos: DirectoryDishEditorSheet.maxDishPhotos,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ValueKey('open_$lang')));
      await tester.pumpAndSettle();

      expect(find.text('(10/10)'), findsOneWidget);

      // Remove first photo -> 9/10
      await tester.tap(find.byKey(const ValueKey('dish_photo_remove_0')));
      await tester.pumpAndSettle();

      expect(find.text('(9/10)'), findsOneWidget);

      // Save dish
      final saveFinder =
          find.text(TranslationService.t('dir_dish_save_btn', lang));
      await tester.ensureVisible(saveFinder);
      await tester.pumpAndSettle();
      await tester.tap(saveFinder);
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!.item.allPhotos.length, 9);
      expect(saved!.item.photoUrl, tenUrls[1]);
      expect(saved!.item.photoUrls, tenUrls.sublist(1));
      expect(tester.takeException(), isNull);
    }
  });
}
