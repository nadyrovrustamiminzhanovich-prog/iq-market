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
  final List<File> localPhotos;

  const DirectoryDishDraft({
    required this.item,
    this.localPhotos = const [],
  });

  File? get localPhoto => localPhotos.isNotEmpty ? localPhotos.first : null;
  bool get photoRemoved => item.allPhotos.isEmpty && localPhotos.isEmpty;
}

/// Модальная форма добавления / редактирования блюда меню (название, цена,
/// категория, многострочное описание и до 10 фотографий).
class DirectoryDishEditorSheet {
  static const int maxDishPhotos = 10;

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
    List<File> existingLocalPhotos = const [],
    bool focusDescription = false,
    bool isHotSprings = false,
    bool canAddPhoto = true,
    int maxPhotos = maxDishPhotos,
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
        existingLocalPhotos: existingLocalPhotos,
        focusDescription: focusDescription,
        isHotSprings: isHotSprings,
        canAddPhoto: canAddPhoto,
        maxPhotos: maxPhotos,
      ),
    );
    return result;
  }
}

class _DishEditorBody extends StatefulWidget {
  final String lang;
  final DirectoryMenuItem? existingDish;
  final File? existingLocalPhoto;
  final List<File> existingLocalPhotos;
  final bool focusDescription;
  final bool isHotSprings;
  final bool canAddPhoto;
  final int maxPhotos;

  const _DishEditorBody({
    required this.lang,
    this.existingDish,
    this.existingLocalPhoto,
    this.existingLocalPhotos = const [],
    this.focusDescription = false,
    this.isHotSprings = false,
    this.canAddPhoto = true,
    this.maxPhotos = DirectoryDishEditorSheet.maxDishPhotos,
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
  late List<String> _existingPhotoUrls;
  late List<File> _localPhotos;
  bool _pickingPhotos = false;

  bool get _isEdit => widget.existingDish != null;
  int get _totalPhotos => _existingPhotoUrls.length + _localPhotos.length;
  int get _effectiveMaxPhotos =>
      widget.canAddPhoto ? widget.maxPhotos : _totalPhotos;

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
    _existingPhotoUrls = List<String>.from(dish?.allPhotos ?? const []);
    _localPhotos = List<File>.from(widget.existingLocalPhotos);
    if (widget.existingLocalPhoto != null &&
        !_localPhotos.any((f) => f.path == widget.existingLocalPhoto!.path)) {
      _localPhotos.add(widget.existingLocalPhoto!);
    }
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

  Future<void> _pickPhotos() async {
    if (_pickingPhotos) return;
    final remaining = _effectiveMaxPhotos - _totalPhotos;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            TranslationService.t('dir_dish_photo_max_err', widget.lang),
          ),
        ),
      );
      return;
    }
    _pickingPhotos = true;
    try {
      if (remaining == 1) {
        final x = await _picker.pickImage(source: ImageSource.gallery);
        if (x != null && mounted) {
          setState(() => _localPhotos.add(File(x.path)));
        }
      } else {
        final list = await _picker.pickMultiImage();
        if (list.isNotEmpty && mounted) {
          setState(() {
            for (final x in list.take(remaining)) {
              _localPhotos.add(File(x.path));
            }
          });
        }
      }
    } on PlatformException {
      // Игнорируем повторное нажатие, если системный выбор фото уже открыт.
    } finally {
      _pickingPhotos = false;
    }
  }

  List<DirectoryPhotoSource> _allSources() => [
        ..._existingPhotoUrls.map(DirectoryPhotoSource.url),
        ..._localPhotos.map(DirectoryPhotoSource.file),
      ];

  void _previewAt(int index) {
    final sources = _allSources();
    if (index < 0 || index >= sources.length) return;
    DirectoryPhotoViewer.openSources(
      context,
      sources,
      initialIndex: index,
      title: _nameCtrl.text.trim(),
    );
  }

  void _removeAt(int index) {
    setState(() {
      if (index < _existingPhotoUrls.length) {
        _existingPhotoUrls.removeAt(index);
      } else {
        final fileIndex = index - _existingPhotoUrls.length;
        if (fileIndex >= 0 && fileIndex < _localPhotos.length) {
          _localPhotos.removeAt(fileIndex);
        }
      }
    });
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
    final keptUrls = List<String>.from(_existingPhotoUrls);

    Navigator.pop(
      context,
      DirectoryDishDraft(
        item: DirectoryMenuItem(
          id: id,
          name: name,
          category: _category,
          price: price,
          description: DirectoryActionHelpers.capitalizeFirst(_descCtrl.text),
          photoUrl: keptUrls.isNotEmpty ? keptUrls.first : '',
          photoUrls: keptUrls,
        ),
        localPhotos: List<File>.from(_localPhotos),
      ),
    );
  }

  Widget _buildPhotoTile(int index, String lang) {
    final bool isRemote = index < _existingPhotoUrls.length;
    final Widget imageWidget = isRemote
        ? CachedNetworkImage(
            imageUrl: _existingPhotoUrls[index],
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
          )
        : Image.file(
            _localPhotos[index - _existingPhotoUrls.length],
            fit: BoxFit.cover,
          );

    return SizedBox(
      width: 82,
      height: 82,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: () => _previewAt(index),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: imageWidget,
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              key: ValueKey('dish_photo_remove_$index'),
              onTap: () => _removeAt(index),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final canAddMore = _totalPhotos < _effectiveMaxPhotos;
    final photoCounterLabel = '$_totalPhotos/$_effectiveMaxPhotos';
    final photosHeader = TranslationService.t('dir_photos', lang);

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
              children: [
                Flexible(
                  child: Text(
                    photosHeader,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF172033),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '($photoCounterLabel)',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2864E8),
                  ),
                ),
              ],
            ),
            if (_totalPhotos > 0) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 86,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _totalPhotos + (canAddMore ? 1 : 0),
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, index) {
                    if (index < _totalPhotos) {
                      return Center(child: _buildPhotoTile(index, lang));
                    }
                    return Center(
                      child: GestureDetector(
                        onTap: _pickPhotos,
                        child: Container(
                          width: 82,
                          height: 82,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF4F7FC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFFC7D9FA),
                            ),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            size: 28,
                            color: Color(0xFF2864E8),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const ValueKey('dish_add_photo_btn'),
                onPressed: _pickPhotos,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: Text(
                  '${TranslationService.t('dir_dish_photo_btn', lang)} ($photoCounterLabel)',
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
