import 'package:flutter/material.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Единая минималистичная векторная иконка разделов Справочника
/// (используется на Главном экране, в шторке «Полезное рядом»,
/// в списках, карточке заведения, форме добавления и Избранном).
/// Все 6 разделов используют единый набор PhosphorIconsRegular
/// с одинаковой толщиной линий.
class DirectorySectionIcon extends StatelessWidget {
  final DirectorySection section;
  final double size;
  final Color? colorOverride;
  final bool use3d;

  const DirectorySectionIcon({
    super.key,
    required this.section,
    this.size = 24,
    this.colorOverride,
    this.use3d = true,
  });

  static List<Color> gradientFor(DirectorySection section) {
    switch (section) {
      case DirectorySection.cafe:
        return const [Color(0xFFF6B46B), Color(0xFFF2A04B)];
      case DirectorySection.medicine:
        return const [Color(0xFF2CC08F), Color(0xFF16A879)];
      case DirectorySection.autoServices:
        return const [Color(0xFF817FE5), Color(0xFF6866D9)];
      case DirectorySection.masters:
        return const [Color(0xFF5AA0E8), Color(0xFF3989DF)];
      case DirectorySection.emergency:
        return const [Color(0xFFEC7C95), Color(0xFFE45F7C)];
      case DirectorySection.hotSprings:
        return const [Color(0xFF36C0CE), Color(0xFF18A9B8)];
      case DirectorySection.hotels:
        return const [Color(0xFF9378F0), Color(0xFF7C5CE0)];
      case DirectorySection.flowers:
        return const [Color(0xFFF472B6), Color(0xFFEC4899)];
    }
  }

  static IconData iconDataFor(DirectorySection section) {
    switch (section) {
      case DirectorySection.cafe:
        return PhosphorIconsRegular.forkKnife;
      case DirectorySection.medicine:
        return PhosphorIconsRegular.firstAid;
      case DirectorySection.autoServices:
        return PhosphorIconsRegular.car;
      case DirectorySection.masters:
        return PhosphorIconsRegular.wrench;
      case DirectorySection.emergency:
        return PhosphorIconsRegular.bookOpen;
      case DirectorySection.hotSprings:
        return PhosphorIconsRegular.waves;
      case DirectorySection.hotels:
        return PhosphorIconsRegular.bed;
      case DirectorySection.flowers:
        return PhosphorIconsRegular.flower;
    }
  }

  Widget _buildVectorIcon() {
    final icon = iconDataFor(section);
    if (colorOverride != null) {
      return Icon(
        icon,
        size: size,
        color: colorOverride,
      );
    }

    final colors = gradientFor(section);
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

  @override
  Widget build(BuildContext context) {
    if (use3d && colorOverride == null) {
      return Image.asset(
        section.assetPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        isAntiAlias: true,
        errorBuilder: (_, __, ___) => _buildVectorIcon(),
      );
    }
    return _buildVectorIcon();
  }
}
