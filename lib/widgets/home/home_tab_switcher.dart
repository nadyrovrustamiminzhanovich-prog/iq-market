import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/theme/app_colors.dart';

/// Верхний сегментный переключатель вкладок на главном экране:
/// «Объявления» | «Полезное рядом».
class HomeTabSwitcher extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final String lang;

  const HomeTabSwitcher({
    super.key,
    required this.selectedIndex,
    required this.onChanged,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF3FB),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _buildSegment(
            index: 0,
            label: TranslationService.t('dir_fav_tab_ads', lang),
            showPin: false,
          ),
          _buildSegment(
            index: 1,
            label: TranslationService.t('useful_nearby', lang),
            showPin: true,
          ),
        ],
      ),
    );
  }

  Widget _buildSegment({
    required int index,
    required String label,
    required bool showPin,
  }) {
    final bool isSelected = selectedIndex == index;
    const Color primaryBlue = Color(0xFF1F5FEB);
    const Color inactiveText = Color(0xFF172033);

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (selectedIndex == index) return;
          AppHaptics.selection();
          onChanged(index);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: isSelected ? primaryBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: primaryBlue.withValues(alpha: 0.22),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (index == 0 && isSelected) ...[
                const Icon(
                  Icons.campaign_rounded,
                  size: 16,
                  color: Colors.white,
                ),
                const SizedBox(width: 5),
              ] else if (showPin) ...[
                Icon(
                  Icons.location_on_rounded,
                  size: 16,
                  color: isSelected ? Colors.white : primaryBlue,
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : inactiveText,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
