import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/ad_photo_entry.dart';
import 'package:iqmarket/models/user_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/widgets/auth_gate_bottom_sheet.dart';
import 'package:iqmarket/data/category_data.dart';
import 'package:iqmarket/data/kazakhstan_locations.dart';
import 'package:iqmarket/screens/product_details_screen.dart';
import 'package:iqmarket/screens/video_trimmer_screen.dart';
import 'package:iqmarket/utils/formatters.dart';
import 'package:iqmarket/services/ad_draft_service.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import 'dart:async';
import 'package:iqmarket/widgets/post_ad/category_selector.dart';
import 'package:iqmarket/widgets/post_ad/location_selector.dart';
import 'package:iqmarket/widgets/post_ad/image_picker_section.dart';
import 'package:lottie/lottie.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/category_auto_detector.dart';
import 'package:iqmarket/screens/help_center_screen.dart';

import 'package:iqmarket/widgets/phone_required_bottom_sheet.dart';
import '../widgets/post_ad/post_ad_components.dart';
import '../widgets/post_ad/category_specs_widgets.dart';

class PostAdScreen extends StatefulWidget {
  final String lang;
  final AdModel? initialAd;
  const PostAdScreen({super.key, required this.lang, this.initialAd});

  @override
  State<PostAdScreen> createState() => _PostAdScreenState();
}

class _PostAdScreenState extends State<PostAdScreen> with WidgetsBindingObserver {
  // --- Controllers ---
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _malWeightController = TextEditingController();
  final _malBreedController = TextEditingController();
  final _reAreaController = TextEditingController();
  final _carMileageController = TextEditingController();
  final _carEngineController = TextEditingController();
  final _phoneController = TextEditingController();
  final _phoneMask = MaskTextInputFormatter(
    mask: '+7 (###) ###-##-##',
    filter: {"#": RegExp(r'[0-9]')},
    type: MaskAutoCompletionType.lazy,
  );

  // --- State Variables ---
  final _categoryFieldKey = GlobalKey();
  final _titleFieldKey = GlobalKey();
  final _descFieldKey = GlobalKey();
  final _priceFieldKey = GlobalKey();
  final _phoneFieldKey = GlobalKey();
  String? _categoryError;
  String? _titleError;
  String? _descriptionError;
  String? _priceError;
  String? _phoneError;

  String _selectedCategory = 'all'; // Usually ID or key
  String? _selectedSubCategory;
  bool _isCategoryUserOverridden = false;
  bool _isAutoDetectedCategory = false;
  String _selectedLocation = 'Чунджа';
  String? _condition;
  bool _isNegotiablePrice = false;
  bool _bargainAvailable = false;
  bool _canExchange = false;
  bool _hasDelivery = false;
  bool _isLoading = false;
  bool _isSubmitting = false;
  String _uploadStatus = '';
  static const int _maxPhotos = 8;
  static const double _sectionGap = 20;
  static const double _fieldGap = 16;
  static const double _counterFieldGap = 6;
  static const double _labelGap = 8;
  Timer? _draftDebounce;
  bool _draftClearedOnSubmit = false;
  bool _hadDraftContent = false;

  void _onTitleOrDescriptionInput() {
    _saveDraft();
    if (_isCategoryUserOverridden) return;
    final result = CategoryAutoDetector.detect(_titleController.text, _descriptionController.text);
    if (result != null) {
      if (_selectedCategory != result.categoryId || _selectedSubCategory != result.subCategoryId) {
        setState(() {
          _selectedCategory = result.categoryId;
          _selectedSubCategory = result.subCategoryId;
          _isAutoDetectedCategory = true;
        });
      }
    }
  }
  
  // Media
  final List<AdPhotoEntry> _photos = [];
  List<File> get _localImageFiles =>
      _photos.where((p) => p.isLocal).map((p) => p.localFile!).toList();
  List<String> get _networkImageUrls =>
      _photos.where((p) => p.isNetwork).map((p) => p.networkUrl!).toList();
  File? _videoFile;
  // Видео уже загруженного объявления (URL) — отдельно от _videoFile
  // (локальный файл нового/только что снятого видео). Раньше при
  // редактировании это поле не заполнялось вообще: форма не показывала
  // существующее видео и не давала его удалить, а при сохранении
  // AdService тихо стирал video_url в Firestore, считая, что видео нет.
  String? _existingVideoUrl;
  final ImagePicker _picker = ImagePicker();
  bool _isPickingMedia = false;

  // Car specifics
  String? _carBrand, _carModel, _carYear, _carBody, _carTransmission, _carDrive, _carFuel, _carColor;
  // RE specifics
  String? _reRooms, _reFloor;

  UserModel? _currentUser;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Мгновенная синхронная инициализация черновика за 0 мс (без ожидания
    // сети и без Future-гонок), чтобы поля не моргали и не перезаписывались.
    if (widget.initialAd != null) {
      _fillFromAd(widget.initialAd!);
    } else {
      _loadDraftSync();
    }
    _loadUser();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      if (widget.initialAd == null && !_draftClearedOnSubmit) {
        _flushDraftNow();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftDebounce?.cancel();
    // Гарантируем сохранение последних введённых символов/полей до dispose контроллеров
    if (widget.initialAd == null && !_draftClearedOnSubmit) {
      _flushDraftNow();
    }
    _phoneController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _malWeightController.dispose();
    _malBreedController.dispose();
    _reAreaController.dispose();
    _carMileageController.dispose();
    _carEngineController.dispose();
    super.dispose();
  }

  void _loadUser() async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _currentUser = await UserService.getUserById(uid);
    
    // 🔒 Pre-fill phone number from profile / verified_phone
    if (_currentUser != null) {
      try {
        final docSnap = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        final docData = docSnap.data();
        final String profilePhone = (docData?['verified_phone'] ?? docData?['phone'] ?? _currentUser!.phone).toString().trim();
        if (profilePhone.isNotEmpty) {
          final digits = profilePhone.replaceAll(RegExp(r'\D'), '');
          String localDigits = digits;
          if (digits.length == 11 && (digits.startsWith('7') || digits.startsWith('8'))) {
            localDigits = digits.substring(1);
          } else if (digits.length > 11) {
            localDigits = digits.substring(digits.length - 10);
          }
          if (mounted && _phoneController.text.isEmpty) {
            setState(() {
              _phoneController.text = _phoneMask.maskText(localDigits);
            });
          }
        }
      } catch (e) {
        debugPrint('[PostAd] Error loading verified phone: $e');
      }
    }
  }

  void _fillFromAd(AdModel ad) {
    _titleController.text = ad.title;
    _descriptionController.text = ad.description;
    if (ad.price <= 0) {
      _isNegotiablePrice = true;
      _priceController.clear();
    } else {
      _isNegotiablePrice = false;
      _priceController.text = ad.price.toInt().toString();
    }
    _selectedCategory = ad.category;
    _selectedLocation = ad.location;
    _condition = ad.condition;
    _bargainAvailable = ad.isBargainAllowed;
    _canExchange = ad.canExchange;
    _hasDelivery = ad.hasDelivery;
    _photos
      ..clear()
      ..addAll(ad.images.map(AdPhotoEntry.network));
    _existingVideoUrl = ad.videoUrl;
    if (ad.userPhone != null && ad.userPhone!.isNotEmpty) {
      final digits = ad.userPhone!.replaceAll(RegExp(r'\D'), '');
      String localDigits = digits;
      if (digits.length == 11 && (digits.startsWith('7') || digits.startsWith('8'))) {
        localDigits = digits.substring(1);
      } else if (digits.length > 11) {
        localDigits = digits.substring(digits.length - 10);
      }
      _phoneController.text = _phoneMask.maskText(localDigits);
    }
    if (ad.extraFields != null) {
      _selectedSubCategory = ad.extraFields!['subCategory'] as String?;
      if (ad.category == 'Авто') {
        _carBrand = ad.extraFields!['carBrand'] as String?;
        _carModel = ad.extraFields!['carModel'] as String?;
        _carYear = ad.extraFields!['carYear'] as String?;
        _carBody = ad.extraFields!['carBody'] as String?;
        _carTransmission = ad.extraFields!['carTransmission'] as String?;
        _carDrive = ad.extraFields!['carDrive'] as String?;
        _carFuel = ad.extraFields!['carFuel'] as String?;
        _carColor = ad.extraFields!['carColor'] as String?;
        _carMileageController.text = ad.extraFields!['carMileage']?.toString() ?? '';
        _carEngineController.text = ad.extraFields!['carEngine']?.toString() ?? '';
      } else if (ad.category == 'Недвижимость') {
        _reRooms = ad.extraFields!['reRooms'] as String?;
        _reFloor = ad.extraFields!['reFloor'] as String?;
        _reAreaController.text = ad.extraFields!['reArea']?.toString() ?? '';
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = CategoryData.categories;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          widget.initialAd != null 
              ? TranslationService.t('edit_ad', widget.lang) 
              : TranslationService.t('post_ad', widget.lang), 
          style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 18, color: const Color(0xFF0F172A)),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)), 
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_hasDraftContent && !_isLoading && !_isSubmitting)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined, color: Color(0xFF667085), size: 22),
              tooltip: _clearDraftTooltip(),
              onPressed: _confirmClearDraft,
            ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (ctx) => HelpCenterScreen(lang: widget.lang))),
              child: Container(
                width: 26,
                height: 26,
                margin: const EdgeInsets.symmetric(vertical: 15),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFF0F172A), width: 1.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: const Text(
                  '?',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: PopScope(
        canPop: !_isLoading && !_isSubmitting,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (!_isLoading && !_isSubmitting) {
            Navigator.of(context).maybePop();
          }
        },
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ImagePickerSection(
                    photos: _photos,
                    videoFile: _videoFile,
                    existingVideoUrl: _existingVideoUrl,
                    onPickImages: (_isLoading || _isPickingMedia) ? () {} : () => _pickMedia(false),
                    onPickVideo: (_isLoading || _isPickingMedia) ? () {} : () => _pickMedia(true),
                    onRemovePhoto: (i) => setState(() {
                      if (i >= 0 && i < _photos.length) _photos.removeAt(i);
                      _saveDraft(immediate: true);
                    }),
                    onReorderPhotos: (oldIndex, newIndex) => setState(() {
                      final reordered = AdPhotoOrderHelper.reorder(_photos, oldIndex, newIndex);
                      _photos
                        ..clear()
                        ..addAll(reordered);
                      _saveDraft(immediate: true);
                    }),
                    onMakeCover: (index) => setState(() {
                      final reordered = AdPhotoOrderHelper.moveToFront(_photos, index);
                      _photos
                        ..clear()
                        ..addAll(reordered);
                      _saveDraft(immediate: true);
                    }),
                    onRemoveVideo: () => setState(() { _videoFile = null; _saveDraft(immediate: true); }),
                    onRemoveExistingVideo: () => setState(() { _existingVideoUrl = null; }),
                  ),
                  const SizedBox(height: _sectionGap),
                  CategorySelector(
                    key: _categoryFieldKey,
                    categories: categories,
                    selectedCategoryId: _selectedCategory,
                    selectedSubCategoryId: _selectedSubCategory,
                    isAutoDetected: _isAutoDetectedCategory,
                    isRequired: true,
                    errorText: _categoryError,
                    onCategorySelected: (cat) => setState(() { 
                      _selectedCategory = cat; 
                      _selectedSubCategory = null; 
                      _isCategoryUserOverridden = true;
                      _isAutoDetectedCategory = false;
                      _categoryError = null;
                      if (_selectedCategory == 'Отдам даром' || _selectedCategory == 'Бюро находок') {
                        _priceError = null;
                      }
                      _saveDraft(immediate: true); 
                    }),
                    onSubCategorySelected: (sub) => setState(() { 
                      _selectedSubCategory = sub; 
                      _saveDraft(immediate: true); 
                    }),
                  ),
                  _buildCategorySpecs(),
                  const SizedBox(height: _sectionGap),
                  _buildFormFields(),
                  const SizedBox(height: _sectionGap),
                  _buildOptions(),
                  const SizedBox(height: _sectionGap),
                  _buildActionButtons(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
            if (_isLoading) _buildLoadingOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildFormFields() => Column(children: [
    PostAdInput(
      key: _titleFieldKey,
      label: TranslationService.t('title_label', widget.lang), 
      controller: _titleController, 
      hint: TranslationService.t('title_hint', widget.lang), 
      isRequired: true, 
      errorText: _titleError,
      maxLength: 50, 
      onChanged: (_) {
        if (_titleError != null && _titleController.text.trim().length >= 5) {
          setState(() => _titleError = null);
        }
        _onTitleOrDescriptionInput();
      },
    ),
    const SizedBox(height: _counterFieldGap),
    PostAdInput(
      key: _descFieldKey,
      label: TranslationService.t('description_label', widget.lang), 
      controller: _descriptionController, 
      hint: TranslationService.t('description_hint', widget.lang), 
      isRequired: true,
      errorText: _descriptionError,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      minLines: 4,
      maxLines: 12,
      maxLength: 2000,
      onChanged: (_) {
        if (_descriptionError != null && _descriptionController.text.trim().length >= 10) {
          setState(() => _descriptionError = null);
        }
        _onTitleOrDescriptionInput();
      },
    ),
    const SizedBox(height: _counterFieldGap),
    if (_selectedCategory != 'Отдам даром' && _selectedCategory != 'Бюро находок') ...[
      if (!_isNegotiablePrice)
        PostAdInput(
          key: _priceFieldKey,
          label: TranslationService.t('price_label', widget.lang),
          headerTrailing: _buildNegotiableChip(),
          controller: _priceController,
          hint: TranslationService.t('price_hint', widget.lang),
          keyboardType: TextInputType.number,
          isRequired: true,
          errorText: _priceError,
          inputFormatters: [PriceInputFormatter()],
          onChanged: (_) {
            final cleaned = _priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
            if (_priceError != null && (double.tryParse(cleaned) ?? 0) > 0) {
              setState(() => _priceError = null);
            }
            _saveDraft();
          },
          prefixIcon: const Icon(Icons.local_offer_outlined, color: Color(0xFF667085), size: 20),
          suffixText: '₸',
        )
      else ...[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  TranslationService.t('price_label', widget.lang),
                  style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 15, color: const Color(0xFF0F172A)),
                ),
              ],
            ),
            _buildNegotiableChip(),
          ],
        ),
        const SizedBox(height: _labelGap),
        _buildNegotiableCard(),
      ],
      const SizedBox(height: _fieldGap),
    ],
    PostAdInput(
      key: _phoneFieldKey,
      label: TranslationService.t('phone_contact', widget.lang), 
      controller: _phoneController, 
      hint: '+7 (700) 000-00-00', 
      keyboardType: TextInputType.phone, 
      isRequired: true, 
      errorText: _phoneError,
      inputFormatters: [_phoneMask], 
      onChanged: (_) {
        if (_phoneError != null && _phoneController.text.replaceAll(RegExp(r'\D'), '').length == 11) {
          setState(() => _phoneError = null);
        }
        _saveDraft();
      },
      prefixIcon: const Icon(Icons.phone_outlined, color: Color(0xFF667085), size: 20),
    ),
    const SizedBox(height: _fieldGap),
    LocationSelector(
      selectedLocation: _selectedLocation, 
      displayCities: KazakhstanLocations.getAllLocations(),
      onLocationSelected: (loc) => setState(() { _selectedLocation = loc; _saveDraft(immediate: true); })
    ),
    if (_selectedCategory != 'Малбазар' && _selectedCategory != 'Недвижимость' && _selectedCategory != 'Бюро находок') ...[
      const SizedBox(height: _fieldGap),
      _buildConditionSelector(),
    ],
  ]);

  Widget _buildCategorySpecs() {
    Widget child = const SizedBox.shrink();
    if (_selectedCategory == 'Авто') {
      final vehicleSubs = ['cars', 'trucks', 'moto', 'special'];
      if (_selectedSubCategory != null && vehicleSubs.contains(_selectedSubCategory)) {
        child = CarSpecsWidget(
          carBrand: _carBrand,
          carModel: _carModel,
          carYear: _carYear,
          carBody: _carBody,
          carTransmission: _carTransmission,
          carDrive: _carDrive,
          carFuel: _carFuel,
          carColor: _carColor,
          carMileageController: _carMileageController,
          carEngineController: _carEngineController,
          onSelect: (f, v) => setState(() {
            if (f == 'carBrand') _carBrand = v;
            if (f == 'carModel') _carModel = v;
            if (f == 'carYear') _carYear = v;
            if (f == 'carBody') _carBody = v;
            if (f == 'carTransmission') _carTransmission = v;
            if (f == 'carDrive') _carDrive = v;
            if (f == 'carFuel') _carFuel = v;
            if (f == 'carColor') _carColor = v;
            _saveDraft(immediate: true);
          }),
        );
      }
    } else if (_selectedCategory == 'Недвижимость') {
      child = RealEstateSpecsWidget(
        reRooms: _reRooms,
        reFloor: _reFloor,
        reAreaController: _reAreaController,
        onSelect: (f, v) => setState(() {
          if (f == 'reRooms') _reRooms = v;
          if (f == 'reFloor') _reFloor = v;
          _saveDraft(immediate: true);
        }),
      );
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      child: child is SizedBox
          ? child
          : Padding(
              padding: const EdgeInsets.only(top: _sectionGap),
              child: child,
            ),
    );
  }

  Widget _buildToggleTile({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFE8F1FE) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFF2563EB)
                    : const Color(0xFFE2E8F0),
                width: isSelected ? 1.4 : 1.2,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected
                      ? const Color(0xFF2563EB)
                      : const Color(0xFF64748B),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected
                            ? const Color(0xFF2563EB)
                            : const Color(0xFF334155),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConditionSelector() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        TranslationService.t('condition', widget.lang),
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w700,
          fontSize: 15,
          color: const Color(0xFF0F172A),
        ),
      ),
      const SizedBox(height: _labelGap),
      Row(children: [
        _conditionBtn('Новый'),
        const SizedBox(width: 10),
        _conditionBtn('Б/у'),
      ]),
    ],
  );

  Widget _conditionBtn(String label) {
    final bool isSelected = _condition == label;
    final String displayLabel = label == 'Новый'
        ? TranslationService.t('cond_new', widget.lang)
        : TranslationService.t('cond_used', widget.lang);
    final IconData icon = label == 'Новый'
        ? Icons.auto_awesome_rounded
        : Icons.history_rounded;

    return _buildToggleTile(
      label: displayLabel,
      icon: icon,
      isSelected: isSelected,
      onTap: () {
        setState(() {
          _condition = _condition == label ? null : label;
          _saveDraft(immediate: true);
        });
      },
    );
  }

  Widget _buildNegotiableChip() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _isNegotiablePrice = !_isNegotiablePrice;
            if (_isNegotiablePrice) {
              _priceController.clear();
              _priceError = null;
            }
            _saveDraft(immediate: true);
          });
        },
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _isNegotiablePrice ? const Color(0xFF2864E8) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _isNegotiablePrice ? const Color(0xFF2864E8) : const Color(0xFFCBD5E1),
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _isNegotiablePrice ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                size: 15,
                color: _isNegotiablePrice ? Colors.white : const Color(0xFF667085),
              ),
              const SizedBox(width: 5),
              Text(
                TranslationService.t('by_agreement', widget.lang),
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _isNegotiablePrice ? Colors.white : const Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNegotiableCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F5FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD6E4FF), width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Color(0xFFD2E3FC),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.handshake_rounded, color: Color(0xFF2864E8), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  TranslationService.t('by_agreement', widget.lang),
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: const Color(0xFF2864E8),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.lang == 'Қазақша'
                      ? 'Баға көрсетілмейді, нақты құны сатып алушымен келісіледі'
                      : (widget.lang == 'Уйғурчә'
                          ? 'Баһа көрситилмәйду, ениқ баһаси харидар билән келишилиду'
                          : 'Сумма не указывается, цена обсуждается с покупателем напрямую'),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: const Color(0xFF667085),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptions() => Row(children: [
    _buildToggleTile(
      label: TranslationService.t('bargain_switch', widget.lang),
      icon: Icons.local_offer_outlined,
      isSelected: _bargainAvailable,
      onTap: () => setState(() {
        _bargainAvailable = !_bargainAvailable;
        _saveDraft(immediate: true);
      }),
    ),
    const SizedBox(width: 10),
    _buildToggleTile(
      label: TranslationService.t('delivery_switch', widget.lang),
      icon: Icons.local_shipping_outlined,
      isSelected: _hasDelivery,
      onTap: () => setState(() {
        _hasDelivery = !_hasDelivery;
        _saveDraft(immediate: true);
      }),
    ),
  ]);

  Widget _buildActionButtons() => Column(children: [
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F5FF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Color(0xFF2864E8), size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              TranslationService.t('ad_tip_banner', widget.lang),
              style: GoogleFonts.inter(
                fontSize: 13,
                color: const Color(0xFF1E3A8A),
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: _fieldGap),
    SizedBox(
      width: double.infinity, 
      height: 56, 
      child: OutlinedButton.icon(
        onPressed: (_isLoading || _isSubmitting) ? null : _showPreview, 
        icon: const Icon(Icons.visibility_outlined, size: 20), 
        label: Text(TranslationService.t('preview', widget.lang)), 
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF2864E8), 
          side: const BorderSide(color: Color(0xFF2864E8), width: 1.5), 
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), 
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
    ),
    const SizedBox(height: 12),
    SizedBox(
      width: double.infinity, 
      height: 56, 
      child: ElevatedButton.icon(
        onPressed: (_isLoading || _isSubmitting) ? null : _handlePublish, 
        icon: (_isLoading || _isSubmitting)
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
              )
            : const Icon(Icons.near_me_outlined, size: 20),
        label: Text(
          (_isLoading || _isSubmitting)
              ? (widget.initialAd != null 
                  ? TranslationService.t('updating', widget.lang) 
                  : TranslationService.t('publishing', widget.lang))
              : (widget.initialAd != null 
                  ? TranslationService.t('update', widget.lang) 
                  : TranslationService.t('publish', widget.lang)), 
          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2864E8), 
          disabledBackgroundColor: const Color(0xFF93C5FD),
          foregroundColor: Colors.white, 
          disabledForegroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), 
          elevation: 0,
        ),
      ),
    ),
  ]);

  Widget _buildLoadingOverlay() => AbsorbPointer(
    absorbing: true,
    child: Container(
      color: Colors.black.withValues(alpha: 0.7),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Colors.white),
            const SizedBox(height: 20),
            Text(_uploadStatus, style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );

  // --- Logic Methods ---

  Future<void> _pickMedia(bool isVideo) async {
    // 🔒 Атомарная защита от двойного клика и одновременного открытия галереи
    if (_isPickingMedia || _isLoading || _isSubmitting) return;
    _isPickingMedia = true;

    // Проверяем лимит фото ДО открытия галереи: если слотов уже нет, даже не
    // открываем пикер — раньше здесь пускали в галерею без ограничения, юзер
    // мог натыкать там хоть 20 штук, и только после возврата в приложение
    // лишние молча обрезались. Выглядело как "лимит не работает".
    int remainingSlots = 0;
    if (!isVideo) {
      remainingSlots = _maxPhotos - _photos.length;
      if (remainingSlots <= 0) {
        _isPickingMedia = false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(TranslationService.t('err_max_photos', widget.lang).replaceAll('{max}', '$_maxPhotos'))),
        );
        return;
      }
    }

    setState(() => _isLoading = true);
    try {
      if (isVideo) {
        final XFile? file = await _picker.pickVideo(source: ImageSource.gallery);
        if (file != null) {
          if (mounted) {
            Navigator.push(context, MaterialPageRoute(builder: (context) => VideoTrimmerScreen(
              videoFile: File(file.path),
              onSave: (path) {
                if (mounted) {
                  setState(() { _videoFile = File(path); _existingVideoUrl = null; _saveDraft(immediate: true); });
                }
              }
            )));
          }
        }
      } else {
        // limit: сама галерея (Android Photo Picker / iOS PHPicker) не даёт
        // отметить больше remainingSlots штук — раньше лимита не было и
        // ограничение применялось только постфактум, после возврата в приложение.
        //
        // ВАЖНО: limit допустим только >= 2. pickMultiImage прогоняет его через
        // MultiImagePickerOptions.createAndValidate, который на значении 1
        // бросает ArgumentError. Из-за этого при ровно одном свободном слоте
        // (7 фото из 8) галерея вообще не открывалась: срабатывал catch ниже и
        // пользователь получал красный тост с текстом ошибки вместо выбора
        // фото — последнее фото добавить было невозможно. На последнем слоте
        // берём одиночный pickImage: он открывает галерею в режиме выбора
        // ровно одного фото, то есть лимит соблюдён и в этом случае тоже.
        final List<XFile> picked;
        if (remainingSlots == 1) {
          final XFile? single = await _picker.pickImage(
            source: ImageSource.gallery,
            imageQuality: 90,
            maxWidth: 1600,
            maxHeight: 1600,
          );
          picked = single == null ? <XFile>[] : <XFile>[single];
        } else {
          picked = await _picker.pickMultiImage(
            imageQuality: 90,
            maxWidth: 1600,
            maxHeight: 1600,
            limit: remainingSlots,
          );
        }
        if (picked.isNotEmpty && mounted) {
          // 🛡️ Полная дедупликация: исключаем дубликаты, которые иногда возвращает
          // Android Photo Picker (Xiaomi HyperOS / Samsung) при множественном выборе
          final existingLocalFiles = _localImageFiles;
          final List<File> uniqueNewFiles = [];
          for (final xfile in picked) {
            final file = File(xfile.path);
            if (!file.existsSync()) continue;

            // 1. Проверка по совпадению абсолютного пути
            final bool alreadyHasPath = existingLocalFiles.any((f) => f.path == file.path) ||
                uniqueNewFiles.any((f) => f.path == file.path);
            if (alreadyHasPath) continue;

            // 2. Проверка по точному размеру файла в байтах (отсекает дубликаты,
            // полученные в разные временные файлы кэша)
            final int fileLength = file.lengthSync();
            final bool duplicateByLength = [...existingLocalFiles, ...uniqueNewFiles].any((existing) {
              if (!existing.existsSync()) return false;
              return fileLength > 0 && existing.lengthSync() == fileLength;
            });

            if (duplicateByLength) {
              continue;
            }

            uniqueNewFiles.add(file);
            if (uniqueNewFiles.length >= remainingSlots) break;
          }

          if (uniqueNewFiles.isNotEmpty) {
            setState(() {
              _photos.addAll(uniqueNewFiles.map(AdPhotoEntry.local));
              _saveDraft(immediate: true);
            });
          }

          if (uniqueNewFiles.length < picked.length && picked.length > remainingSlots) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(TranslationService.t('err_max_photos', widget.lang).replaceAll('{max}', '$_maxPhotos'))),
            );
          }
        }
      }
    } catch (e) {
      debugPrint("Error picking ad media: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(TranslationService.t('errSelectMedia', widget.lang).replaceAll('{error}', e.toString())),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      _isPickingMedia = false;
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handlePublish() async {
    // Второй рубеж защиты (первый — гейт на кнопке "+" в home_screen.dart):
    // без него гость, дошедший сюда любым другим путём, заполнял всю форму
    // и получал необработанное исключение из AdService.uploadAndPublishAd.
    if (UserService.currentUid == null) {
      if (mounted) {
        await AuthGateBottomSheet.show(context, message: TranslationService.t('auth_post_ad_prompt', widget.lang));
      }
      return;
    }

    // 🔒 Synchronous Atomic Double-Submit Protection
    if (_isSubmitting || _isLoading) return;

    _isSubmitting = true;
    setState(() {
      _isLoading = true;
      _uploadStatus = widget.initialAd != null
          ? TranslationService.t('updating', widget.lang)
          : TranslationService.t('publishing', widget.lang);
    });

    // Validations — highlight all skipped required fields in red simultaneously
    final bool missingCategory = _selectedCategory == 'all' || _selectedCategory.isEmpty;
    final bool missingTitle = _titleController.text.trim().length < 5;
    final bool missingDesc = _descriptionController.text.trim().length < 10;
    final priceClean = _priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final priceVal = double.tryParse(priceClean) ?? 0;
    final bool needsPrice = _selectedCategory != 'Отдам даром' && _selectedCategory != 'Бюро находок' && !_isNegotiablePrice;
    final bool missingPrice = needsPrice && priceVal <= 0;
    final unformattedPhone = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    final bool missingPhone = unformattedPhone.length != 11;

    if (missingCategory || missingTitle || missingDesc || missingPrice || missingPhone) {
      // Preserve PhoneRequiredBottomSheet convenience flow when phone is the only missing field
      if (!missingCategory && !missingTitle && !missingDesc && !missingPrice && missingPhone) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _isSubmitting = false;
          });
          final saved = await PhoneRequiredBottomSheet.showInput(
            context,
            subtitle: 'Для публикации объявления необходимо указать контактный номер телефона.',
          );
          if (saved) {
            final updatedPhone = UserService.currentUid != null ? (await UserService.getUserById(UserService.currentUid!))?.phone : null;
            final phoneToUse = (updatedPhone?.isNotEmpty == true) ? updatedPhone! : (StorageService.getString('user_phone') ?? '');
            if (phoneToUse.isNotEmpty) {
              final digits = phoneToUse.replaceAll(RegExp(r'\D'), '');
              String localDigits = digits;
              if (digits.length == 11 && (digits.startsWith('7') || digits.startsWith('8'))) {
                localDigits = digits.substring(1);
              }
              _phoneController.text = _phoneMask.maskText(localDigits);
              if (mounted) setState(() => _phoneError = null);
            }
          } else if (mounted) {
            setState(() => _phoneError = TranslationService.t('dir_phone_10_err', widget.lang));
            final phoneCtx = _phoneFieldKey.currentContext;
            if (phoneCtx != null) {
              Scrollable.ensureVisible(
                phoneCtx,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOut,
                alignment: 0.25,
              );
            }
          }
        } else {
          _isSubmitting = false;
        }
        return;
      }

      final String? catErr = missingCategory ? TranslationService.t('err_select_cat', widget.lang) : null;
      final String? titleErr = missingTitle ? TranslationService.t('err_title_short', widget.lang) : null;
      final String? descErr = missingDesc ? TranslationService.t('err_desc_short', widget.lang) : null;
      final String? priceErr = missingPrice ? TranslationService.t('err_invalid_price', widget.lang) : null;
      final String? phoneErr = missingPhone ? TranslationService.t('dir_phone_10_err', widget.lang) : null;
      final String firstErr = catErr ?? titleErr ?? descErr ?? priceErr ?? phoneErr!;
      final GlobalKey firstInvalidKey = missingCategory
          ? _categoryFieldKey
          : missingTitle
              ? _titleFieldKey
              : missingDesc
                  ? _descFieldKey
                  : missingPrice
                      ? _priceFieldKey
                      : _phoneFieldKey;

      if (mounted) {
        setState(() {
          _categoryError = catErr;
          _titleError = titleErr;
          _descriptionError = descErr;
          _priceError = priceErr;
          _phoneError = phoneErr;
          _isLoading = false;
          _isSubmitting = false;
        });
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(firstErr),
            backgroundColor: const Color(0xFFE11D48),
            behavior: SnackBarBehavior.floating,
          ),
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = firstInvalidKey.currentContext;
          if (ctx != null) {
            Scrollable.ensureVisible(
              ctx,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOut,
              alignment: 0.25,
            );
          }
        });
      } else {
        _isSubmitting = false;
      }
      return;
    }

    if (_selectedLocation.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isSubmitting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(TranslationService.t('err_select_city', widget.lang))));
      } else {
        _isSubmitting = false;
      }
      return;
    }

    try {
      final priceClean = _priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
      final id = await AdService.uploadAndPublishAd(
        title: _titleController.text,
        description: _descriptionController.text,
        price: (_selectedCategory == 'Отдам даром' || _selectedCategory == 'Бюро находок') ? '0' : priceClean,
        category: _selectedCategory,
        location: _selectedLocation,
        images: _localImageFiles,
        existingImages: _networkImageUrls,
        orderedImageSlots: AdPhotoOrderHelper.buildOrderedSlots(_photos),
        video: _videoFile,
        existingVideoUrl: _existingVideoUrl,
        condition: _condition,
        bargain: _bargainAvailable,
        exchange: _canExchange,
        delivery: _hasDelivery,
        lang: widget.lang,
        initialAdId: widget.initialAd?.id,
        userPhone: _phoneController.text,
        onStatusUpdate: (s) {
          if (mounted) setState(() => _uploadStatus = s);
        },
        extraFields: {
          'subCategory': _selectedSubCategory,
          if (_selectedCategory == 'Авто') ...{
            'carBrand': _carBrand, 'carModel': _carModel, 'carYear': _carYear,
            'carBody': _carBody, 'carTransmission': _carTransmission,
            'carDrive': _carDrive, 'carFuel': _carFuel, 'carColor': _carColor,
            'carMileage': _carMileageController.text, 'carEngine': _carEngineController.text,
          },
          if (_selectedCategory == 'Недвижимость') ...{
            'reRooms': _reRooms,
            'reFloor': _reFloor,
            'reArea': _reAreaController.text,
          },
        }
      );
      
      _draftClearedOnSubmit = true;
      _clearDraft();
      if (mounted) _showSuccessDialog(id.isNotEmpty);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${TranslationService.t('error_saving_msg', widget.lang)}: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isSubmitting = false;
        });
      } else {
        _isSubmitting = false;
      }
    }
  }

  void _showSuccessDialog(bool isApproved) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Lottie.network(
              'https://lottie.host/76b76a0d-959c-4f7d-8153-9110b1062a4b/pM6s7K2A8H.json',
              height: 140,
              repeat: false,
              errorBuilder: (context, error, stackTrace) {
                // World-class fallback in case of connection closed or client exception
                return Container(
                  height: 140,
                  alignment: Alignment.center,
                  child: TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 600),
                    tween: Tween(begin: 0.0, end: 1.0),
                    builder: (context, value, child) {
                      return Transform.scale(
                        scale: value,
                        child: const Icon(
                          Icons.check_circle_rounded,
                          color: Color(0xFF84CC16),
                          size: 100,
                        ),
                      );
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            Text(TranslationService.t('success_dialog_title', widget.lang), style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Text(isApproved ? TranslationService.t('success_dialog_published', widget.lang) : TranslationService.t('success_dialog_moderation', widget.lang), textAlign: TextAlign.center),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () { Navigator.pop(context); Navigator.pop(context); }, child: Text(TranslationService.t('success_dialog_ok', widget.lang)))),
          ],
        ),
      ),
    );
  }

  // --- Draft Logic ---
  bool get _hasDraftContent =>
      widget.initialAd == null && _buildCurrentDraft().hasMeaningfulContent;

  AdDraftData _buildCurrentDraft() {
    return AdDraftData(
      title: _titleController.text,
      description: _descriptionController.text,
      price: _isNegotiablePrice ? '' : _priceController.text,
      isNegotiablePrice: _isNegotiablePrice,
      phone: _phoneController.text,
      category: _selectedCategory,
      subCategory: _selectedSubCategory,
      isCategoryUserOverridden: _isCategoryUserOverridden,
      location: _selectedLocation,
      condition: _condition,
      bargainAvailable: _bargainAvailable,
      canExchange: _canExchange,
      hasDelivery: _hasDelivery,
      imagePaths: _localImageFiles.map((f) => f.path).toList(),
      videoPath: _videoFile?.path,
      carBrand: _carBrand,
      carModel: _carModel,
      carYear: _carYear,
      carBody: _carBody,
      carTransmission: _carTransmission,
      carDrive: _carDrive,
      carFuel: _carFuel,
      carColor: _carColor,
      carMileage: _carMileageController.text,
      carEngine: _carEngineController.text,
      reRooms: _reRooms,
      reFloor: _reFloor,
      reArea: _reAreaController.text,
      malWeight: _malWeightController.text,
      malBreed: _malBreedController.text,
    );
  }

  void _syncDraftButtonVisibility() {
    if (!mounted) return;
    final hasNow = _hasDraftContent;
    if (hasNow != _hadDraftContent) {
      setState(() => _hadDraftContent = hasNow);
    }
  }

  void _saveDraft({bool immediate = false}) {
    if (widget.initialAd != null || _draftClearedOnSubmit) return;
    _syncDraftButtonVisibility();
    _draftDebounce?.cancel();
    if (immediate) {
      _flushDraftNow();
    } else {
      _draftDebounce = Timer(const Duration(milliseconds: 350), _flushDraftNow);
    }
  }

  void _flushDraftNow() {
    if (widget.initialAd != null || _draftClearedOnSubmit) return;
    final draft = _buildCurrentDraft();
    unawaited(AdDraftService.save(draft));
  }

  void _loadDraftSync() {
    final draft = AdDraftService.loadSync();
    if (draft == null) {
      _hadDraftContent = false;
      return;
    }

    _titleController.text = draft.title;
    _descriptionController.text = draft.description;
    _isNegotiablePrice = draft.isNegotiablePrice;
    _priceController.text = draft.isNegotiablePrice ? '' : draft.price;
    _selectedCategory = draft.category;
    _selectedSubCategory = draft.subCategory;
    _isCategoryUserOverridden = draft.isCategoryUserOverridden;
    _selectedLocation = draft.location;
    _condition = draft.condition;
    _bargainAvailable = draft.bargainAvailable;
    _canExchange = draft.canExchange;
    _hasDelivery = draft.hasDelivery;

    if (_phoneController.text.isEmpty && draft.phone.trim().isNotEmpty) {
      _phoneController.text = draft.phone;
    }

    final existingLocalPaths = _localImageFiles.map((f) => f.path).toSet();
    for (final filePath in draft.imagePaths) {
      final file = File(filePath);
      if (file.existsSync() && existingLocalPaths.add(file.path)) {
        _photos.add(AdPhotoEntry.local(file));
      }
    }
    if (draft.videoPath != null && File(draft.videoPath!).existsSync()) {
      _videoFile = File(draft.videoPath!);
    }

    _carBrand = draft.carBrand;
    _carModel = draft.carModel;
    _carYear = draft.carYear;
    _carBody = draft.carBody;
    _carTransmission = draft.carTransmission;
    _carDrive = draft.carDrive;
    _carFuel = draft.carFuel;
    _carColor = draft.carColor;
    _carMileageController.text = draft.carMileage;
    _carEngineController.text = draft.carEngine;
    _reRooms = draft.reRooms;
    _reFloor = draft.reFloor;
    _reAreaController.text = draft.reArea;
    _malWeightController.text = draft.malWeight;
    _malBreedController.text = draft.malBreed;

    _hadDraftContent = _hasDraftContent;
  }

  void _clearDraft() {
    _draftDebounce?.cancel();
    _hadDraftContent = false;
    unawaited(AdDraftService.clear());
  }

  String _clearDraftTooltip() {
    if (widget.lang == 'Қазақша') return 'Жобаны тазалау';
    if (widget.lang == 'Уйғурчә') return 'Қолязмини тазилаш';
    return 'Очистить черновик';
  }

  Future<void> _confirmClearDraft() async {
    final isKk = widget.lang == 'Қазақша';
    final isUg = widget.lang == 'Уйғурчә';
    final title = isKk
        ? 'Жобаны тазалау?'
        : (isUg ? 'Қолязмини тазилаш?' : 'Очистить черновик?');
    final body = isKk
        ? 'Барлық толтырылған өрістер мен фотосуреттер өшіріледі.'
        : (isUg
            ? 'Толтурулған барлиқ мәлуматлар вә рәсимләр өчүрилиду.'
            : 'Все введённые поля и выбранные фото будут сброшены.');
    final clearBtn = isKk ? 'Тазалау' : (isUg ? 'Тазилаш' : 'Очистить');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        content: Text(body, style: GoogleFonts.inter(fontSize: 14)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(TranslationService.t('cancel', widget.lang)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(clearBtn, style: const TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    _draftDebounce?.cancel();
    await AdDraftService.clear();
    if (!mounted) return;
    setState(() {
      _titleController.clear();
      _descriptionController.clear();
      _priceController.clear();
      _malWeightController.clear();
      _malBreedController.clear();
      _reAreaController.clear();
      _carMileageController.clear();
      _carEngineController.clear();
      _selectedCategory = 'all';
      _selectedSubCategory = null;
      _isCategoryUserOverridden = false;
      _isAutoDetectedCategory = false;
      _selectedLocation = 'Чунджа';
      _condition = null;
      _isNegotiablePrice = false;
      _bargainAvailable = false;
      _canExchange = false;
      _hasDelivery = false;
      _photos.clear();
      _videoFile = null;
      _carBrand = null;
      _carModel = null;
      _carYear = null;
      _carBody = null;
      _carTransmission = null;
      _carDrive = null;
      _carFuel = null;
      _carColor = null;
      _reRooms = null;
      _reFloor = null;
      _hadDraftContent = false;
    });
  }

  void _showPreview() {
    // Basic preview
    final priceClean = _priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final ad = AdModel(
      id: '__preview_ad__', title: _titleController.text, description: _descriptionController.text,
      price: double.tryParse(priceClean) ?? 0.0, 
      category: _selectedCategory, 
      images: _photos.map((p) => p.previewSource).toList(),
      videoUrl: _videoFile?.path ?? _existingVideoUrl,
      userId: '__preview_user__', userName: 'Вы', userEmail: '', timestamp: DateTime.now(), location: _selectedLocation,
      userPhone: _phoneController.text,
    );
    Navigator.push(context, MaterialPageRoute(builder: (context) => ProductDetailsScreen(ad: ad, lang: widget.lang, onReport: (_){}, heroPrefix: 'p_', isPreview: true)));
  }
}
