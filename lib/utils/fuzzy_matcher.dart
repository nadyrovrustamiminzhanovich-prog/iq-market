import 'package:iqmarket/utils/search_normalizer.dart';

class FuzzyMatcher {
  const FuzzyMatcher._();

  static final RegExp _wordSplitRegExp = RegExp(r'[^a-z0-9а-яёәғқңөұүһіҗ]+');

  /// Главный метод проверки: соответствует ли текст (например, заголовок + описание)
  /// поисковому запросу с учётом опечаток, окончаний, синонимов и транслитерации.
  static bool isMatch(String query, String text) {
    if (query.trim().isEmpty) return true;
    if (text.trim().isEmpty) return false;

    final rawQueryWords = _extractRawWords(query);
    if (rawQueryWords.isEmpty) return true;

    final textWords = _splitIntoNormalizedWords(text);
    if (textWords.isEmpty) return false;

    return rawQueryWords.every((rawQ) {
      final queryVariants = _expandAndStemQueryWord(rawQ);
      return queryVariants.any(
        (qVar) => textWords.any((tWord) => _wordsMatch(qVar, tWord)),
      );
    });
  }

  /// Оценивает релевантность совпадения: точный заголовок > префикс > заголовок
  /// (в т.ч. синонимы/транслит) > характеристики > категория > описание > город.
  static int scoreMatch({
    required String query,
    required String title,
    required String description,
    required String category,
    required String location,
    String extraText = '',
  }) {
    final qLower = query.trim().toLowerCase();
    if (qLower.isEmpty) return 0;

    final titleLower = title.trim().toLowerCase();
    int score = 0;

    if (titleLower == qLower) {
      score += 1000;
    } else if (titleLower.startsWith(qLower)) {
      score += 500;
    } else if (titleLower.contains(qLower)) {
      score += 300;
    }

    if (title.trim().isNotEmpty) {
      if (isMatch(query, title)) {
        score += 220;
      } else {
        final titleWords = _splitIntoNormalizedWords(title);
        if (titleWords.isNotEmpty) {
          for (final rawQ in _extractRawWords(query)) {
            final variants = _expandAndStemQueryWord(rawQ);
            final hitsTitle = variants.any(
              (qVar) => titleWords.any((tWord) => _wordsMatch(qVar, tWord)),
            );
            if (hitsTitle) score += 60;
          }
        }
      }
    }

    if (extraText.trim().isNotEmpty && isMatch(query, extraText)) score += 50;
    if (category.trim().isNotEmpty && isMatch(query, category)) score += 30;
    if (description.trim().isNotEmpty && isMatch(query, description)) score += 20;
    if (location.trim().isNotEmpty && isMatch(query, location)) score += 10;

    return score;
  }

  static List<String> _extractRawWords(String query) {
    final words = query
        .toLowerCase()
        .split(_wordSplitRegExp)
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length > 1 && words.any((w) => w.length >= 2)) {
      return words.where((w) => w.length >= 2).toList();
    }
    return words;
  }

  static Set<String> _expandAndStemQueryWord(String rawWord) {
    final variants = <String>{};
    final stemmedBase = _normalizeAndStem(rawWord);
    if (stemmedBase.isNotEmpty) variants.add(stemmedBase);

    for (final v in SearchNormalizer.expandWord(rawWord)) {
      final stemmed = _normalizeAndStem(v);
      if (stemmed.isNotEmpty) variants.add(stemmed);
    }
    return variants;
  }

  static bool _wordsMatch(String qVar, String tWord) {
    if (tWord == qVar) return true;
    if (qVar.length >= 2 && tWord.startsWith(qVar)) return true;
    if (qVar.length >= 3 && tWord.contains(qVar)) return true;
    // Обратный префикс только для длинных основ (>= 4 букв), чтобы предлоги
    // вроде "в", "с", "и", "на", "по" никогда не матчили длинные слова.
    if (tWord.length >= 4 && qVar.startsWith(tWord)) return true;

    final threshold = _getEditDistanceThreshold(qVar.length);
    if (threshold > 0 &&
        tWord.length >= 3 &&
        (qVar.length - tWord.length).abs() <= threshold) {
      if (_levenshtein(qVar, tWord) <= threshold) {
        return true;
      }
    }
    return false;
  }

  /// Разбивает строку на нормализованные основы слов
  static List<String> _splitIntoNormalizedWords(String input) {
    return input
        .toLowerCase()
        .split(_wordSplitRegExp)
        .map((w) => _normalizeAndStem(w))
        .where((w) => w.isNotEmpty)
        .toList();
  }

  /// Нормализует буквы и удаляет окончания (стемминг)
  static String _normalizeAndStem(String word) {
    if (word.isEmpty) return '';

    // 1. Нормализация похожих звуков и букв
    String w = word
        .replaceAll('ё', 'е')
        .replaceAll('ц', 'с') // "матрац" -> "матрас"
        .replaceAll('й', 'и')
        .replaceAll('і', 'и') // казахская мягкая "і" -> "и"
        .replaceAll('ә', 'а')
        .replaceAll('ө', 'о')
        .replaceAll('ү', 'у')
        .replaceAll('ұ', 'у');

    // 2. Усечение окончаний множественного числа (казахский)
    final kzPlural = RegExp(r'(лар|лер|дар|дер|тар|тер)$');
    w = _stripSuffix(w, kzPlural);

    // 3. Усечение падежных окончаний и множественного числа (русский)
    final ruAdj = RegExp(r'(ому|ему|ыми|ими|ого|его|ыми|ое|ее|ая|яя|ых|их|ым|им|ую|юю|ой|ей|ый|ий)$');
    w = _stripSuffix(w, ruAdj);

    final ruNoun = RegExp(r'(ами|ями|ов|ев|ей|ам|ям|ах|ях|ом|ем|ой|ей|ью|а|я|у|ю|е|о|ы|и|ь)$');
    w = _stripSuffix(w, ruNoun);

    return w;
  }

  static String _stripSuffix(String word, RegExp suffix) {
    final stripped = word.replaceFirst(suffix, '');
    return stripped.isEmpty ? word : stripped;
  }

  /// Возвращает допустимый порог опечаток в зависимости от длины слова
  static int _getEditDistanceThreshold(int wordLength) {
    if (wordLength <= 3) return 0; // Для коротких слов опечатки не допускаются
    if (wordLength <= 5) return 1; // 1 опечатка ("телефон" vs "телефо")
    return 2; // 2 опечатки/перестановки ("матрас" vs "мтарас")
  }

  /// Вычисляет редакционное расстояние Левенштейна между двумя словами
  static int _levenshtein(String s1, String s2) {
    if (s1 == s2) return 0;
    if (s1.isEmpty) return s2.length;
    if (s2.isEmpty) return s1.length;

    final charCodes1 = s1.codeUnits;
    final charCodes2 = s2.codeUnits;

    final len1 = charCodes1.length;
    final len2 = charCodes2.length;

    List<int> prevRow = List<int>.generate(len2 + 1, (i) => i);
    List<int> currRow = List<int>.filled(len2 + 1, 0);

    for (int i = 0; i < len1; i++) {
      currRow[0] = i + 1;
      for (int j = 0; j < len2; j++) {
        final cost = (charCodes1[i] == charCodes2[j]) ? 0 : 1;
        currRow[j + 1] = _min3(
          currRow[j] + 1,
          prevRow[j + 1] + 1,
          prevRow[j] + cost,
        );
      }
      final temp = prevRow;
      prevRow = currRow;
      currRow = temp;
    }

    return prevRow[len2];
  }

  static int _min3(int a, int b, int c) {
    int m = a < b ? a : b;
    return m < c ? m : c;
  }
}
