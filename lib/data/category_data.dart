import 'package:flutter/material.dart';

class SubCategoryModel {
  final String id;
  final String ru;
  final String kz;
  final String ug;

  SubCategoryModel({
    required this.id,
    required this.ru,
    required this.kz,
    required this.ug,
  });
}

class CategoryModel {
  final String id;
  final String ru;
  final String kz;
  final String ug;
  final IconData icon;
  final Color color;
  final List<SubCategoryModel>? subCategories;

  CategoryModel({
    required this.id,
    required this.ru,
    required this.kz,
    required this.ug,
    required this.icon,
    required this.color,
    this.subCategories,
  });
}

class CategoryData {
  static final List<CategoryModel> categories = [
    CategoryModel(
      id: 'Авто',
      ru: 'Авто',
      kz: 'Автокөлік',
      ug: 'Машина',
      icon: Icons.directions_car_rounded,
      color: const Color(0xFF2864E8),
      subCategories: [
        SubCategoryModel(id: 'cars', ru: 'Легковые', kz: 'Жеңіл көліктер', ug: 'Кичик машина'),
        SubCategoryModel(id: 'trucks', ru: 'Грузовые', kz: 'Жүк көліктері', ug: 'Йүк машина'),
        SubCategoryModel(id: 'moto', ru: 'Мототехника', kz: 'Мототехника', ug: 'Мототехника'),
        SubCategoryModel(id: 'special', ru: 'Спецтехника', kz: 'Арнайы техника', ug: 'Мәхсус техника'),
        SubCategoryModel(id: 'parts', ru: 'Запчасти', kz: 'Қосалқы бөлшектер', ug: 'Запас қисмлар'),
        SubCategoryModel(id: 'tires', ru: 'Шины и диски', kz: 'Шиналар мен дискілер', ug: 'Чарх вә диск'),
        SubCategoryModel(id: 'auto_accessories', ru: 'Автоаксессуары и масла', kz: 'Автоаксессуарлар мен майлар', ug: 'Автоаксессуар вә майлар'),
      ],
    ),
    CategoryModel(
      id: 'Электроника',
      ru: 'Электроника',
      kz: 'Электроника',
      ug: 'Электроника',
      icon: Icons.smartphone_rounded,
      color: const Color(0xFF2864E8),
      subCategories: [
        SubCategoryModel(id: 'phones', ru: 'Телефоны', kz: 'Телефондар', ug: 'Телефон'),
        SubCategoryModel(id: 'computers', ru: 'Компьютеры', kz: 'Компьютерлер', ug: 'Компьютер'),
        SubCategoryModel(id: 'appliances', ru: 'Бытовая техника', kz: 'Тұрмыстық техника', ug: 'Өй җавазлири'),
        SubCategoryModel(id: 'tv_audio', ru: 'ТВ и аудио', kz: 'ТД және аудио', ug: 'ТВ вә аудио'),
        SubCategoryModel(id: 'security_cameras', ru: 'Видеонаблюдение и камеры', kz: 'Бейнебақылау және камералар', ug: 'Видеокүзитиш вә камера'),
        SubCategoryModel(id: 'accessories', ru: 'Аксессуары и прочее', kz: 'Аксессуарлар', ug: 'Аксессуарлар'),
      ],
    ),
    CategoryModel(
      id: 'Малбазар',
      ru: 'МалБазар',
      kz: 'Малбазар',
      ug: 'Малбазар',
      icon: Icons.pets_rounded,
      color: const Color(0xFF2864E8),
      subCategories: [
        SubCategoryModel(id: 'cattle', ru: 'КРС (Коровы/Быки)', kz: 'Ірі қара', ug: 'Кала'),
        SubCategoryModel(id: 'sheep', ru: 'Овцы/Козы', kz: 'Қой/Ешкі', ug: 'Қой/Өшкә'),
        SubCategoryModel(id: 'horses', ru: 'Лошади', kz: 'Жылқылар', ug: 'Ат'),
        SubCategoryModel(id: 'birds', ru: 'Птицы', kz: 'Құстар', ug: 'Қушлар'),
        SubCategoryModel(id: 'pets', ru: 'Питомцы (Собаки/Кошки)', kz: 'Үй жануарлары', ug: 'Өй һайванлири'),
      ],
    ),
    CategoryModel(
      id: 'Продукты',
      ru: 'Еда',
      kz: 'Өнімдер',
      ug: 'Мәһсулатлар',
      icon: Icons.shopping_basket_rounded,
      color: const Color(0xFF2864E8),
      subCategories: [
        SubCategoryModel(id: 'veggies', ru: 'Овощи/Зелень', kz: 'Көкөністер', ug: 'Көктат'),
        SubCategoryModel(id: 'fruits', ru: 'Фрукты', kz: 'Жемістер', ug: 'Мивә'),
        SubCategoryModel(id: 'dairy', ru: 'Молочные продукты', kz: 'Сүт өнімдері', ug: 'Сүт мәһсулатлири'),
        SubCategoryModel(id: 'meat', ru: 'Мясо', kz: 'Ет', ug: 'Гөш'),
        SubCategoryModel(id: 'bread', ru: 'Выпечка', kz: 'Нан өнімдері', ug: 'Нан'),
        SubCategoryModel(id: 'sweets', ru: 'Сладости', kz: 'Тәттілер', ug: 'Татлиқлар'),
        SubCategoryModel(id: 'honey', ru: 'Мед/Варенье', kz: 'Бал', ug: 'Һәсәл'),
        SubCategoryModel(id: 'homemade', ru: 'Домашняя еда / Полуфабрикаты', kz: 'Үй тағамдары', ug: 'Өй таамлири'),
        SubCategoryModel(id: 'groceries', ru: 'Бакалея и опт (мука/сахар)', kz: 'Бакалея және көтерме', ug: 'Бакалея вә топ'),
      ],
    ),
    CategoryModel(
      id: 'Одежда',
      ru: 'Одежда',
      kz: 'Киім',
      ug: 'Кийим',
      icon: Icons.checkroom_rounded,
      color: const Color(0xFF2864E8),
      subCategories: [
        SubCategoryModel(id: 'men', ru: 'Мужская', kz: 'Ерлер', ug: 'Әрләр'),
        SubCategoryModel(id: 'women', ru: 'Женская', kz: 'Әйелдер', ug: 'Аяллар'),
        SubCategoryModel(id: 'kids', ru: 'Детская', kz: 'Балалар', ug: 'Балилар'),
        SubCategoryModel(id: 'shoes', ru: 'Обувь', kz: 'Аяқ киім', ug: 'Аяқ кийим'),
        SubCategoryModel(id: 'bags_accessories', ru: 'Сумки, часы и аксессуары', kz: 'Сөмкелер мен аксессуарлар', ug: 'Сумка вә аксессуарлар'),
        SubCategoryModel(id: 'national', ru: 'Национальная и праздничная', kz: 'Ұлттық және мерекелік', ug: 'Миллий вә мәйрәмлик'),
      ],
    ),
    CategoryModel(
      id: 'Услуги',
      ru: 'Услуги',
      kz: 'Қызметтер',
      ug: 'Хизмәтләр',
      icon: Icons.build_rounded,
      color: const Color(0xFF2864E8),
      subCategories: [
        SubCategoryModel(id: 'repair', ru: 'Ремонт', kz: 'Жөндеу', ug: 'Ремонт'),
        SubCategoryModel(id: 'tech_repair', ru: 'Ремонт техники и телефонов', kz: 'Техника мен телефон жөндеу', ug: 'Техника вә телефон жөндәш'),
        SubCategoryModel(id: 'transport', ru: 'Перевозки', kz: 'Тасымалдау', ug: 'Тошуш'),
        SubCategoryModel(id: 'auto_service', ru: 'Автосервис и эвакуатор', kz: 'Автосервис және эвакуатор', ug: 'Автосервис вә эвакуатор'),
        SubCategoryModel(id: 'tailoring', ru: 'Пошив и ателье', kz: 'Тігін және ателье', ug: 'Тикинчилик вә ателье'),
        SubCategoryModel(id: 'beauty', ru: 'Красота', kz: 'Сұлулық', ug: 'Гөзәллик'),
        SubCategoryModel(id: 'events', ru: 'Тои и праздники', kz: 'Той және мерекелер', ug: 'Той вә мәйрәмләр'),
        SubCategoryModel(id: 'farm_work', ru: 'Хоз. и сельхоз работы', kz: 'Шаруашылық жұмыстар', ug: 'Егилик ишлири'),
        SubCategoryModel(id: 'education', ru: 'Обучение', kz: 'Оқыту', ug: 'Оқутуш'),
      ],
    ),
    CategoryModel(
      id: 'Работа',
      ru: 'Работа',
      kz: 'Жұмыс',
      ug: 'Хизмәт',
      icon: Icons.work_rounded,
      color: const Color(0xFF2864E8),
      subCategories: [
        SubCategoryModel(id: 'vacancies', ru: 'Вакансии', kz: 'Бос орындар', ug: 'Хизмәт'),
        SubCategoryModel(id: 'resumes', ru: 'Резюме', kz: 'Түйіндеме', ug: 'Резюме'),
        SubCategoryModel(id: 'part_time', ru: 'Подработка / Разнорабочие', kz: 'Қосымша жұмыс', ug: 'Қошумчә иш'),
        SubCategoryModel(id: 'shift_work', ru: 'Вахта', kz: 'Вахта', ug: 'Вахта'),
      ],
    ),
    CategoryModel(
      id: 'Дом и Сад',
      ru: 'Дом',
      kz: 'Үй және бақша',
      ug: 'Өй вә бағ',
      icon: Icons.local_florist_rounded,
      color: const Color(0xFF2864E8),
      subCategories: [
        SubCategoryModel(id: 'furniture', ru: 'Мебель', kz: 'Жиһаз', ug: 'Җаваз'),
        SubCategoryModel(id: 'textile', ru: 'Ковры и текстиль (Көрпе)', kz: 'Кілемдер мен көрпеше', ug: 'Гиләм вә көрпә'),
        SubCategoryModel(id: 'heating', ru: 'Отопление и печи', kz: 'Жылыту және пештер', ug: 'Исситиш вә мәшләр'),
        SubCategoryModel(id: 'fuel', ru: 'Уголь и дрова (Топливо)', kz: 'Көмір мен отын', ug: 'Көмүр вә отун'),
        SubCategoryModel(id: 'tools', ru: 'Инструменты и посуда', kz: 'Құралдар мен ыдыс-аяқ', ug: 'Әсвап вә қача-қуча'),
        SubCategoryModel(id: 'garden', ru: 'Сад и Огород', kz: 'Бақша', ug: 'Бағ'),
        SubCategoryModel(id: 'repair', ru: 'Ремонт', kz: 'Жөндеу', ug: 'Ремонт'),
      ],
    ),
    CategoryModel(
      id: 'Детский мир',
      ru: 'Детям',
      kz: 'Балалар әлемі',
      ug: 'Балилар дунияси',
      icon: Icons.child_care_rounded,
      color: const Color(0xFF2864E8),
      subCategories: [
        SubCategoryModel(id: 'toys', ru: 'Игрушки', kz: 'Ойыншықтар', ug: 'Оюнчуқ'),
        SubCategoryModel(id: 'strollers', ru: 'Коляски', kz: 'Арбалар', ug: 'Һарва'),
        SubCategoryModel(id: 'kids_transport', ru: 'Велосипеды и самокаты', kz: 'Велосипедтер мен самокаттар', ug: 'Велосипед вә самокат'),
        SubCategoryModel(id: 'baby_school', ru: 'Для малышей и школы', kz: 'Бөбектер мен мектепке', ug: 'Бовақлар вә мәктәпкә'),
      ],
    ),
    CategoryModel(
      id: 'Недвижимость',
      ru: 'Жилье',
      kz: 'Жылжымайтын мүлік',
      ug: 'Мүлүк',
      icon: Icons.home_work_rounded,
      color: const Color(0xFF2864E8),
      subCategories: [
        SubCategoryModel(id: 'apartments', ru: 'Квартиры', kz: 'Пәтерлер', ug: 'Пәтерләр'),
        SubCategoryModel(id: 'houses', ru: 'Дома', kz: 'Үйлер', ug: 'Өйләр'),
        SubCategoryModel(id: 'rent', ru: 'Аренда (Дома/Квартиры)', kz: 'Жалға беру', ug: 'Иҗаригә бериш'),
        SubCategoryModel(id: 'land', ru: 'Участки', kz: 'Жер учаскелері', ug: 'Йәр участоклири'),
        SubCategoryModel(id: 'garages_dachas', ru: 'Гаражи и дачи', kz: 'Гараждар мен саяжайлар', ug: 'Гараж вә дачилар'),
        SubCategoryModel(id: 'commercial', ru: 'Коммерческая', kz: 'Коммерциялық', ug: 'Тиҗарәт орунлири'),
      ],
    ),
    CategoryModel(
      id: 'Сельхоз и Корма',
      ru: 'Корма/Сельхоз',
      kz: 'Ауыл шаруашылығы',
      ug: 'Деҳқанчилиқ',
      icon: Icons.grass_rounded,
      color: const Color(0xFF16A879),
      subCategories: [
        SubCategoryModel(id: 'feed', ru: 'Корма (Сено/Зерно)', kz: 'Жем-шөп', ug: 'Йәм-шөп'),
        SubCategoryModel(id: 'machinery', ru: 'Сельхозтехника', kz: 'Ауыл шаруашылық техникасы', ug: 'Деҳқанчилиқ техникаси'),
        SubCategoryModel(id: 'seeds', ru: 'Семена, саженцы, удобрения', kz: 'Тұқымдар, көшеттер, тыңайтқыш', ug: 'Уруқ, көчәт вә оғут'),
        SubCategoryModel(id: 'farm_equipment', ru: 'Оборудование для ферм', kz: 'Ферма жабдықтары', ug: 'Ферма җабдуқлири'),
      ],
    ),
    CategoryModel(
      id: 'Стройматериалы',
      ru: 'Стройматериалы',
      kz: 'Құрылыс материалдары',
      ug: 'Қурулуш материаллири',
      icon: Icons.construction_rounded,
      color: const Color(0xFFF59E0B),
      subCategories: [
        SubCategoryModel(id: 'lumber', ru: 'Лес и Брус', kz: 'Ағаш материалдары', ug: 'Яғач'),
        SubCategoryModel(id: 'cement', ru: 'Цемент и Кирпич', kz: 'Цемент пен кірпіш', ug: 'Цемент вә ғишт'),
        SubCategoryModel(id: 'metal', ru: 'Металл и Профнастил', kz: 'Металл бұйымдары', ug: 'Металл'),
        SubCategoryModel(id: 'windows_doors', ru: 'Окна и двери', kz: 'Терезе мен есіктер', ug: 'Деризә вә ишикләр'),
        SubCategoryModel(id: 'bulk', ru: 'Песок, щебень, гравий', kz: 'Құм, қиыршық тас', ug: 'Қум вә шеғил'),
        SubCategoryModel(id: 'finishing', ru: 'Отделка (кафель, ламинат, краска)', kz: 'Әрлеу (кафель, ламинат, бояу)', ug: 'Бәзәк (кафель, ламинат, сир)'),
        SubCategoryModel(id: 'plumbing_electric', ru: 'Сантехника и электрика', kz: 'Сантехника және электрика', ug: 'Сантехника вә электрика'),
      ],
    ),
    CategoryModel(
      id: 'Красота и Здоровье',
      ru: 'Красота и Здоровье',
      kz: 'Сұлулық және денсаулық',
      ug: 'Гөзәллик вә саламәтлик',
      icon: Icons.spa_rounded,
      color: const Color(0xFFEC4899),
      subCategories: [
        SubCategoryModel(id: 'perfume', ru: 'Парфюмерия', kz: 'Парфюмерия', ug: 'Әтир'),
        SubCategoryModel(id: 'cosmetics', ru: 'Косметика и уход', kz: 'Косметика және күтім', ug: 'Косметика вә пәрвиш'),
        SubCategoryModel(id: 'health', ru: 'Медтехника и здоровье', kz: 'Медтехника және денсаулық', ug: 'Тиббий әсвап вә саламәтлик'),
      ],
    ),
    CategoryModel(
      id: 'Бюро находок',
      ru: 'Бюро находок',
      kz: 'Табылған заттар',
      ug: 'Тапилған нәрсиләр',
      icon: Icons.saved_search_rounded,
      color: const Color(0xFFF59E0B),
      subCategories: [
        SubCategoryModel(id: 'lost', ru: 'Потерял', kz: 'Жоғалттым', ug: 'Йоқаттим'),
        SubCategoryModel(id: 'found', ru: 'Нашёл', kz: 'Тауып алдым', ug: 'Тепивалдим'),
        SubCategoryModel(id: 'lost_animals', ru: 'Пропал скот / питомец', kz: 'Мал / жануар жоғалды', ug: 'Мал / һайван йоқалди'),
      ],
    ),
    CategoryModel(
      id: 'Отдам даром',
      ru: 'Отдам даром',
      kz: 'Тегін беремін',
      ug: 'Һәқсиз беримән',
      icon: Icons.volunteer_activism_rounded,
      color: const Color(0xFF16A879),
    ),
    // Катч-олл для тех, кто не нашёл подходящую категорию среди остальных —
    // всегда последняя в списке, без подкатегорий.
    CategoryModel(
      id: 'Другое',
      ru: 'Другое',
      kz: 'Басқа',
      ug: 'Башқа',
      icon: Icons.more_horiz_rounded,
      color: const Color(0xFF2864E8),
    ),
  ];

  static CategoryModel? findCategory(String id) {
    for (final cat in categories) {
      if (cat.id == id) return cat;
    }
    return null;
  }

  static SubCategoryModel? findSubCategory(String categoryId, String subId) {
    final cat = findCategory(categoryId);
    final subs = cat?.subCategories;
    if (subs == null) return null;
    for (final sub in subs) {
      if (sub.id == subId) return sub;
    }
    return null;
  }

  static String getCategoryName(CategoryModel cat, String lang) {
    if (lang == 'Уйғурчә') return cat.ug.isNotEmpty ? cat.ug : cat.ru;
    if (lang == 'Қазақша') return cat.kz.isNotEmpty ? cat.kz : cat.ru;
    return cat.ru;
  }

  static String getSubCategoryName(SubCategoryModel sub, String lang) {
    if (lang == 'Уйғурчә') return sub.ug.isNotEmpty ? sub.ug : sub.ru;
    if (lang == 'Қазақша') return sub.kz.isNotEmpty ? sub.kz : sub.ru;
    return sub.ru;
  }
}
