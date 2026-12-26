import 'package:flutter/material.dart';

/// Единая 3D-иконка категорий объявлений для Главного экрана,
/// шторки «Все категории» и экрана подачи объявления (`CategorySelector`).
/// Для всех категорий используются прозрачные 3D PNG-изображения,
/// а при ошибке загрузки — объёмный глянцевый бейдж в той же стилистике.
class Category3dIcon extends StatelessWidget {
  final String categoryId;
  final IconData fallbackIcon;
  final double size;

  const Category3dIcon({
    super.key,
    required this.categoryId,
    required this.fallbackIcon,
    this.size = 40,
  });

  static String? assetForCategory(String categoryId) {
    switch (categoryId) {
      case 'Авто':
        return 'assets/images/categories/auto_3d.png';
      case 'Малбазар':
        return 'assets/images/categories/malbazar_3d.png';
      case 'Электроника':
        return 'assets/images/categories/tech_3d.png';
      case 'Недвижимость':
        return 'assets/images/categories/realty_3d.png';
      case 'Продукты':
        return 'assets/images/directory/cafe_3d.png';
      case 'Одежда':
        return 'assets/images/categories/clothes_3d.png';
      case 'Услуги':
        return 'assets/images/directory/masters_3d.png';
      case 'Работа':
        return 'assets/images/categories/work_3d.png';
      case 'Дом и Сад':
        return 'assets/images/categories/home_garden_3d.png';
      case 'Детский мир':
        return 'assets/images/categories/kids_3d.png';
      case 'Сельхоз и Корма':
        return 'assets/images/categories/farm_feed_3d.png';
      case 'Стройматериалы':
        return 'assets/images/categories/construction_3d.png';
      case 'Красота и Здоровье':
        return 'assets/images/categories/beauty_health_3d.png';
      case 'Бюро находок':
        return 'assets/images/categories/lost_found_3d.png';
      case 'Отдам даром':
        return 'assets/images/categories/free_gift_3d.png';
      case 'Другое':
        return 'assets/images/categories/other_3d.png';
      case 'Все':
      case 'Категории':
        return 'assets/images/categories/all_cats_3d.png';
      default:
        return null;
    }
  }

  static List<Color> _badgeGradientFor(String categoryId) {
    switch (categoryId) {
      case 'Авто':
        return const [Color(0xFF60A5FA), Color(0xFF2563EB)];
      case 'Малбазар':
        return const [Color(0xFFFBBF24), Color(0xFFD97706)];
      case 'Электроника':
        return const [Color(0xFF818CF8), Color(0xFF4F46E5)];
      case 'Недвижимость':
        return const [Color(0xFF34D399), Color(0xFF059669)];
      case 'Продукты':
        return const [Color(0xFFFB923C), Color(0xFFEA580C)];
      case 'Услуги':
        return const [Color(0xFF38BDF8), Color(0xFF0284C7)];
      case 'Все':
      case 'Категории':
        return const [Color(0xFF60A5FA), Color(0xFF2864E8)];
      case 'Одежда':
        return const [Color(0xFFF472B6), Color(0xFFDB2777)];
      case 'Работа':
        return const [Color(0xFF60A5FA), Color(0xFF2563EB)];
      case 'Дом и Сад':
        return const [Color(0xFF4ADE80), Color(0xFF16A34A)];
      case 'Детский мир':
        return const [Color(0xFFFBBF24), Color(0xFFEA580C)];
      case 'Сельхоз и Корма':
        return const [Color(0xFF34D399), Color(0xFF059669)];
      case 'Стройматериалы':
        return const [Color(0xFFFB923C), Color(0xFFD97706)];
      case 'Красота и Здоровье':
        return const [Color(0xFFE879F9), Color(0xFFC026D3)];
      case 'Бюро находок':
        return const [Color(0xFF38BDF8), Color(0xFF0284C7)];
      case 'Отдам даром':
        return const [Color(0xFF2DD4BF), Color(0xFF0D9488)];
      default:
        return const [Color(0xFF94A3B8), Color(0xFF475569)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final asset = assetForCategory(categoryId);
    if (asset != null) {
      return Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        isAntiAlias: true,
        errorBuilder: (_, __, ___) => _buildGlossyBadge(),
      );
    }
    return _buildGlossyBadge();
  }

  Widget _buildGlossyBadge() {
    final colors = _badgeGradientFor(categoryId);
    final double radius = size * 0.30;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: colors.last.withValues(alpha: 0.28),
            blurRadius: size * 0.20,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: size * 0.06,
            left: size * 0.14,
            right: size * 0.14,
            height: size * 0.32,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.34),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Icon(
            fallbackIcon,
            size: size * 0.56,
            color: Colors.white,
          ),
        ],
      ),
    );
  }
}
