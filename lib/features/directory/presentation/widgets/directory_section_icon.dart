import 'package:flutter/material.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';

/// Единая минималистичная векторная иконка разделов Справочника
/// (используется на Главном экране, в шторке «Полезное рядом»,
/// в списках, карточке заведения, форме добавления и Избранном).
class DirectorySectionIcon extends StatelessWidget {
  final DirectorySection section;
  final double size;

  const DirectorySectionIcon({
    super.key,
    required this.section,
    this.size = 28,
  });

  static List<Color> gradientFor(DirectorySection section) {
    switch (section) {
      case DirectorySection.cafe:
        return const [Color(0xFFFFB454), Color(0xFFF97316)];
      case DirectorySection.medicine:
        return const [Color(0xFF4ADE80), Color(0xFF16A34A)];
      case DirectorySection.masters:
        return const [Color(0xFF60A5FA), Color(0xFF2563EB)];
      case DirectorySection.emergency:
        return const [Color(0xFFFB7185), Color(0xFFEF4444)];
      case DirectorySection.hotSprings:
        return const [Color(0xFF22D3EE), Color(0xFF0891B2)];
    }
  }

  static IconData iconDataFor(DirectorySection section) {
    switch (section) {
      case DirectorySection.cafe:
        return Icons.restaurant_rounded;
      case DirectorySection.medicine:
        return Icons.local_hospital_rounded;
      case DirectorySection.masters:
        return Icons.handyman_rounded;
      case DirectorySection.emergency:
        return Icons.call_rounded;
      case DirectorySection.hotSprings:
        return Icons.hot_tub_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (section == DirectorySection.medicine) {
      return _MedicalCrossIcon(size: size);
    }

    final colors = gradientFor(section);
    final icon = iconDataFor(section);

    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(bounds),
      child: Icon(
        icon,
        size: size,
        color: Colors.white,
      ),
    );
  }
}

class _MedicalCrossIcon extends StatelessWidget {
  final double size;

  const _MedicalCrossIcon({required this.size});

  @override
  Widget build(BuildContext context) {
    final double armThickness = size * 0.38;
    final double radius = armThickness * 0.42;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: armThickness,
            height: size * 0.88,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF4ADE80), Color(0xFF16A34A)],
              ),
              borderRadius: BorderRadius.circular(radius),
            ),
          ),
          Container(
            width: size * 0.88,
            height: armThickness,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF4ADE80), Color(0xFF16A34A)],
              ),
              borderRadius: BorderRadius.circular(radius),
            ),
          ),
          Icon(
            Icons.add_rounded,
            size: size * 0.42,
            color: Colors.white.withValues(alpha: 0.92),
          ),
        ],
      ),
    );
  }
}
