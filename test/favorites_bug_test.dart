import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/screens/favorites_screen.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/user_service.dart';

void main() {
  AdModel makeAd(String id, String title) {
    return AdModel(
      id: id,
      title: title,
      description: 'Описание',
      price: 10000,
      category: 'Электроника',
      images: const [],
      userId: 'seller_1',
      userName: 'Продавец',
      userEmail: 'seller@example.com',
      timestamp: DateTime(2026, 12, 12),
      location: 'Чунджа',
    );
  }

  setUp(() async {
    UserService.mockUid = 'regular_user_1';
    SharedPreferences.setMockInitialValues({
      'favorites_regular_user_1': ['ad_1'],
    });
    await StorageService.init();
  });

  tearDown(() {
    UserService.mockUid = null;
  });

  Widget wrapFavorites({
    required AppConfigProvider config,
    required Future<List<AdModel>> Function(List<String> ids) adsLoader,
  }) {
    return ChangeNotifierProvider<AppConfigProvider>.value(
      value: config,
      child: MaterialApp(
        home: FavoritesScreen(
          lang: 'Русский',
          themes: const {},
          currentTheme: 'Light',
          onShowDetails: (_) {},
          adsLoader: adsLoader,
        ),
      ),
    );
  }

  group('FavoritesScreen & AppConfigProvider regression tests', () {
    testWidgets(
      'adding a 2nd favorite while previous fetch is in-flight does NOT wipe the 2nd favorite',
      (tester) async {
        final config = AppConfigProvider(useFirebase: false);
        final completer1 = Completer<List<AdModel>>();
        final completer2 = Completer<List<AdModel>>();
        int callCount = 0;

        await tester.pumpWidget(
          wrapFavorites(
            config: config,
            adsLoader: (ids) {
              callCount++;
              if (callCount == 1) return completer1.future;
              return completer2.future;
            },
          ),
        );
        // Пост-фрейм запускает загрузку для ['ad_1']
        await tester.pump();
        expect(callCount, 1);

        // Пользователь ставит лайк 2-му товару до завершения 1-го запроса
        await config.toggleFavorite('ad_2');
        await tester.pump();
        expect(config.favoriteIds, containsAll(['ad_1', 'ad_2']));
        expect(callCount, 2);

        // Завершается старый запрос №1 (вернул только [ad_1]) — ad_2 НЕ должен удалиться!
        completer1.complete([makeAd('ad_1', 'Товар 1')]);
        await tester.pump();
        await tester.pump();
        expect(config.favoriteIds, containsAll(['ad_1', 'ad_2']));

        // Завершается актуальный запрос №2
        completer2.complete([makeAd('ad_1', 'Товар 1'), makeAd('ad_2', 'Товар 2')]);
        await tester.pumpAndSettle();

        expect(config.favoriteIds, {'ad_1', 'ad_2'});
        expect(find.text('Товар 1'), findsOneWidget);
        expect(find.text('Товар 2'), findsOneWidget);
      },
    );

    testWidgets(
      'network error while loading favorites never deletes saved favoriteIds',
      (tester) async {
        final config = AppConfigProvider(useFirebase: false);

        await tester.pumpWidget(
          wrapFavorites(
            config: config,
            adsLoader: (ids) async {
              throw Exception('Simulated network timeout');
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(config.favoriteIds, {'ad_1'});
        expect(find.text('Не удалось загрузить избранное'), findsOneWidget);
        expect(find.text('Повторить'), findsOneWidget);
      },
    );

    testWidgets(
      'genuinely deleted ad is cleaned up via idempotent removeFavorites without touching active ones',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'favorites_regular_user_1': ['ad_1', 'ad_dead'],
        });
        await StorageService.init();
        final config = AppConfigProvider(useFirebase: false);

        await tester.pumpWidget(
          wrapFavorites(
            config: config,
            adsLoader: (ids) async => [makeAd('ad_1', 'Живой товар')],
          ),
        );
        await tester.pumpAndSettle();

        expect(config.favoriteIds, {'ad_1'});
        expect(find.text('Живой товар'), findsOneWidget);

        // Повторный вызов removeFavorites идемпотентен (не инвертирует как toggleFavorite)
        await config.removeFavorites(['ad_dead']);
        expect(config.favoriteIds, {'ad_1'});
      },
    );
  });
}
