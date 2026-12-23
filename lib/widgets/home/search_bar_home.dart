import 'package:flutter/material.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

class SearchBarHome extends StatelessWidget {
  final TextEditingController controller;
  final Function(String) onChanged;
  final VoidCallback onMicTap;
  final VoidCallback onFilterTap;
  final Function(String)? onSubmitted;
  final VoidCallback? onClear;
  final String? hintText;

  const SearchBarHome({
    super.key, 
    required this.controller,
    required this.onChanged,
    required this.onMicTap,
    required this.onFilterTap,
    this.onSubmitted,
    this.onClear,
    this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveHint = hintText ??
        TranslationService.t(
          'searchGlobalHint',
          Provider.of<AppConfigProvider>(context, listen: false).language,
        );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      height: 46,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE4E9F2)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF172033).withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            PhosphorIconsRegular.magnifyingGlass,
            color: Color(0xFF94A3B8),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              style: GoogleFonts.inter(
                fontSize: 14.5,
                color: const Color(0xFF172033),
              ),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: effectiveHint,
                hintStyle: GoogleFonts.inter(
                  color: const Color(0xFF94A3B8),
                  fontSize: 14.5,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
              onChanged: onChanged,
              onSubmitted: onSubmitted,
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: IconButton(
                  onPressed: () {
                    controller.clear();
                    if (onClear != null) {
                      onClear!();
                    } else {
                      onChanged('');
                    }
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF94A3B8),
                    size: 18,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              );
            },
          ),
          IconButton(
            onPressed: onMicTap,
            icon: const Icon(
              PhosphorIconsRegular.microphone,
              color: Color(0xFF172033),
              size: 20,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 10),
          IconButton(
            onPressed: onFilterTap,
            icon: const Icon(
              PhosphorIconsRegular.slidersHorizontal,
              color: Color(0xFF172033),
              size: 20,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 2),
        ],
      ),
    );
  }
}
