import 'package:flutter_test/flutter_test.dart';
import 'package:iqmarket/data/category_data.dart';
import 'package:iqmarket/services/category_auto_detector.dart';

void main() {
  group('CategoryData backwards compatibility', () {
    test('Все 14 категорий и 43 прежних подкатегории сохранены без изменений ID', () {
      const legacyMap = <String, List<String>>{
        'Авто': ['cars', 'trucks', 'moto', 'special', 'parts', 'tires'],
        'Электроника': ['phones', 'computers', 'appliances'],
        'Малбазар': ['cattle', 'sheep', 'horses', 'birds'],
        'Продукты': ['veggies', 'fruits', 'dairy', 'meat', 'bread', 'sweets', 'honey'],
        'Одежда': ['men', 'women', 'kids'],
        'Услуги': ['repair', 'transport', 'beauty', 'education'],
        'Работа': ['vacancies', 'resumes'],
        'Дом и Сад': ['furniture', 'garden', 'repair'],
        'Детский мир': ['toys', 'strollers'],
        'Недвижимость': ['apartments', 'houses', 'land', 'commercial'],
        'Сельхоз и Корма': ['feed', 'machinery'],
        'Стройматериалы': ['lumber', 'cement', 'metal'],
        'Отдам даром': [],
        'Другое': [],
      };

      expect(CategoryData.categories.length, equals(16));
      for (final entry in legacyMap.entries) {
        final cat = CategoryData.findCategory(entry.key);
        expect(cat, isNotNull, reason: 'Missing category ${entry.key}');
        for (final subId in entry.value) {
          expect(
            CategoryData.findSubCategory(entry.key, subId),
            isNotNull,
            reason: 'Missing legacy subcategory ${entry.key} -> $subId',
          );
        }
      }
    });
  });

  group('CategoryAutoDetector — автовыбор по заголовку для посёлка (RU/KZ/UG)', () {
    test('Авто и подкатегории', () {
      final camry = CategoryAutoDetector.detect('Продам Toyota Camry 50');
      expect(camry?.categoryId, equals('Авто'));
      expect(camry?.subCategoryId, equals('cars'));

      final tires = CategoryAutoDetector.detect('Титанки R16 зимние шины');
      expect(tires?.categoryId, equals('Авто'));
      expect(tires?.subCategoryId, equals('tires'));

      final gazelle = CategoryAutoDetector.detect('Газель бортовая продам');
      expect(gazelle?.categoryId, equals('Авто'));
      expect(gazelle?.subCategoryId, equals('trucks'));
    });

    test('Электроника и новые подкатегории', () {
      final phone = CategoryAutoDetector.detect('Айфон 15 Про 256гб');
      expect(phone?.categoryId, equals('Электроника'));
      expect(phone?.subCategoryId, equals('phones'));

      final tv = CategoryAutoDetector.detect('Телевизор Samsung Smart TV');
      expect(tv?.categoryId, equals('Электроника'));
      expect(tv?.subCategoryId, equals('tv_audio'));

      final fridge = CategoryAutoDetector.detect('Холодильник и стиралка б/у');
      expect(fridge?.categoryId, equals('Электроника'));
      expect(fridge?.subCategoryId, equals('appliances'));
    });

    test('МалБазар и питомцы', () {
      final sheep = CategoryAutoDetector.detect('Қой сатылады семіз');
      expect(sheep?.categoryId, equals('Малбазар'));
      expect(sheep?.subCategoryId, equals('sheep'));

      final cattle = CategoryAutoDetector.detect('Сауын сиыр бұзауымен');
      expect(cattle?.categoryId, equals('Малбазар'));
      expect(cattle?.subCategoryId, equals('cattle'));

      final dog = CategoryAutoDetector.detect('Щенок алабая 2 месяца');
      expect(dog?.categoryId, equals('Малбазар'));
      expect(dog?.subCategoryId, equals('pets'));
    });

    test('Недвижимость и аренда', () {
      final rentHouse = CategoryAutoDetector.detect('Сдам времянку на длительный срок');
      expect(rentHouse?.categoryId, equals('Недвижимость'));
      expect(rentHouse?.subCategoryId, equals('rent'));

      final rentApt = CategoryAutoDetector.detect('2-комн квартира жалға беріледі');
      expect(rentApt?.categoryId, equals('Недвижимость'));
      expect(rentApt?.subCategoryId, equals('rent'));

      final buyHouse = CategoryAutoDetector.detect('Үй сатылады 8 соток');
      expect(buyHouse?.categoryId, equals('Недвижимость'));
      expect(buyHouse?.subCategoryId, equals('houses'));
    });

    test('Стройматериалы, Сельхоз, Продукты, Дом, Одежда, Детский мир, Услуги, Работа', () {
      final sand = CategoryAutoDetector.detect('Песок щебень камазом доставка');
      expect(sand?.categoryId, equals('Стройматериалы'));
      expect(sand?.subCategoryId, equals('bulk'));

      final windows = CategoryAutoDetector.detect('Пластиковые окна и двери на заказ');
      expect(windows?.categoryId, equals('Стройматериалы'));
      expect(windows?.subCategoryId, equals('windows_doors'));

      final manti = CategoryAutoDetector.detect('Домашние манты и самса на заказ');
      expect(manti?.categoryId, equals('Продукты'));
      expect(manti?.subCategoryId, equals('homemade'));

      final korpe = CategoryAutoDetector.detect('Құрақ көрпеше жинағы');
      expect(korpe?.categoryId, equals('Дом и Сад'));
      expect(korpe?.subCategoryId, equals('textile'));

      final shoes = CategoryAutoDetector.detect('Зимние кроссовки 42 размер');
      expect(shoes?.categoryId, equals('Одежда'));
      expect(shoes?.subCategoryId, equals('shoes'));

      final national = CategoryAutoDetector.detect('Шапан және тақия жаңа');
      expect(national?.categoryId, equals('Одежда'));
      expect(national?.subCategoryId, equals('national'));

      final events = CategoryAutoDetector.detect('Тамада и фотограф на той');
      expect(events?.categoryId, equals('Услуги'));
      expect(events?.subCategoryId, equals('events'));

      final sto = CategoryAutoDetector.detect('Автоэлектрик и эвакуатор 24/7');
      expect(sto?.categoryId, equals('Услуги'));
      expect(sto?.subCategoryId, equals('auto_service'));

      final partTime = CategoryAutoDetector.detect('Нужен разнорабочий на стройку');
      expect(partTime?.categoryId, equals('Работа'));
      expect(partTime?.subCategoryId, equals('part_time'));

      final farmEquip = CategoryAutoDetector.detect('Зернодробилка и инкубатор');
      expect(farmEquip?.categoryId, equals('Сельхоз и Корма'));
      expect(farmEquip?.subCategoryId, equals('farm_equipment'));

      final besik = CategoryAutoDetector.detect('Бесік сатылады таза ағаш');
      expect(besik?.categoryId, equals('Детский мир'));
      expect(besik?.subCategoryId, equals('strollers'));
    });

    test('Отдам даром перебивает товарную категорию при наличии в заголовке', () {
      final freebie = CategoryAutoDetector.detect('Отдам даром детскую коляску');
      expect(freebie?.categoryId, equals('Отдам даром'));
      expect(freebie?.subCategoryId, isNull);
    });

    test('Защита от ложных срабатываний коротких слов (ат/ет/үй)', () {
      final apt = CategoryAutoDetector.detect('Продам квартиру');
      expect(apt?.categoryId, equals('Недвижимость'));
      expect(apt?.subCategoryId, equals('apartments'));

      final bed = CategoryAutoDetector.detect('Кровать двуспальная');
      expect(bed?.categoryId, equals('Дом и Сад'));
      expect(bed?.subCategoryId, equals('furniture'));

      final bike = CategoryAutoDetector.detect('Велосипед детский');
      expect(bike?.categoryId, equals('Детский мир'));
      expect(bike?.subCategoryId, equals('kids_transport'));
    });

    test('Бюро находок и Красота и Здоровье (новые категории Варианта 1)', () {
      final lostDoc = CategoryAutoDetector.detect('Потерял удостоверение личности');
      expect(lostDoc?.categoryId, equals('Бюро находок'));
      expect(lostDoc?.subCategoryId, equals('lost'));

      final foundKeys = CategoryAutoDetector.detect('Нашел ключи от машины');
      expect(foundKeys?.categoryId, equals('Бюро находок'));
      expect(foundKeys?.subCategoryId, equals('found'));

      final lostHorse = CategoryAutoDetector.detect('Пропала лошадь желтая');
      expect(lostHorse?.categoryId, equals('Бюро находок'));
      expect(lostHorse?.subCategoryId, equals('lost_animals'));

      final lostPhoneKz = CategoryAutoDetector.detect('Телефон жоғалттым');
      expect(lostPhoneKz?.categoryId, equals('Бюро находок'));
      expect(lostPhoneKz?.subCategoryId, equals('lost'));

      final perfume = CategoryAutoDetector.detect('Парфюм Chanel оригинал');
      expect(perfume?.categoryId, equals('Красота и Здоровье'));
      expect(perfume?.subCategoryId, equals('perfume'));

      final health = CategoryAutoDetector.detect('Тонометр электронный');
      expect(health?.categoryId, equals('Красота и Здоровье'));
      expect(health?.subCategoryId, equals('health'));
    });

    test('Новые топ-10 поселковых подкатегорий', () {
      final fuel = CategoryAutoDetector.detect('Уголь Шубарколь и дрова саксаул');
      expect(fuel?.categoryId, equals('Дом и Сад'));
      expect(fuel?.subCategoryId, equals('fuel'));

      final shift = CategoryAutoDetector.detect('Работа вахта 15/15');
      expect(shift?.categoryId, equals('Работа'));
      expect(shift?.subCategoryId, equals('shift_work'));

      final tailoring = CategoryAutoDetector.detect('Пошив штор и ателье');
      expect(tailoring?.categoryId, equals('Услуги'));
      expect(tailoring?.subCategoryId, equals('tailoring'));

      final techRepair = CategoryAutoDetector.detect('Ремонт телефонов и ноутбуков');
      expect(techRepair?.categoryId, equals('Услуги'));
      expect(techRepair?.subCategoryId, equals('tech_repair'));

      final groceries = CategoryAutoDetector.detect('Мука и сахар мешком оптом');
      expect(groceries?.categoryId, equals('Продукты'));
      expect(groceries?.subCategoryId, equals('groceries'));

      final cameras = CategoryAutoDetector.detect('Камера видеонаблюдения WiFi');
      expect(cameras?.categoryId, equals('Электроника'));
      expect(cameras?.subCategoryId, equals('security_cameras'));

      final finishing = CategoryAutoDetector.detect('Кафель и ламинат недорого');
      expect(finishing?.categoryId, equals('Стройматериалы'));
      expect(finishing?.subCategoryId, equals('finishing'));

      final autoAcc = CategoryAutoDetector.detect('Чехлы на авто и моторное масло');
      expect(autoAcc?.categoryId, equals('Авто'));
      expect(autoAcc?.subCategoryId, equals('auto_accessories'));

      final garage = CategoryAutoDetector.detect('Продам гараж в центре');
      expect(garage?.categoryId, equals('Недвижимость'));
      expect(garage?.subCategoryId, equals('garages_dachas'));

      final bags = CategoryAutoDetector.detect('Женская сумка и наручные часы');
      expect(bags?.categoryId, equals('Одежда'));
      expect(bags?.subCategoryId, equals('bags_accessories'));
    });
  });
}
