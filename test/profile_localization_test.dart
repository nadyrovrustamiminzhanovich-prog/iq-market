import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/translations/profile_strings.dart';
import 'package:iqmarket/widgets/profile/profile_menu_section.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildMenu({
    required String lang,
    bool isGuest = false,
    String accType = 'admin',
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ProfileMenuSection(
            isGuest: isGuest,
            isDark: false,
            lang: lang,
            accType: accType,
            themes: const {},
            currentTheme: 'Light',
            primaryColor: const Color(0xFF2864E8),
            surfaceColor: Colors.white,
            txtColor: const Color(0xFF0F172A),
            subtxtColor: const Color(0xFF64748B),
            onOpenSettings: () {},
            onOpenMyAds: () {},
            onOpenSecurityDialog: () {},
            onOpenStore: () {},
            onShowAboutDialog: () {},
          ),
        ),
      ),
    );
  }

  const rawKeys = [
    'personal_data',
    'my_ads',
    'system',
    'admin_panel',
    'info_title',
    'help',
    'legal',
    'rate_app',
    'about',
  ];

  testWidgets('ProfileMenuSection renders Russian labels and no raw English keys',
      (tester) async {
    await tester.pumpWidget(buildMenu(lang: 'Русский'));
    await tester.pumpAndSettle();

    expect(find.text('Личные данные'), findsOneWidget);
    expect(find.text('Мои объявления'), findsOneWidget);
    expect(find.text('Мои сообщения'), findsOneWidget);
    expect(find.text('Избранное'), findsOneWidget);
    expect(find.text('Панель администратора'), findsOneWidget);
    expect(find.text('Помощь и поддержка'), findsOneWidget);
    expect(find.text('Правовая информация'), findsOneWidget);
    expect(find.text('Оценить приложение'), findsOneWidget);
    expect(find.text('О приложении'), findsOneWidget);
    expect(find.text('ЛИЧНЫЕ ДАННЫЕ'), findsOneWidget);
    expect(find.text('СИСТЕМА'), findsOneWidget);
    expect(find.text('ИНФОРМАЦИЯ'), findsOneWidget);

    for (final key in rawKeys) {
      expect(find.text(key), findsNothing);
      expect(find.text(key.toUpperCase()), findsNothing);
    }
  });

  testWidgets('ProfileMenuSection translates to Kazakh', (tester) async {
    await tester.pumpWidget(buildMenu(lang: 'Қазақша'));
    await tester.pumpAndSettle();

    expect(find.text('Жеке мәліметтер'), findsOneWidget);
    expect(find.text('Менің хабарландыруларым'), findsOneWidget);
    expect(find.text('Менің хабарламаларым'), findsOneWidget);
    expect(find.text('Таңдаулы'), findsOneWidget);
    expect(find.text('Әкімшілік панелі'), findsOneWidget);
    expect(find.text('Көмек және қолдау'), findsOneWidget);
    expect(find.text('Құқықтық ақпарат'), findsOneWidget);
    expect(find.text('Қосымшаны бағалау'), findsOneWidget);
    expect(find.text('Қосымша туралы'), findsOneWidget);
    expect(find.text('ЖҮЙЕ'), findsOneWidget);
    expect(find.text('АҚПАРАТ'), findsOneWidget);
  });

  testWidgets('ProfileMenuSection translates to Uyghur', (tester) async {
    await tester.pumpWidget(buildMenu(lang: 'Уйғурчә'));
    await tester.pumpAndSettle();

    expect(find.text('Шәхсий мәлумат'), findsOneWidget);
    expect(find.text('Мениң еланлирим'), findsOneWidget);
    expect(find.text('Мениң учурлирим'), findsOneWidget);
    expect(find.text('Талланған'), findsOneWidget);
    expect(find.text('Администратор панели'), findsOneWidget);
    expect(find.text('Йардәм'), findsOneWidget);
    expect(find.text('Қанунлуқ учүр'), findsOneWidget);
    expect(find.text('Программини баһалаш'), findsOneWidget);
    expect(find.text('Программа һәққидә'), findsOneWidget);
    expect(find.text('СИСТЕМА'), findsOneWidget);
    expect(find.text('УЧУР'), findsOneWidget);
  });

  testWidgets('ProfileMenuSection falls back to Russian for invalid lang "en"',
      (tester) async {
    await tester.pumpWidget(buildMenu(lang: 'en'));
    await tester.pumpAndSettle();

    expect(find.text('Личные данные'), findsOneWidget);
    expect(find.text('Мои объявления'), findsOneWidget);
    expect(find.text('Помощь и поддержка'), findsOneWidget);
    expect(find.text('О приложении'), findsOneWidget);

    for (final key in rawKeys) {
      expect(find.text(key), findsNothing);
      expect(find.text(key.toUpperCase()), findsNothing);
    }
  });

  test('TranslationService guest and profileStrings copy/typo fixes', () {
    expect(TranslationService.t('guest', 'Русский'), 'Гость');
    expect(TranslationService.t('guest', 'Қазақша'), 'Қонақ');
    expect(TranslationService.t('guest', 'Уйғурчә'), 'Меһман');

    expect(profileStrings['copy']?['Русский'], 'Копировать');
    expect(profileStrings['copy']?['Қазақша'], 'Көшіру');
    expect(profileStrings['copy']?['Уйғурчә'], 'Көчүрүш');

    expect(profileStrings['chats']?['Русский'], 'Мои сообщения');
    expect(
      profileStrings['verify_benefit_desc_2']?['Уйғурчә'],
      'Еланлириңиз издәш тизимидә техиму жуқири болиду.',
    );
  });

  test('AppConfigProvider.normalizeLanguage normalizes unsupported codes', () {
    expect(AppConfigProvider.normalizeLanguage('Русский'), 'Русский');
    expect(AppConfigProvider.normalizeLanguage('Қазақша'), 'Қазақша');
    expect(AppConfigProvider.normalizeLanguage('Уйғурчә'), 'Уйғурчә');
    expect(AppConfigProvider.normalizeLanguage('en'), 'Русский');
    expect(AppConfigProvider.normalizeLanguage(''), 'Русский');
    expect(AppConfigProvider.normalizeLanguage(null), 'Русский');
  });
}
