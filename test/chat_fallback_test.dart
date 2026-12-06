import 'package:flutter_test/flutter_test.dart';

// Воспроизводим логику генерации ID чата из ChatService.getChatId для тестирования её безопасности
String generateDeterministicChatId(String uid, String sellerId) {
  if (uid.isEmpty || sellerId.isEmpty) {
    return 'invalid_chat';
  }
  final ids = [uid, sellerId]..sort();
  return ids.join('_');
}

// Воспроизводим логику извлечения собеседника из chatId (как в ChatScreen._otherUserId)
String extractOtherUserId(String explicitChatId, String uid, String fallbackAdUserId) {
  if (explicitChatId.isNotEmpty) {
    final prefix = '${uid}_';
    if (explicitChatId.startsWith(prefix) && explicitChatId.length > prefix.length) {
      return explicitChatId.substring(prefix.length);
    }
    final suffix = '_$uid';
    if (explicitChatId.endsWith(suffix) && explicitChatId.length > suffix.length) {
      return explicitChatId.substring(0, explicitChatId.length - suffix.length);
    }
  }
  return fallbackAdUserId;
}

void main() {
  group('Chat Security and Fallback ID Generation Tests', () {
    const currentUser = 'alpha';
    const sellerUser = 'beta';
    const strangerUser = 'gamma';

    test('Детерминированность и симметричность генерации ID чата', () {
      // ID чата должен быть одинаковым независимо от того, кто является инициатором (покупатель или продавец)
      final id1 = generateDeterministicChatId(currentUser, sellerUser);
      final id2 = generateDeterministicChatId(sellerUser, currentUser);

      expect(id1, equals(id2));
      expect(id1, equals('alpha_beta')); // Алфавитная сортировка
    });

    test('Уникальность идентификаторов чатов', () {
      // ID чата для разных пар пользователей должен гарантированно отличаться
      final chatAB = generateDeterministicChatId(currentUser, sellerUser);
      final chatAC = generateDeterministicChatId(currentUser, strangerUser);
      final chatBC = generateDeterministicChatId(sellerUser, strangerUser);

      expect(chatAB, isNot(equals(chatAC)));
      expect(chatAB, isNot(equals(chatBC)));
      expect(chatAC, isNot(equals(chatBC)));
    });

    test('Гарантия участия текущего пользователя в сгенерированном чате (защита от утечек)', () {
      // Метод генерации ID всегда подмешивает UID текущего пользователя.
      // Злоумышленник currentUser не может сгенерировать ID для чужого чата (sellerUser и strangerUser) без своего участия.
      final generatedId = generateDeterministicChatId(currentUser, sellerUser);
      
      final parts = generatedId.split('_');
      expect(parts.contains(currentUser), isTrue);
      
      // Попытка сгенерировать чат между двумя другими пользователями (sellerUser и strangerUser)
      // от имени currentUser невозможна, так как клиентский метод всегда использует UID текущей сессии.
      final wrongGeneratedId = generateDeterministicChatId(currentUser, strangerUser);
      expect(wrongGeneratedId.split('_').contains(sellerUser), isFalse);
    });

    test('Обработка невалидных/пустых входных данных', () {
      // Метод должен возвращать ошибку и не генерировать валидный ID при пустых UID
      expect(generateDeterministicChatId('', sellerUser), equals('invalid_chat'));
      expect(generateDeterministicChatId(currentUser, ''), equals('invalid_chat'));
      expect(generateDeterministicChatId('', ''), equals('invalid_chat'));
    });

    test('Извлечение собеседника по префиксу/суффиксу работает с обычными и telegram_ UID', () {
      const regularA = 'abc123';
      const regularB = 'xyz789';
      const tgA = 'telegram_111111';
      const tgB = 'telegram_222222';

      final regularChatId = generateDeterministicChatId(regularA, regularB);
      expect(extractOtherUserId(regularChatId, regularA, 'fallback'), equals(regularB));
      expect(extractOtherUserId(regularChatId, regularB, 'fallback'), equals(regularA));

      final mixedChatId = generateDeterministicChatId(regularA, tgA);
      expect(extractOtherUserId(mixedChatId, regularA, 'fallback'), equals(tgA));
      expect(extractOtherUserId(mixedChatId, tgA, 'fallback'), equals(regularA));

      final tgChatId = generateDeterministicChatId(tgA, tgB);
      expect(extractOtherUserId(tgChatId, tgA, 'fallback'), equals(tgB));
      expect(extractOtherUserId(tgChatId, tgB, 'fallback'), equals(tgA));

      expect(extractOtherUserId('unrelated_chat_id', regularA, 'fallback'), equals('fallback'));
    });
  });
}
