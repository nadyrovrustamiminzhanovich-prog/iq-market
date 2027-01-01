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

  static const List<String> hotelsCategories = [
    'Стандарт',
    'Полулюкс',
    'Люкс',
    'Семейный',
    'Хостел / Койко-место',
    'Другое',
  ];

  static const List<String> flowersCategories = [
    'Букеты',
    'Розы',
    'Композиции в коробке',
    'Комнатные растения',
    'Шары и подарки',
    'Свадебные букеты',
    'Другое',
  ];

  static const List<String> medicineCategories = [
    'Приём врача',
    'Диагностика',
    'Лечение',
    'УЗИ / Рентген',
    'Анализы',
    'Другое',
  ];

  static const List<String> autoServicesCategories = [
    'Диагностика',
    'Ходовая',
    'Двигатель',
    'Электрика',
    'Шиномонтаж',
    'Другое',
  ];

  static const List<String> mastersCategories = [
    'Сантехника',
    'Электрика',
    'Ремонт техники',
    'Строительство',
    'Сварка',
    'Другое',
  ];

  static const List<String> emergencyCategories = [
    'Приёмная',
    'Отдел',
    'Дежурная часть',
    'Справочная',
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
    DirectorySection? section,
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
        section: section,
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
  final DirectorySection? section;
  final bool canAddPhoto;
  final int maxPhotos;

  const _DishEditorBody({
    required this.lang,
    this.existingDish,
    this.existingLocalPhoto,
    this.existingLocalPhotos = const [],
    this.focusDescription = false,
    this.isHotSprings = false,
    this.section,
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
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _descCtrl;
  late String _category;
  late final List<String> _categories;
  late List<String> _existingPhotoUrls;
  late List<File> _localPhotos;
  bool _pickingPhotos = false;
  String? _nameError;
  String? _priceError;

  DirectorySection get _effectiveSection =>
      widget.section ??
      (widget.isHotSprings
          ? DirectorySection.hotSprings
          : DirectorySection.cafe);
  bool get _isHotSprings => _effectiveSection == DirectorySection.hotSprings;
  bool get _isHotels => _effectiveSection == DirectorySection.hotels;
  bool get _isFlowers => _effectiveSection == DirectorySection.flowers;
  bool get _isRoomSection => _isHotSprings || _isHotels;
  bool get _isMedicine => _effectiveSection == DirectorySection.medicine;
  bool get _isAutoServices =>
      _effectiveSection == DirectorySection.autoServices;
  bool get _isMasters => _effectiveSection == DirectorySection.masters;
  bool get _isEmergency => _effectiveSection == DirectorySection.emergency;
  bool get _isService => _isMedicine || _isAutoServices || _isMasters;
  bool get _priceOptional =>
      _isMedicine ||
      _isAutoServices ||
      _isMasters ||
      _isRoomSection ||
      _isFlowers;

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
    _phoneCtrl = TextEditingController(text: dish?.phone ?? '');
    _descCtrl = TextEditingController(text: dish?.description ?? '');

    final existingCat = dish?.category.trim() ?? '';
    _categories = _isHotels
        ? [...DirectoryDishEditorSheet.hotelsCategories]
        : _isFlowers
            ? [...DirectoryDishEditorSheet.flowersCategories]
            : _isHotSprings
            ? [...DirectoryDishEditorSheet.hotSpringsCategories]
            : _isMedicine
            ? [...DirectoryDishEditorSheet.medicineCategories]
            : _isAutoServices
                ? [...DirectoryDishEditorSheet.autoServicesCategories]
                : _isMasters
                    ? [...DirectoryDishEditorSheet.mastersCategories]
                    : _isEmergency
                        ? [...DirectoryDishEditorSheet.emergencyCategories]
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
    _phoneCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  InputDecoration _deco(String label, String hint, {String? errorText}) {
    final bool hasReqStar = label.endsWith(' *');
    final labelStyle = GoogleFonts.inter(
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      color: const Color(0xFF172033),
    );
    return InputDecoration(
      labelText: hasReqStar ? null : label,
      label: hasReqStar
          ? Text.rich(
              TextSpan(
                text: label.substring(0, label.length - 2),
                style: labelStyle,
                children: [
                  TextSpan(
                    text: ' *',
                    style: labelStyle.copyWith(color: const Color(0xFFE11D48)),
                  ),
                ],
              ),
            )
          : null,
      hintText: hint,
      errorText: errorText,
      errorMaxLines: 2,
      errorStyle: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: const Color(0xFFE11D48),
      ),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: labelStyle,
      floatingLabelStyle: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF172033),
      ),
      hintStyle: GoogleFonts.inter(
        fontSize: 13.5,
        color: const Color(0xFF94A3B8),
      ),
      filled: true,
      fillColor:
          errorText != null ? const Color(0xFFFFF5F5) : const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFDCE5F2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: errorText != null
              ? const Color(0xFFE11D48)
              : const Color(0xFFDCE5F2),
          width: errorText != null ? 1.5 : 1.0,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE11D48), width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE11D48), width: 1.8),
      ),
    );
  }

  Future<void> _pickPhotos() async {
    if (_pickingPhotos) return;
    final remaining = _effectiveMaxPhotos - _totalPhotos;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            TranslationService.t(
              (_isRoomSection || _isService || _isEmergency || _isFlowers)
                  ? 'dir_item_photo_max_err'
                  : 'dir_dish_photo_max_err',
              widget.lang,
            ),
          ),
        ),
      );
      return;
    }
    _pickingPhotos = true;
    try {
      if (remaining == 1) {
        final x = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1440,
          maxHeight: 1440,
          imageQuality: 90,
        );
        if (x != null && mounted) {
          setState(() => _localPhotos.add(File(x.path)));
        }
      } else {
        final list = await _picker.pickMultiImage(
          maxWidth: 1440,
          maxHeight: 1440,
          imageQuality: 90,
          limit: remaining,
        );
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
    final price = _isEmergency ? 0 : (int.tryParse(_priceCtrl.text.trim()) ?? 0);
    final String? nameErr = name.isEmpty
        ? TranslationService.t(
            _isEmergency
                ? 'dir_contact_name_err'
                : _isFlowers
                    ? 'dir_product_name_err'
                    : _isService
                        ? 'dir_service_name_err'
                        : 'dir_dish_err',
            widget.lang,
          )
        : null;
    final String? priceErr = (!_isEmergency && !_priceOptional && price <= 0)
        ? TranslationService.t('dir_dish_err', widget.lang)
        : null;
    if (nameErr != null || priceErr != null) {
      HapticFeedback.mediumImpact();
      setState(() {
        _nameError = nameErr;
        _priceError = priceErr;
      });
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
          category: _isService ? '' : _category,
          price: price,
          description: DirectoryActionHelpers.capitalizeFirst(_descCtrl.text),
          photoUrl: keptUrls.isNotEmpty ? keptUrls.first : '',
          photoUrls: keptUrls,
          phone: _isEmergency ? _phoneCtrl.text.trim() : '',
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
              color: _effectiveSection.gradientColors.first,
            ),
            errorWidget: (_, __, ___) => Container(
              color: _effectiveSection.gradientColors.first,
              child: Icon(
                _effectiveSection.fallbackIcon,
                color: _effectiveSection.accentColor,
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

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF7F9FC),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(bottom: BorderSide(color: Color(0xFFEEF2F8))),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: Color(0xFF172033),
                  ),
                ),
                Expanded(
                  child: Text(
                    TranslationService.t(
                      _isRoomSection
                          ? (_isEdit
                              ? 'dir_edit_room_title'
                              : 'dir_add_room_title')
                          : _isFlowers
                              ? (_isEdit
                                  ? 'dir_edit_product_title'
                                  : 'dir_add_product_title')
                              : _isEmergency
                                  ? (_isEdit
                                      ? 'dir_edit_contact_title'
                                      : 'dir_add_contact_title')
                                  : _isService
                                      ? (_isEdit
                                          ? 'dir_edit_service_title'
                                          : 'dir_add_service_title')
                                      : (_isEdit
                                          ? 'dir_dish_edit_title'
                                          : 'dir_add_dish_title'),
                      lang,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF172033),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Card 1: Photos
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFEEF2F8)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                photosHeader,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF172033),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '($photoCounterLabel)',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF2563EB),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 86,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _totalPhotos + 1,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, index) {
                              if (index < _totalPhotos) {
                                return Center(
                                  child: _buildPhotoTile(index, lang),
                                );
                              }
                              return Center(
                                child: GestureDetector(
                                  key: const ValueKey('dish_add_photo_btn'),
                                  onTap: _pickPhotos,
                                  child: CustomPaint(
                                    painter: _DashedRRectPainter(
                                      color: canAddMore
                                          ? const Color(0xFF93B4F5)
                                          : const Color(0xFFCBD5E1),
                                      radius: 14,
                                      strokeWidth: 1.4,
                                      dashLength: 5,
                                      gapLength: 4,
                                    ),
                                    child: Container(
                                      width: 84,
                                      height: 84,
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: canAddMore
                                            ? const Color(0xFFF4F8FF)
                                            : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.add_photo_alternate_outlined,
                                            size: 24,
                                            color: canAddMore
                                                ? const Color(0xFF2563EB)
                                                : const Color(0xFF94A3B8),
                                          ),
                                          const SizedBox(height: 4),
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              '+ ${TranslationService.t('dir_add_btn', lang)}',
                                              maxLines: 1,
                                              style: GoogleFonts.inter(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                                color: canAddMore
                                                    ? const Color(0xFF2563EB)
                                                    : const Color(0xFF94A3B8),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Card 2: Unified main info & description
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE6EDF7)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _nameCtrl,
                          maxLength: 100,
                          textCapitalization: TextCapitalization.sentences,
                          inputFormatters: const [
                            CapitalizeFirstLetterFormatter(),
                          ],
                          onChanged: (_) {
                            if (_nameError != null) {
                              setState(() => _nameError = null);
                            }
                          },
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF172033),
                          ),
                          decoration: _deco(
                            TranslationService.t(
                              _isRoomSection
                                  ? 'dir_room_name_label'
                                  : _isFlowers
                                      ? 'dir_product_name_label'
                                      : _isEmergency
                                          ? 'dir_contact_name_label'
                                          : _isMedicine
                                              ? 'dir_service_name_med_label'
                                              : (_isAutoServices || _isMasters)
                                                  ? 'dir_service_name_auto_label'
                                                  : 'dir_dish_name_label',
                              lang,
                            ),
                            TranslationService.t(
                              _isRoomSection
                                  ? 'dir_room_name_hint'
                                  : _isFlowers
                                      ? 'dir_product_name_hint'
                                      : _isEmergency
                                          ? 'dir_contact_name_hint'
                                          : _isMedicine
                                              ? 'dir_service_name_med_hint'
                                              : _isMasters
                                                  ? 'dir_service_name_master_hint'
                                                  : _isAutoServices
                                                      ? 'dir_service_name_auto_hint'
                                                      : 'dir_dish_name_hint',
                              lang,
                            ),
                            errorText: _nameError,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (_isEmergency)
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF172033),
                            ),
                            decoration: _deco(
                              TranslationService.t(
                                'dir_contact_phone_label',
                                lang,
                              ),
                              TranslationService.t(
                                'dir_contact_phone_hint',
                                lang,
                              ),
                            ),
                          )
                        else
                          TextField(
                            controller: _priceCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) {
                              if (_priceError != null) {
                                setState(() => _priceError = null);
                              }
                            },
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF172033),
                            ),
                            decoration: _deco(
                              TranslationService.t(
                                _isRoomSection
                                    ? 'dir_room_price_opt_label'
                                    : _priceOptional
                                        ? 'dir_price_optional_label'
                                        : 'dir_dish_price_label',
                                lang,
                              ),
                              _isRoomSection
                                  ? TranslationService.t(
                                      'dir_room_price_opt_hint',
                                      lang,
                                    )
                                  : _priceOptional
                                      ? TranslationService.t(
                                          'dir_price_optional_hint',
                                          lang,
                                        )
                                      : _isMedicine
                                          ? '3000'
                                          : '1600',
                              errorText: _priceError,
                            ).copyWith(
                              suffixText: '₸',
                              suffixStyle: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        if (!_isService) ...[
                          const SizedBox(height: 16),
                          Text(
                            TranslationService.t('category', lang),
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF172033),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: _categories.map((c) {
                              final sel = _category == c;
                              return GestureDetector(
                                onTap: () => setState(() => _category = c),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sel
                                        ? const Color(0xFF2563EB)
                                        : const Color(0xFFF2F6FE),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    TranslationService
                                        .translateDirectorySubCategory(c, lang),
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: sel
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: sel
                                          ? Colors.white
                                          : const Color(0xFF172033),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextField(
                          controller: _descCtrl,
                          minLines: 2,
                          maxLines: 6,
                          maxLength: 2000,
                          autofocus: widget.focusDescription,
                          textCapitalization: TextCapitalization.sentences,
                          inputFormatters: const [
                            CapitalizeFirstLetterFormatter(),
                          ],
                          textInputAction: TextInputAction.newline,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF172033),
                          ),
                          decoration: _deco(
                            TranslationService.t(
                              _isRoomSection
                                  ? 'dir_room_desc_label'
                                  : _isFlowers
                                      ? 'dir_product_desc_label'
                                      : _isEmergency
                                          ? 'dir_contact_desc_label'
                                          : _isService
                                              ? 'dir_service_desc_label'
                                              : 'dir_dish_desc_label',
                              lang,
                            ),
                            TranslationService.t(
                              _isRoomSection
                                  ? 'dir_room_desc_hint'
                                  : _isFlowers
                                      ? 'dir_product_desc_hint'
                                      : _isEmergency
                                          ? 'dir_contact_desc_hint'
                                          : _isService
                                              ? 'dir_service_desc_hint'
                                              : 'dir_dish_desc_hint',
                              lang,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(context).viewInsets.bottom + 12,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFEEF2F8))),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  TranslationService.t(
                    _isRoomSection
                        ? 'dir_save_room_btn'
                        : _isFlowers
                            ? 'dir_save_product_btn'
                            : _isEmergency
                                ? 'dir_save_contact_btn'
                                : _isService
                                    ? 'dir_save_service_btn'
                                    : (_isEdit ? 'dir_dish_save_btn' : 'dir_add_btn'),
                    lang,
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double strokeWidth;
  final double dashLength;
  final double gapLength;

  const _DashedRRectPainter({
    required this.color,
    this.radius = 14,
    this.strokeWidth = 1.4,
    this.dashLength = 5,
    this.gapLength = 4,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.dashLength != dashLength ||
      oldDelegate.gapLength != gapLength;
}
