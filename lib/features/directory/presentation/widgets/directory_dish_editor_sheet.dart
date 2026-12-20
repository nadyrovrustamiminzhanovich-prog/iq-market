import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/services/translation_service.dart';

/// Черновик блюда, возвращаемый из `DirectoryDishEditorSheet`.
class DirectoryDishDraft {
  final DirectoryMenuItem item;
  final File? localPhoto;
  final bool photoRemoved;

  const DirectoryDishDraft({
    required this.item,
    this.localPhoto,
    this.photoRemoved = false,
  });
}

/// Модальная форма добавления / редактирования блюда меню (название, цена,
/// категория, многострочное описание и кликабельное фото).
class DirectoryDishEditorSheet {
  static const List<String> defaultCategories = [
    'Горячее',
    'Шашлык',
    'Супы',
    'Салаты',
    'Напитки',
    'Выпечка',
    'Фастфуд',
    'Другое',
  ];

  static const List<String> hotSpringsCategories = [
    'Вход / Бассейн',
    'Номера',
    'Коттеджи',
    'Баня / Сауна',
    'Доп. услуги',
    'Другое',
  ];

  static Future<DirectoryDishDraft?> show(
    BuildContext context, {
    required String lang,
    DirectoryMenuItem? existingDish,
    File? existingLocalPhoto,
    bool focusDescription = false,
    bool isHotSprings = false,
    bool canAddPhoto = true,
  }) async {
    final result = await showModalBottomSheet<DirectoryDishDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => _DishEditorBody(
        lang: lang,
        existingDish: existingDish,
        existingLocalPhoto: existingLocalPhoto,
        focusDescription: focusDescription,
        isHotSprings: isHotSprings,
        canAddPhoto: canAddPhoto,
      ),
    );
    return result;
  }
}

class _DishEditorBody extends StatefulWidget {
  final String lang;
  final DirectoryMenuItem? existingDish;
  final File? existingLocalPhoto;
  final bool focusDescription;
  final bool isHotSprings;
  final bool canAddPhoto;

  const _DishEditorBody({
    required this.lang,
    this.existingDish,
    this.existingLocalPhoto,
    this.focusDescription = false,
    this.isHotSprings = false,
    this.canAddPhoto = true,
  });

  @override
  State<_DishEditorBody> createState() => _DishEditorBodyState();
}

class _DishEditorBodyState extends State<_DishEditorBody> {
  final _picker = ImagePicker();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _descCtrl;
  late String _category;
  late final List<String> _categories;
  File? _localPhoto;
  late String _existingPhotoUrl;
  bool _photoRemoved = false;

  bool get _isEdit => widget.existingDish != null;
  bool get _hasPhoto =>
      _localPhoto != null || (!_photoRemoved && _existingPhotoUrl.isNotEmpty);

  @override
  void initState() {
    super.initState();
    final dish = widget.existingDish;
    _nameCtrl = TextEditingController(text: dish?.name ?? '');
    _priceCtrl = TextEditingController(
      text: (dish != null && dish.price > 0) ? dish.price.toString() : '',
    );
    _descCtrl = TextEditingController(text: dish?.description ?? '');

    final existingCat = dish?.category.trim() ?? '';
    _categories = widget.isHotSprings
        ? [...DirectoryDishEditorSheet.hotSpringsCategories]
        : [...DirectoryDishEditorSheet.defaultCategories];
    if (existingCat.isNotEmpty && !_categories.contains(existingCat)) {
      _categories.add(existingCat);
    }
    _category = existingCat.isNotEmpty ? existingCat : _categories.first;
    _localPhoto = widget.existingLocalPhoto;
    _existingPhotoUrl = dish?.photoUrl.trim() ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  InputDecoration _deco(String label, String hint) => InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: GoogleFonts.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF667085),
        ),
        hintStyle: GoogleFonts.inter(
          fontSize: 13.5,
          color: const Color(0xFF94A3B8),
        ),
        filled: true,
        fillColor: const Color(0xFFF4F7FC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE4E9F2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE4E9F2)),
        ),
      );

  Future<void> _pickPhoto() async {
    if (!_hasPhoto && !widget.canAddPhoto) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            TranslationService.t('dir_dish_photo_max_err', widget.lang),
          ),
        ),
      );
      return;
    }
    final x = await _picker.pickImage(source: ImageSource.gallery);
    if (x != null && mounted) {
      setState(() {
        _localPhoto = File(x.path);
        _photoRemoved = false;
      });
    }
  }

  void _previewPhoto() {
    if (_localPhoto != null) {
      DirectoryPhotoViewer.openSources(
        context,
        [DirectoryPhotoSource.file(_localPhoto)],
        title: _nameCtrl.text.trim(),
      );
    } else if (!_photoRemoved && _existingPhotoUrl.isNotEmpty) {
      DirectoryPhotoViewer.openSources(
        context,
        [DirectoryPhotoSource.url(_existingPhotoUrl)],
        title: _nameCtrl.text.trim(),
      );
    }
  }

  void _submit() {
    final name = DirectoryActionHelpers.capitalizeFirst(_nameCtrl.text);
    final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;
    if (name.isEmpty || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(TranslationService.t('dir_dish_err', widget.lang)),
        ),
      );
      return;
    }

    final existing = widget.existingDish;
    final id = (existing != null && existing.id.isNotEmpty)
        ? existing.id
        : DateTime.now().millisecondsSinceEpoch.toString();
    final photoUrl = _localPhoto != null
        ? _existingPhotoUrl
        : (_photoRemoved ? '' : _existingPhotoUrl);

    Navigator.pop(
      context,
      DirectoryDishDraft(
        item: DirectoryMenuItem(
          id: id,
          name: name,
          category: _category,
          price: price,
          description: DirectoryActionHelpers.capitalizeFirst(_descCtrl.text),
          photoUrl: photoUrl,
        ),
        localPhoto: _localPhoto,
        photoRemoved: _photoRemoved,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              TranslationService.t(
                widget.isHotSprings
                    ? (_isEdit
                        ? 'dir_edit_price_title'
                        : 'dir_add_price_title')
                    : (_isEdit ? 'dir_dish_edit_title' : 'dir_add_dish_title'),
                lang,
              ),
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF172033),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _categories.map((c) {
                final sel = _category == c;
                return ChoiceChip(
                  label: Text(
                    TranslationService.translateDirectorySubCategory(c, lang),
                  ),
                  selected: sel,
                  selectedColor: const Color(0xFF2864E8),
                  backgroundColor: Colors.white,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: sel ? Colors.white : const Color(0xFF172033),
                  ),
                  onSelected: (_) => setState(() => _category = c),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (_hasPhoto) ...[
                  Stack(
                    children: [
                      GestureDetector(
                        onTap: _previewPhoto,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 84,
                            height: 84,
                            child: _localPhoto != null
                                ? Image.file(_localPhoto!, fit: BoxFit.cover)
                                : CachedNetworkImage(
                                    imageUrl: _existingPhotoUrl,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Container(
                                      color: const Color(0xFFFFF6E5),
                                    ),
                                    errorWidget: (_, __, ___) => Container(
                                      color: const Color(0xFFFFF6E5),
                                      child: const Icon(
                                        Icons.restaurant_menu_rounded,
                                        color: Color(0xFFEA580C),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _localPhoto = null;
                            _photoRemoved = true;
                          }),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickPhoto,
                    icon: Icon(
                      _hasPhoto
                          ? Icons.photo_library_outlined
                          : Icons.add_photo_alternate_outlined,
                      size: 18,
                    ),
                    label: Text(
                      TranslationService.t(
                        _hasPhoto
                            ? 'dir_dish_photo_change_btn'
                            : 'dir_dish_photo_btn',
                        lang,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: const [CapitalizeFirstLetterFormatter()],
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF172033),
              ),
              decoration: _deco(
                TranslationService.t(
                  widget.isHotSprings
                      ? 'dir_price_name_label'
                      : 'dir_dish_name_label',
                  lang,
                ),
                TranslationService.t(
                  widget.isHotSprings
                      ? 'dir_price_name_hint'
                      : 'dir_dish_name_hint',
                  lang,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _priceCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF172033),
              ),
              decoration: _deco(
                TranslationService.t('dir_dish_price_label', lang),
                widget.isHotSprings ? '15000' : '1600',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              minLines: 2,
              maxLines: 6,
              maxLength: 2000,
              autofocus: widget.focusDescription,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: const [CapitalizeFirstLetterFormatter()],
              textInputAction: TextInputAction.newline,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF172033),
              ),
              decoration: _deco(
                TranslationService.t(
                  widget.isHotSprings
                      ? 'dir_price_desc_label'
                      : 'dir_dish_desc_label',
                  lang,
                ),
                TranslationService.t(
                  widget.isHotSprings
                      ? 'dir_price_desc_hint'
                      : 'dir_dish_desc_hint',
                  lang,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2864E8),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  TranslationService.t(
                    _isEdit ? 'dir_dish_save_btn' : 'dir_add_btn',
                    lang,
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
