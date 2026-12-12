import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqmarket/models/user_model.dart';

void main() {
  group('UserModel.parseFirestoreDate', () {
    test('parses Timestamp, DateTime, epoch ms and epoch seconds', () {
      final dt = DateTime(2025, 5, 12, 14, 30);
      expect(UserModel.parseFirestoreDate(Timestamp.fromDate(dt)), dt);
      expect(UserModel.parseFirestoreDate(dt), dt);

      final ms = DateTime.utc(2025, 3, 15, 10, 0).millisecondsSinceEpoch;
      expect(
        UserModel.parseFirestoreDate(ms)?.toUtc(),
        DateTime.utc(2025, 3, 15, 10, 0),
      );

      final sec = DateTime.utc(2025, 3, 15, 10, 0).millisecondsSinceEpoch ~/ 1000;
      expect(
        UserModel.parseFirestoreDate(sec)?.toUtc(),
        DateTime.utc(2025, 3, 15, 10, 0),
      );

      expect(UserModel.parseFirestoreDate(0), isNull);
      expect(UserModel.parseFirestoreDate(-100), isNull);
    });

    test('parses ISO-8601, RFC 2822 and serialized Timestamp Map', () {
      expect(
        UserModel.parseFirestoreDate('2025-04-20T08:15:00Z')?.toUtc(),
        DateTime.utc(2025, 4, 20, 8, 15, 0),
      );
      expect(
        UserModel.parseFirestoreDate('Mon, 12 May 2025 14:23:10 GMT')?.toUtc(),
        DateTime.utc(2025, 5, 12, 14, 23, 10),
      );
      expect(
        UserModel.parseFirestoreDate('12 May 2025 14:23:10 UTC')?.toUtc(),
        DateTime.utc(2025, 5, 12, 14, 23, 10),
      );
      expect(
        UserModel.parseFirestoreDate({
          '_seconds': 1747059790,
          '_nanoseconds': 0,
        })?.toUtc(),
        DateTime.fromMillisecondsSinceEpoch(1747059790 * 1000, isUtc: true),
      );
      expect(UserModel.parseFirestoreDate(''), isNull);
      expect(UserModel.parseFirestoreDate('not-a-date'), isNull);
      expect(UserModel.parseFirestoreDate(null), isNull);
    });
  });

  group('UserModel.parseRegistrationDate', () {
    test('checks registrationDate -> createdAt -> created_at -> creationTime priority', () {
      final reg = DateTime(2024, 11, 1);
      final created = DateTime(2025, 1, 1);
      expect(
        UserModel.parseRegistrationDate({
          'registrationDate': Timestamp.fromDate(reg),
          'createdAt': Timestamp.fromDate(created),
        }),
        reg,
      );
      expect(
        UserModel.parseRegistrationDate({
          'createdAt': '2025-02-10T12:00:00Z',
          'created_at': '2024-06-01T12:00:00Z',
        })?.year,
        2025,
      );
      expect(
        UserModel.parseRegistrationDate({
          'created_at': 1717200000,
        })?.toUtc().year,
        2024,
      );
      expect(
        UserModel.parseRegistrationDate({
          'creationTime': 'Mon, 12 May 2025 14:23:10 GMT',
        })?.toUtc(),
        DateTime.utc(2025, 5, 12, 14, 23, 10),
      );
    });

    test('rejects pre-2020 bogus dates and missing values', () {
      expect(
        UserModel.parseRegistrationDate({'registrationDate': DateTime(1970, 1, 1)}),
        isNull,
      );
      expect(
        UserModel.parseRegistrationDate({'registrationDate': '1999-05-01T00:00:00Z'}),
        isNull,
      );
      expect(UserModel.parseRegistrationDate({}), isNull);
      expect(UserModel.parseRegistrationDate(null), isNull);
    });
  });

  group('UserModel.fromMap & formatMemberSince', () {
    test('tracks hasRegistrationDate accurately without faking 2023 or today', () {
      final withoutDate = UserModel.fromMap({'name': 'Ali'}, 'u1');
      expect(withoutDate.hasRegistrationDate, isFalse);

      final withCreatedAt = UserModel.fromMap({
        'name': 'Ali',
        'createdAt': Timestamp.fromDate(DateTime(2025, 2, 14)),
      }, 'u2');
      expect(withCreatedAt.hasRegistrationDate, isTrue);
      expect(withCreatedAt.registrationDate.year, 2025);
      expect(withCreatedAt.registrationDate.month, 2);
      expect(withCreatedAt.registrationDate.day, 14);
    });

    test('formats localized member-since strings and neutral fallback for null', () {
      final date = DateTime(2025, 3, 7);
      expect(UserModel.formatDateDDMMYYYY(date), '07.03.2025');
      expect(
        UserModel.formatMemberSince(date, 'Русский'),
        'На IQ-Market с 07.03.2025 года',
      );
      expect(
        UserModel.formatMemberSince(date, 'Қазақша'),
        '07.03.2025 жылдан бастап IQ-Market-те',
      );
      expect(
        UserModel.formatMemberSince(date, 'Уйғурчә'),
        '07.03.2025-жилдин башлап IQ-Market-тә',
      );

      final fallbackRu = UserModel.formatMemberSince(null, 'Русский');
      expect(fallbackRu, 'Продавец IQ Market');
      expect(fallbackRu.contains('2023'), isFalse);
      expect(
        UserModel.formatMemberSince(null, 'Қазақша'),
        'IQ Market сатушысы',
      );
      expect(
        UserModel.formatMemberSince(null, 'Уйғурчә'),
        'IQ Market сатқучиси',
      );
    });
  });
}
