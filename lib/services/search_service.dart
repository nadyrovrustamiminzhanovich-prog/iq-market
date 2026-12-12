import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:iqmarket/data/category_data.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/services/analytics_service.dart';
import 'package:iqmarket/services/network_service.dart';
import 'package:iqmarket/utils/fuzzy_matcher.dart';
import 'package:iqmarket/utils/search_normalizer.dart';

/// Кросс-языковой поиск объявлений (RU/KZ/UG/EN + транслитерация + опечатки + характеристики).
///
/// Отдельный от [AdService.getActiveAdsPaginated] путь — тот остаётся
/// нетронутым как постоянная страховочная сетка на случай ошибки здесь
/// (см. wiring в home_screen.dart: try/catch + [SearchService.enabled]).
class SearchService {
  const SearchService._();

  /// Ручной аварийный выключатель — при подозрении на проблему можно
  /// откатиться на старое поведение поиска без отката остального диффа.
  static bool enabled = true;

  static CollectionReference get _adsCollection =>
      FirebaseFirestore.instance.collection('ads');

  static final RegExp _wordSplitRegExp =
      RegExp(r'[^a-z0-9а-яёәғқңөұүһіҗ]+');

  static const List<String> _searchableExtraKeys = [
    'carBrand',
    'carModel',
    'carYear',
    'carBody',
    'carTransmission',
    'carDrive',
    'carFuel',
    'carColor',
    'reRooms',
    'reFloor',
    'reArea',
    'malBreed',
    'malWeight',
  ];

  /// Собирает переводы категории/подкатегории и характеристики товара (Авто, Недвижимость и т.д.)
  /// в единую строку для поиска и скоринга.
  static String buildExtraSearchText(AdModel ad) {
    final parts = <String>[];

    for (final cat in CategoryData.categories) {
      if (cat.id == ad.category) {
        parts.add('${cat.ru} ${cat.kz} ${cat.ug}');
        final subId = ad.extraFields?['subCategory']?.toString();
        if (subId != null && subId.isNotEmpty && cat.subCategories != null) {
          for (final sub in cat.subCategories!) {
            if (sub.id == subId) {
              parts.add('${sub.ru} ${sub.kz} ${sub.ug}');
              break;
            }
          }
        }
        break;
      }
    }

    final extra = ad.extraFields;
    if (extra != null) {
      for (final key in _searchableExtraKeys) {
        final val = extra[key]?.toString().trim() ?? '';
        if (val.isNotEmpty) parts.add(val);
      }
    }

    return parts.join(' ');
  }

  static Future<List<AdModel>> search({
    required String query,
    String? category,
    String? city,
    String sortBy = 'newest',
    int limit = 100,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];

    unawaited(AnalyticsService.logSearch(cleanQuery));

    await SearchNormalizer.ensureLoaded();

    final isOffline = await NetworkService.isOffline();
    final queryTokens = _buildQueryTokens(cleanQuery);
    final Map<String, AdModel> candidatesMap = {};

    if (queryTokens.isNotEmpty) {
      try {
        Query indexedQuery = _adsCollection
            .where('active', isEqualTo: true)
            .where('status', isEqualTo: 'active');
        if (category != null && category.isNotEmpty) {
          indexedQuery = indexedQuery.where('category', isEqualTo: category);
        }
        if (city != null && city.isNotEmpty) {
          indexedQuery = indexedQuery.where('location', isEqualTo: city);
        }
        indexedQuery = indexedQuery.where('searchKeywords', arrayContainsAny: queryTokens);

        final snap = await indexedQuery.limit(200).get(
              GetOptions(source: isOffline ? Source.cache : Source.serverAndCache),
            );
        for (final doc in snap.docs) {
          final ad = AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
          candidatesMap[ad.id] = ad;
        }
      } catch (e) {
        debugPrint('[SearchService] searchKeywords query failed (index still building?): $e');
      }
    }

    // Фолбэк: мало совпадений по индексу — добираем из последних активных объявлений
    // и фильтруем через обновлённый FuzzyMatcher.
    if (candidatesMap.length < 20) {
      try {
        Query recentQuery = _adsCollection
            .where('active', isEqualTo: true)
            .where('status', isEqualTo: 'active');
        if (category != null && category.isNotEmpty) {
          recentQuery = recentQuery.where('category', isEqualTo: category);
        }
        if (city != null && city.isNotEmpty) {
          recentQuery = recentQuery.where('location', isEqualTo: city);
        }
        recentQuery = recentQuery.orderBy('timestamp', descending: true);

        final snap = await recentQuery.limit(200).get(
              GetOptions(source: isOffline ? Source.cache : Source.serverAndCache),
            );
        for (final doc in snap.docs) {
          final ad = AdModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
          candidatesMap[ad.id] = ad;
        }
      } catch (e) {
        debugPrint('[SearchService] fallback recent-ads scan failed: $e');
      }
    }

    return filterAndRankCandidates(
      candidatesMap.values,
      cleanQuery,
      sortBy: sortBy,
      limit: limit,
    );
  }

  /// Чистая фильтрация и ранжирование кандидатов (также используется напрямую в unit-тестах).
  static List<AdModel> filterAndRankCandidates(
    Iterable<AdModel> candidates,
    String query, {
    String sortBy = 'newest',
    int limit = 100,
  }) {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return const [];

    final List<AdModel> results = [];
    final Map<String, int> scores = {};

    for (final ad in candidates) {
      final extraText = buildExtraSearchText(ad);
      final haystack = '${ad.title} ${ad.description} ${ad.category} ${ad.location} $extraText';
      if (FuzzyMatcher.isMatch(cleanQuery, haystack)) {
        results.add(ad);
        if (sortBy != 'oldest') {
          scores[ad.id] = FuzzyMatcher.scoreMatch(
            query: cleanQuery,
            title: ad.title,
            description: ad.description,
            category: ad.category,
            location: ad.location,
            extraText: extraText,
          );
        }
      }
    }

    if (sortBy == 'oldest') {
      results.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    } else {
      results.sort((a, b) {
        final scoreCmp = (scores[b.id] ?? 0).compareTo(scores[a.id] ?? 0);
        if (scoreCmp != 0) return scoreCmp;
        return b.timestamp.compareTo(a.timestamp);
      });
    }

    return results.take(limit).toList();
  }

  /// Строит ≤10 токенов для Firestore arrayContainsAny (жёсткий лимит
  /// Firestore). Раздаёт бюджет "по кругу" — сперва по одному токену на
  /// каждое слово запроса, и только затем добирает синонимы/транслитерацию,
  /// чтобы многословный запрос не тратил весь лимит на первое слово.
  static List<String> _buildQueryTokens(String query) {
    final words = query
        .toLowerCase()
        .split(_wordSplitRegExp)
        .where((w) => w.length >= 2)
        .toSet()
        .toList();
    if (words.isEmpty) return const [];

    final Map<String, List<String>> expansions = {
      for (final w in words) w: SearchNormalizer.expandWord(w).toList(),
    };

    final List<String> result = [];
    int round = 0;
    bool anyRemaining = true;
    while (result.length < 10 && anyRemaining) {
      anyRemaining = false;
      for (final w in words) {
        final variants = expansions[w]!;
        if (round < variants.length) {
          anyRemaining = true;
          final token = variants[round];
          if (!result.contains(token)) {
            result.add(token);
            if (result.length == 10) break;
          }
        }
      }
      round++;
    }
    return result;
  }
}
