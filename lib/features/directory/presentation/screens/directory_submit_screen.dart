import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import 'package:iqmarket/data/kazakhstan_locations.dart';
import 'package:iqmarket/features/directory/data/directory_draft_service.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/screens/directory_preview_screen.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_dish_editor_sheet.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/theme/app_colors.dart';
import 'package:iqmarket/widgets/post_ad/location_selector.dart';
import 'package:provider/provider.dart';

class DirectorySubmitScreen extends StatefulWidget {
  final DirectorySection initialSection;
  final String initialCity;
  final bool isAdminMode;
  final DirectoryItemModel? existingItem;

  const DirectorySubmitScreen({
    super.key,
    this.initialSection = DirectorySection.cafe,
    this.initialCity = 'Чунджа',
    this.isAdminMode = false,
    this.existingItem,
  });

  @override
  State<DirectorySubmitScreen> createState() => _DirectorySubmitScreenState();
}

class _DirectorySubmitScreenState extends State<DirectorySubmitScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _titleFieldKey = GlobalKey();
  final _phoneFieldKey = GlobalKey();
  final _whatsappFieldKey = GlobalKey();
  final _picker = ImagePicker();

  int _activeTab = 0;
  bool _showValidationErrors = false;
  late DirectorySection _section;
  late String _subCategory;
  late String _city;
  late bool _is24Hours;
  String _deliveryType = 'none';
  bool _allowChat = true;
  bool _expandPayment = false;
  bool _expandSchedule = false;
  bool _expandSocialAndMap = false;
  static const bool _isShortEmergencyNumber = false;
  bool _sameWhatsApp = true;
  bool _submitting = false;
  bool _pickingPhotos = false;

  Timer? _draftDebounce;
  bool _draftClearedOnSubmit = false;
  bool _hadDraftContent = false;
  bool _isRestoringOrResettingDraft = false;

  final _phoneMask = MaskTextInputFormatter(
    mask: '(###) ###-##-##',
    filter: {'#': RegExp(r'[0-9]')},
    type: MaskAutoCompletionType.lazy,
  );
  final _whatsappMask = MaskTextInputFormatter(
    mask: '(###) ###-##-##',
    filter: {'#': RegExp(r'[0-9]')},
    type: MaskAutoCompletionType.lazy,
  );

  static const int _maxPhotos = 3;
  static const double _cardGap = 14;
  static const double _fieldGap = 16;
  static const double _labelGap = 8;

  final _titleController = TextEditingController();
  final _phoneController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _addressController = TextEditingController();
  final _hoursController = TextEditingController();
  final _twoGisController = TextEditingController();
  final _instagramController = TextEditingController();
  final _tiktokController = TextEditingController();
  final _tagsController = TextEditingController();
  final _descController = TextEditingController();

  static const int _maxPhones = 5;
  final List<TextEditingController> _extraPhoneControllers = [];
  final List<MaskTextInputFormatter> _extraPhoneMasks = [];

  final List<String> _existingPhotoUrls = [];
  final List<File> _newPhotoFiles = [];
  final List<_MenuDraft> _menuDrafts = [];
  final List<String> _paymentMethods = [];
  final Set<int> _workDays = {1, 2, 3, 4, 5, 6, 7};
  TimeOfDay? _openTime;
  TimeOfDay? _closeTime;
  bool _hasBreak = false;
  TimeOfDay? _breakStartTime;
  TimeOfDay? _breakEndTime;

  bool get _supportsDelivery =>
      _section == DirectorySection.cafe ||
      _section == DirectorySection.flowers;
  bool get _hasCatalog =>
      _section == DirectorySection.cafe ||
      _section == DirectorySection.flowers;
  bool get _hasOptionalServices =>
      _section == DirectorySection.medicine ||
      _section == DirectorySection.autoServices ||
      _section == DirectorySection.masters ||
      _section == DirectorySection.hotSprings ||
      _section == DirectorySection.hotels;
  bool get _supportsMenuItems => _hasCatalog || _hasOptionalServices;

  String _formatDraftPrice(int price, String lang) => price > 0
      ? DirectoryActionHelpers.formatTenge(price)
      : TranslationService.t('dir_price_negotiable', lang);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final existing = widget.existingItem;
    if (existing != null) {
      _section = existing.section;
      final rawSub = existing.subCategory;
      final normalizedSub = switch (rawSub) {
        'Донер и фастфуд' || 'Самса и тандыр' || 'Суши и пицца' => 'Фастфуд',
        'Выпечка' => 'Торты и выпечка',
        'Массаж / Массажист' => 'Массаж',
        'Грузоперевозки' => 'Грузоперевозки / Спецтехника',
        'Горячие источники' ||
        'Базы отдыха' =>
          'Горячие источники и базы отдыха',
        'Аптека 24/7' => 'Аптека',
        'Ветеринар' => 'Ветеринария',
        'Медсестра / Капельницы' => 'Другое',
        'УЗИ и анализы' || 'УЗИ' || 'Анализы / Лаборатория' => 'Лаборатория',
        'СТО и авто' || 'Шиномонтаж' || 'Автомойка' => 'СТО',
        'Акимат и ЦОН' => 'Акимат',
        'Мебельщик' => 'Другое',
        'Холодильники' ||
        'Стиральные машины' ||
        'Кондиционеры' =>
          'Бытовая техника',
        'Ремонт телефонов и ПК' => 'Телефоны и ПК',
        _ => rawSub,
      };
      final validSubs = _section.subCategories.where((c) => c != 'Все');
      _subCategory = validSubs.contains(normalizedSub)
          ? normalizedSub
          : _defaultSubCategory(_section);
      _city = existing.city.isNotEmpty ? existing.city : 'Чунджа';
      _is24Hours = existing.is24Hours || rawSub == 'Аптека 24/7';
      _deliveryType = (_supportsDelivery &&
              (existing.deliveryType == 'free' ||
                  existing.deliveryType == 'courier'))
          ? existing.deliveryType
          : 'none';
      _allowChat = existing.allowChat;
      _titleController.text = existing.title;
      final localPhone = _extractLocalKzDigits(existing.phone);
      _phoneController.text =
          localPhone.isNotEmpty ? _phoneMask.maskText(localPhone) : '';
      for (final extra in existing.extraPhones.take(_maxPhones - 1)) {
        final localExtra = _extractLocalKzDigits(extra);
        if (localExtra.isNotEmpty) {
          final mask = MaskTextInputFormatter(
            mask: '(###) ###-##-##',
            filter: {'#': RegExp(r'[0-9]')},
          );
          _extraPhoneMasks.add(mask);
          _extraPhoneControllers.add(
            TextEditingController(text: mask.maskText(localExtra)),
          );
        }
      }
      final localWa = _extractLocalKzDigits(existing.whatsapp);
      _whatsappController.text =
          localWa.isNotEmpty ? _whatsappMask.maskText(localWa) : '';
      _sameWhatsApp =
          existing.whatsapp.isEmpty || existing.whatsapp == existing.phone;
      _addressController.text = existing.address;
      _hoursController.text = existing.workingHours;
      if (!_is24Hours && existing.workingHours.isNotEmpty) {
        final parsed =
            DirectoryScheduleHelpers.parseSchedule(existing.workingHours);
        _workDays
          ..clear()
          ..addAll(parsed.days);
        _openTime = parsed.open;
        _closeTime = parsed.close;
        _breakStartTime = parsed.breakStart;
        _breakEndTime = parsed.breakEnd;
        _hasBreak = parsed.breakStart != null && parsed.breakEnd != null;
      }
      _twoGisController.text = existing.twoGisUrl;
      _instagramController.text = existing.instagramUrl;
      _tiktokController.text = existing.tiktokUrl;
      _tagsController.text = existing.tags.join(', ');
      _descController.text = existing.description;
      _existingPhotoUrls.addAll(existing.photos);
      _paymentMethods.addAll(
        existing.paymentMethods.where(
          DirectoryItemModel.standardPaymentMethods.contains,
        ),
      );
      for (final m in existing.menuItems) {
        _menuDrafts.add(_MenuDraft(item: m));
      }
      _expandPayment = _paymentMethods.isNotEmpty;
      _expandSchedule = _is24Hours || existing.workingHours.isNotEmpty;
      _expandSocialAndMap = existing.twoGisUrl.isNotEmpty ||
          existing.instagramUrl.isNotEmpty ||
          existing.tiktokUrl.isNotEmpty;
    } else {
      _section = widget.initialSection;
      _subCategory = _defaultSubCategory(_section);
      _city = (widget.initialCity == 'Все' || widget.initialCity.isEmpty)
          ? 'Чунджа'
          : widget.initialCity;
      _is24Hours = false;
      _allowChat = !widget.isAdminMode;
      _loadDraftSync();
    }
    _attachDraftListeners();
  }

  List<TextEditingController> get _baseTextControllers => [
        _titleController,
        _phoneController,
        _whatsappController,
        _addressController,
        _hoursController,
        _twoGisController,
        _instagramController,
        _tiktokController,
        _tagsController,
        _descController,
      ];

  void _onDraftFieldChanged() {
    if (_isRestoringOrResettingDraft) return;
    _saveDraft();
  }

  void _attachDraftListeners() {
    if (widget.existingItem != null) return;
    for (final ctrl in _baseTextControllers) {
      ctrl.addListener(_onDraftFieldChanged);
    }
    for (final ctrl in _extraPhoneControllers) {
      ctrl.addListener(_onDraftFieldChanged);
    }
  }

  void _detachDraftListeners() {
    if (widget.existingItem != null) return;
    for (final ctrl in _baseTextControllers) {
      ctrl.removeListener(_onDraftFieldChanged);
    }
    for (final ctrl in _extraPhoneControllers) {
      ctrl.removeListener(_onDraftFieldChanged);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (widget.existingItem == null && !_draftClearedOnSubmit) {
        _flushDraftNow();
      }
    }
  }

  bool get _hasDraftContent =>
      widget.existingItem == null &&
      _buildCurrentDraft().hasMeaningfulContent;

  DirectoryDraftData _buildCurrentDraft() {
    final extraPhones = _extraPhoneControllers
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final photoPaths = _newPhotoFiles.map((f) => f.path).toList();
    final menuItems = _menuDrafts
        .map(
          (m) => DirectoryMenuDraftData(
            item: m.item,
            localPhotoPaths: m.localPhotos.map((f) => f.path).toList(),
          ),
        )
        .toList();

    return DirectoryDraftData(
      sectionId: _section.id,
      subCategory: _subCategory,
      city: _city,
      title: _titleController.text,
      phone: _phoneController.text,
      extraPhones: extraPhones,
      sameWhatsApp: _sameWhatsApp,
      whatsapp: _whatsappController.text,
      address: _addressController.text,
      is24Hours: _is24Hours,
      workingHours: _hoursController.text,
      workDays: _workDays.toList()..sort(),
      openHour: _openTime?.hour,
      openMinute: _openTime?.minute,
      closeHour: _closeTime?.hour,
      closeMinute: _closeTime?.minute,
      hasBreak: _hasBreak,
      breakStartHour: _breakStartTime?.hour,
      breakStartMinute: _breakStartTime?.minute,
      breakEndHour: _breakEndTime?.hour,
      breakEndMinute: _breakEndTime?.minute,
      deliveryType: _supportsDelivery ? _deliveryType : 'none',
      allowChat: _allowChat,
      twoGisUrl: _twoGisController.text,
      instagramUrl: _instagramController.text,
      tiktokUrl: _tiktokController.text,
      tags: _tagsController.text,
      description: _descController.text,
      paymentMethods: List<String>.from(_paymentMethods),
      photoPaths: photoPaths,
      menuItems: menuItems,
      activeTab: _activeTab,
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
    if (widget.existingItem != null ||
        _draftClearedOnSubmit ||
        _isRestoringOrResettingDraft) {
      return;
    }
    _syncDraftButtonVisibility();
    _draftDebounce?.cancel();
    if (immediate) {
      _flushDraftNow();
    } else {
      _draftDebounce = Timer(const Duration(milliseconds: 350), _flushDraftNow);
    }
  }

  void _flushDraftNow() {
    if (widget.existingItem != null ||
        _draftClearedOnSubmit ||
        _isRestoringOrResettingDraft) {
      return;
    }
    unawaited(DirectoryDraftService.save(_buildCurrentDraft()));
  }

  void _loadDraftSync() {
    final draft = DirectoryDraftService.loadSync();
    if (draft == null) {
      _hadDraftContent = false;
      return;
    }

    _isRestoringOrResettingDraft = true;
    try {
      _section = DirectorySectionX.fromId(draft.sectionId);
      final validSubs = _section.subCategories.where((c) => c != 'Все');
      _subCategory = validSubs.contains(draft.subCategory)
          ? draft.subCategory
          : _defaultSubCategory(_section);
      _city = draft.city.isNotEmpty ? draft.city : 'Чунджа';
      _titleController.text = draft.title;

      final localPhone = _extractLocalKzDigits(draft.phone);
      _phoneController.text = localPhone.isNotEmpty
          ? _phoneMask.maskText(localPhone)
          : draft.phone;

      for (final ctrl in _extraPhoneControllers) {
        ctrl.dispose();
      }
      _extraPhoneControllers.clear();
      _extraPhoneMasks.clear();
      for (final extra in draft.extraPhones.take(_maxPhones - 1)) {
        final localExtra = _extractLocalKzDigits(extra);
        final mask = MaskTextInputFormatter(
          mask: '(###) ###-##-##',
          filter: {'#': RegExp(r'[0-9]')},
        );
        _extraPhoneMasks.add(mask);
        _extraPhoneControllers.add(
          TextEditingController(
            text: localExtra.isNotEmpty ? mask.maskText(localExtra) : extra,
          ),
        );
      }

      _sameWhatsApp = draft.sameWhatsApp;
      final localWa = _extractLocalKzDigits(draft.whatsapp);
      _whatsappController.text = localWa.isNotEmpty
          ? _whatsappMask.maskText(localWa)
          : draft.whatsapp;

      _addressController.text = draft.address;
      _is24Hours = draft.is24Hours;
      _hoursController.text = draft.workingHours;
      if (draft.workDays.isNotEmpty) {
        _workDays
          ..clear()
          ..addAll(draft.workDays.where((d) => d >= 1 && d <= 7));
      }
      if (draft.openHour != null) {
        _openTime = TimeOfDay(
          hour: draft.openHour!.clamp(0, 23),
          minute: (draft.openMinute ?? 0).clamp(0, 59),
        );
      }
      if (draft.closeHour != null) {
        _closeTime = TimeOfDay(
          hour: draft.closeHour!.clamp(0, 23),
          minute: (draft.closeMinute ?? 0).clamp(0, 59),
        );
      }
      _hasBreak = draft.hasBreak;
      if (draft.breakStartHour != null) {
        _breakStartTime = TimeOfDay(
          hour: draft.breakStartHour!.clamp(0, 23),
          minute: (draft.breakStartMinute ?? 0).clamp(0, 59),
        );
      }
      if (draft.breakEndHour != null) {
        _breakEndTime = TimeOfDay(
          hour: draft.breakEndHour!.clamp(0, 23),
          minute: (draft.breakEndMinute ?? 0).clamp(0, 59),
        );
      }
      if (!_hasBreak && _breakStartTime != null && _breakEndTime != null) {
        _hasBreak = true;
      }
      if (!_is24Hours &&
          _openTime == null &&
          _closeTime == null &&
          draft.workingHours.isNotEmpty) {
        final parsed =
            DirectoryScheduleHelpers.parseSchedule(draft.workingHours);
        if (parsed.days.isNotEmpty) {
          _workDays
            ..clear()
            ..addAll(parsed.days);
        }
        _openTime = parsed.open;
        _closeTime = parsed.close;
        _breakStartTime = parsed.breakStart;
        _breakEndTime = parsed.breakEnd;
        _hasBreak = parsed.breakStart != null && parsed.breakEnd != null;
      }

      _deliveryType = (_supportsDelivery &&
              (draft.deliveryType == 'free' ||
                  draft.deliveryType == 'courier'))
          ? draft.deliveryType
          : 'none';
      _allowChat = draft.allowChat;
      _twoGisController.text = draft.twoGisUrl;
      _instagramController.text = draft.instagramUrl;
      _tiktokController.text = draft.tiktokUrl;
      _tagsController.text = draft.tags;
      _descController.text = draft.description;

      _paymentMethods
        ..clear()
        ..addAll(
          draft.paymentMethods.where(
            DirectoryItemModel.standardPaymentMethods.contains,
          ),
        );

      _newPhotoFiles.clear();
      final seenPhotos = <String>{};
      for (final filePath in draft.photoPaths) {
        if (_newPhotoFiles.length >= _maxPhotos) break;
        final file = File(filePath);
        if (file.existsSync() && seenPhotos.add(file.path)) {
          _newPhotoFiles.add(file);
        }
      }

      _menuDrafts.clear();
      for (final m in draft.menuItems) {
        final existingFiles = m.localPhotoPaths
            .map((p) => File(p))
            .where((f) => f.existsSync())
            .toList();
        _menuDrafts.add(_MenuDraft(item: m.item, localPhotos: existingFiles));
      }

      _expandPayment = _paymentMethods.isNotEmpty;
      _expandSchedule = _is24Hours ||
          draft.workingHours.isNotEmpty ||
          _openTime != null ||
          _closeTime != null ||
          _hasBreak;
      _expandSocialAndMap = draft.twoGisUrl.isNotEmpty ||
          draft.instagramUrl.isNotEmpty ||
          draft.tiktokUrl.isNotEmpty;
      _activeTab = draft.activeTab.clamp(0, 1);
      _hadDraftContent = _hasDraftContent;
    } finally {
      _isRestoringOrResettingDraft = false;
    }
  }

  void _clearDraft() {
    _draftDebounce?.cancel();
    _hadDraftContent = false;
    unawaited(DirectoryDraftService.clear());
  }

  String _clearDraftTooltip(String lang) {
    if (lang == 'Қазақша') return 'Жобаны тазалау';
    if (lang == 'Уйғурчә') return 'Қолязмини тазилаш';
    return 'Очистить черновик';
  }

  Future<void> _confirmClearDraft(String lang) async {
    final isKk = lang == 'Қазақша';
    final isUg = lang == 'Уйғурчә';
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
            child: Text(TranslationService.t('cancel', lang)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              clearBtn,
              style: const TextStyle(
                color: Color(0xFFEF4444),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    _draftDebounce?.cancel();
    await DirectoryDraftService.clear();
    if (!mounted) return;

    _isRestoringOrResettingDraft = true;
    try {
      setState(() {
        _activeTab = 0;
        _section = widget.initialSection;
        _subCategory = _defaultSubCategory(_section);
        _city = (widget.initialCity == 'Все' || widget.initialCity.isEmpty)
            ? 'Чунджа'
            : widget.initialCity;
        _is24Hours = false;
        _deliveryType = 'none';
        _allowChat = !widget.isAdminMode;
        _sameWhatsApp = true;
        _expandPayment = false;
        _expandSchedule = false;
        _expandSocialAndMap = false;
        _workDays
          ..clear()
          ..addAll(const [1, 2, 3, 4, 5, 6, 7]);
        _openTime = null;
        _closeTime = null;
        _hasBreak = false;
        _breakStartTime = null;
        _breakEndTime = null;
        _paymentMethods.clear();
        _newPhotoFiles.clear();
        _menuDrafts.clear();
        _phoneMask.clear();
        _whatsappMask.clear();
        for (final ctrl in _baseTextControllers) {
          ctrl.clear();
        }
        for (final ctrl in _extraPhoneControllers) {
          ctrl.removeListener(_onDraftFieldChanged);
          ctrl.dispose();
        }
        _extraPhoneControllers.clear();
        _extraPhoneMasks.clear();
        _hadDraftContent = false;
      });
    } finally {
      _isRestoringOrResettingDraft = false;
    }
  }

  void _setActiveTab(int tab) {
    if (_activeTab == tab) return;
    setState(() => _activeTab = tab);
    if (_hasDraftContent) {
      _saveDraft(immediate: true);
    }
  }

  String _defaultSubCategory(DirectorySection sec) {
    final cats = sec.subCategories.where((c) => c != 'Все').toList();
    return cats.isNotEmpty ? cats.first : 'Все';
  }

  void _syncScheduleText() {
    _hoursController.text = DirectoryScheduleHelpers.formatSchedule(
      _workDays,
      _openTime,
      _closeTime,
      breakStart: _hasBreak ? _breakStartTime : null,
      breakEnd: _hasBreak ? _breakEndTime : null,
    );
  }

  Future<void> _pickScheduleTime({required bool isOpen}) async {
    final initial = isOpen
        ? (_openTime ?? const TimeOfDay(hour: 9, minute: 0))
        : (_closeTime ?? const TimeOfDay(hour: 22, minute: 0));
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isOpen) {
        _openTime = picked;
        _closeTime ??= const TimeOfDay(hour: 22, minute: 0);
      } else {
        _closeTime = picked;
        _openTime ??= const TimeOfDay(hour: 9, minute: 0);
      }
      _syncScheduleText();
    });
    _saveDraft(immediate: true);
  }

  Future<void> _pickBreakTime({required bool isStart}) async {
    final initial = isStart
        ? (_breakStartTime ?? const TimeOfDay(hour: 13, minute: 0))
        : (_breakEndTime ?? const TimeOfDay(hour: 14, minute: 0));
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _hasBreak = true;
      if (isStart) {
        _breakStartTime = picked;
        _breakEndTime ??= const TimeOfDay(hour: 14, minute: 0);
      } else {
        _breakEndTime = picked;
        _breakStartTime ??= const TimeOfDay(hour: 13, minute: 0);
      }
      _syncScheduleText();
    });
    _saveDraft(immediate: true);
  }

  List<String> _currentTagsList() {
    return _tagsController.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  bool _hasTagSelected(String canonicalTag, String lang) {
    final localized =
        TranslationService.translateDirectorySubCategory(canonicalTag, lang)
            .toLowerCase();
    final canonicalLower = canonicalTag.toLowerCase();
    return _currentTagsList().any((t) {
      final low = t.toLowerCase();
      return low == canonicalLower || low == localized;
    });
  }

  void _togglePresetTag(String canonicalTag, String lang) {
    final localized =
        TranslationService.translateDirectorySubCategory(canonicalTag, lang)
            .toLowerCase();
    final canonicalLower = canonicalTag.toLowerCase();
    final list = _currentTagsList();
    final existingIdx = list.indexWhere((t) {
      final low = t.toLowerCase();
      return low == canonicalLower || low == localized;
    });
    if (existingIdx >= 0) {
      list.removeAt(existingIdx);
    } else {
      list.add(canonicalTag);
    }
    setState(() {
      _tagsController.text = list.join(', ');
    });
    _saveDraft(immediate: true);
  }

  String _featuresLabel(String lang) {
    switch (_section) {
      case DirectorySection.cafe:
        return TranslationService.t('dir_features_label_cafe', lang);
      case DirectorySection.medicine:
        return TranslationService.t('dir_features_label_med', lang);
      case DirectorySection.autoServices:
        return TranslationService.t('dir_features_label_auto', lang);
      case DirectorySection.masters:
        return TranslationService.t('dir_features_label_masters', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_features_label_emerg', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_features_label_hotsprings', lang);
      case DirectorySection.hotels:
        return TranslationService.t('dir_features_label_hotels', lang);
      case DirectorySection.flowers:
        return TranslationService.t('dir_features_label_flowers', lang);
    }
  }

  String _featuresHint(String lang) {
    switch (_section) {
      case DirectorySection.cafe:
        return TranslationService.t('dir_features_hint_cafe', lang);
      case DirectorySection.medicine:
        return TranslationService.t('dir_features_hint_med', lang);
      case DirectorySection.autoServices:
        return TranslationService.t('dir_features_hint_auto', lang);
      case DirectorySection.masters:
        return TranslationService.t('dir_features_hint_masters', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_features_hint_emerg', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_features_hint_hotsprings', lang);
      case DirectorySection.hotels:
        return TranslationService.t('dir_features_hint_hotels', lang);
      case DirectorySection.flowers:
        return TranslationService.t('dir_features_hint_flowers', lang);
    }
  }

  void _togglePaymentMethod(String method) {
    setState(() {
      if (_paymentMethods.contains(method)) {
        _paymentMethods.remove(method);
      } else {
        _paymentMethods.add(method);
      }
    });
    _saveDraft(immediate: true);
  }

  String _paymentDisplayLabel(String canonical, String lang) {
    if (canonical == 'Банковская карта') {
      return TranslationService.t('dir_payment_card_short', lang);
    }
    return TranslationService.translateDirectorySubCategory(canonical, lang);
  }

  String _extractLocalKzDigits(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11 &&
        (digits.startsWith('7') || digits.startsWith('8'))) {
      return digits.substring(1);
    }
    return digits;
  }

  String _assembleKzPhone(String text) {
    final digits = _extractLocalKzDigits(text);
    if (digits.isEmpty) return '';
    if (digits.length == 10) {
      return '+7 (${digits.substring(0, 3)}) ${digits.substring(3, 6)}-${digits.substring(6, 8)}-${digits.substring(8, 10)}';
    }
    return '+7 ${text.trim()}';
  }

  void _addExtraPhoneField() {
    if (_extraPhoneControllers.length >= _maxPhones - 1) return;
    final ctrl = TextEditingController();
    if (widget.existingItem == null) {
      ctrl.addListener(_onDraftFieldChanged);
    }
    setState(() {
      _extraPhoneMasks.add(
        MaskTextInputFormatter(
          mask: '(###) ###-##-##',
          filter: {'#': RegExp(r'[0-9]')},
        ),
      );
      _extraPhoneControllers.add(ctrl);
    });
    _saveDraft(immediate: true);
  }

  void _removeExtraPhoneField(int index) {
    if (index < 0 || index >= _extraPhoneControllers.length) return;
    final ctrl = _extraPhoneControllers[index];
    ctrl.removeListener(_onDraftFieldChanged);
    setState(() {
      _extraPhoneControllers.removeAt(index);
      _extraPhoneMasks.removeAt(index);
    });
    ctrl.dispose();
    _saveDraft(immediate: true);
  }

  List<String> _collectExtraPhones(String primaryPhone) {
    final result = <String>[];
    for (final ctrl in _extraPhoneControllers) {
      final digits = ctrl.text.replaceAll(RegExp(r'\D'), '');
      if (digits.length != 10) continue;
      final formatted = _assembleKzPhone(ctrl.text);
      if (formatted.isNotEmpty &&
          formatted != primaryPhone &&
          !result.contains(formatted)) {
        result.add(formatted);
        if (result.length >= _maxPhones - 1) break;
      }
    }
    return result;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftDebounce?.cancel();
    if (widget.existingItem == null && !_draftClearedOnSubmit) {
      _flushDraftNow();
    }
    _detachDraftListeners();
    _titleController.dispose();
    _phoneController.dispose();
    for (final ctrl in _extraPhoneControllers) {
      ctrl.dispose();
    }
    _whatsappController.dispose();
    _addressController.dispose();
    _hoursController.dispose();
    _twoGisController.dispose();
    _instagramController.dispose();
    _tiktokController.dispose();
    _tagsController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickCoverPhotos(String lang) async {
    if (_pickingPhotos) return;
    final total = _existingPhotoUrls.length + _newPhotoFiles.length;
    final remaining = _maxPhotos - total;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(TranslationService.t('dir_photos_max_err', lang))),
      );
      return;
    }
    _pickingPhotos = true;
    try {
      if (remaining == 1) {
        final single = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 90,
        );
        if (single != null && mounted) {
          setState(() => _newPhotoFiles.add(File(single.path)));
          _saveDraft(immediate: true);
        }
        return;
      }
      final picked = await _picker.pickMultiImage(
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
        limit: remaining,
      );
      if (picked.isNotEmpty && mounted) {
        setState(() {
          for (final x in picked.take(remaining)) {
            _newPhotoFiles.add(File(x.path));
          }
        });
        _saveDraft(immediate: true);
      }
    } on PlatformException {
      // Игнорируем повторное нажатие, если системный выбор фото уже открыт.
    } finally {
      _pickingPhotos = false;
    }
  }

  Future<void> _openMenuDishEditor(String lang, {int? editIndex}) async {
    final existing = editIndex != null ? _menuDrafts[editIndex] : null;
    final draft = await DirectoryDishEditorSheet.show(
      context,
      lang: lang,
      existingDish: existing?.item,
      existingLocalPhotos: existing?.localPhotos ?? const [],
      isHotSprings: _section == DirectorySection.hotSprings ||
          _section == DirectorySection.hotels,
      section: _section,
      maxPhotos: DirectoryDishEditorSheet.maxDishPhotos,
    );
    if (draft == null || !mounted) return;
    final nextDraft = _MenuDraft(
      item: draft.item,
      localPhotos: draft.localPhotos,
    );
    setState(() {
      if (editIndex != null) {
        _menuDrafts[editIndex] = nextDraft;
      } else {
        _menuDrafts.add(nextDraft);
      }
    });
    _saveDraft(immediate: true);
  }

  bool get _isTitleInvalid => _titleController.text.trim().length < 2;

  bool get _isPhoneInvalid {
    final d = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    return _isShortEmergencyNumber ? d.length < 3 : d.length != 10;
  }

  bool get _isWhatsappInvalid {
    if (_sameWhatsApp || _isShortEmergencyNumber) return false;
    final d = _whatsappController.text.replaceAll(RegExp(r'\D'), '');
    return d.isNotEmpty && d.length != 10;
  }

  bool _isExtraPhoneInvalid(int index) {
    final d = _extraPhoneControllers[index].text.replaceAll(RegExp(r'\D'), '');
    return d.isNotEmpty && d.length != 10;
  }

  void _scrollToFirstInvalidMainField() {
    GlobalKey? target;
    if (_isTitleInvalid) {
      target = _titleFieldKey;
    } else if (_isPhoneInvalid) {
      target = _phoneFieldKey;
    } else if (_isWhatsappInvalid) {
      target = _whatsappFieldKey;
    }
    final ctx = target?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
        alignment: 0.25,
      );
    }
  }

  void _handleNextTab(String lang) {
    final bool valid = (_formKey.currentState?.validate() ?? false) &&
        _validateMainTabFields(lang) == null;
    if (!valid) {
      setState(() => _showValidationErrors = true);
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(TranslationService.t('dir_fill_required_err', lang)),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _formKey.currentState?.validate();
        _scrollToFirstInvalidMainField();
      });
      return;
    }
    _setActiveTab(1);
  }

  String? _validateMainTabFields(String lang) {
    if (_titleController.text.trim().length < 2) {
      return TranslationService.t('dir_title_err', lang);
    }
    final phoneDigits = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    if (_isShortEmergencyNumber) {
      if (phoneDigits.length < 3) {
        return TranslationService.t('dir_short_num_err', lang);
      }
    } else if (phoneDigits.length != 10) {
      return TranslationService.t('dir_phone_10_err', lang);
    }
    for (int i = 0; i < _extraPhoneControllers.length; i++) {
      if (_isExtraPhoneInvalid(i)) {
        return TranslationService.t('dir_phone_10_err', lang);
      }
    }
    if (!_sameWhatsApp) {
      final waDigits = _whatsappController.text.replaceAll(RegExp(r'\D'), '');
      if (waDigits.isNotEmpty && waDigits.length != 10) {
        return TranslationService.t('dir_phone_10_err', lang);
      }
    }
    return null;
  }

  Future<void> _submit(String lang) async {
    if (_activeTab != 0) {
      final error = _validateMainTabFields(lang);
      if (error != null) {
        setState(() {
          _showValidationErrors = true;
          _activeTab = 0;
        });
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _formKey.currentState?.validate();
          _scrollToFirstInvalidMainField();
        });
        return;
      }
    } else if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() => _showValidationErrors = true);
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(TranslationService.t('dir_fill_required_err', lang)),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToFirstInvalidMainField();
      });
      return;
    }

    final uid = UserService.currentUid;
    if (uid == null) return;

    setState(() => _submitting = true);

    try {
      final List<String> uploadedPhotos = List<String>.from(_existingPhotoUrls);
      for (final file in _newPhotoFiles) {
        final url = await DirectoryService.uploadDirectoryPhoto(file, uid);
        if (url != null) uploadedPhotos.add(url);
      }

      final List<DirectoryMenuItem> finalMenu = [];
      if (_supportsMenuItems) {
        for (final draft in _menuDrafts) {
          final List<String> dishPhotos = List<String>.from(draft.item.allPhotos);
          for (final file in draft.localPhotos) {
            if (dishPhotos.length >= DirectoryDishEditorSheet.maxDishPhotos) {
              break;
            }
            final url = await DirectoryService.uploadDirectoryPhoto(
              file,
              uid,
              isMenuPhoto: true,
            );
            if (url != null) dishPhotos.add(url);
          }
          finalMenu.add(
            DirectoryMenuItem(
              id: draft.item.id,
              name: draft.item.name,
              category: draft.item.category,
              price: draft.item.price,
              description: draft.item.description,
              photoUrl: dishPhotos.isNotEmpty ? dishPhotos.first : '',
              photoUrls: dishPhotos,
              phone: draft.item.phone,
            ),
          );
        }
      }

      final tags = (_section == DirectorySection.hotSprings ||
              _section == DirectorySection.hotels ||
              _section == DirectorySection.flowers)
          ? _tagsController.text
              .split(',')
              .map(DirectoryActionHelpers.capitalizeFirst)
              .where((e) => e.isNotEmpty)
              .take(8)
              .toList()
          : const <String>[];

      final phone = _isShortEmergencyNumber
          ? _phoneController.text.trim()
          : _assembleKzPhone(_phoneController.text);
      final whatsapp = _sameWhatsApp
          ? (_isShortEmergencyNumber ? '' : phone)
          : _assembleKzPhone(_whatsappController.text);
      final now = DateTime.now();
      final authorName = StorageService.getString('user_name') ?? 'Пользователь';

      if (widget.existingItem != null) {
        final updated = widget.existingItem!.copyWith(
          section: _section,
          subCategory: _subCategory,
          title: DirectoryActionHelpers.capitalizeFirst(_titleController.text),
          description:
              DirectoryActionHelpers.capitalizeFirst(_descController.text),
          city: _city,
          address:
              DirectoryActionHelpers.capitalizeFirst(_addressController.text),
          phone: phone,
          extraPhones: _collectExtraPhones(phone),
          whatsapp: whatsapp,
          workingHours: _is24Hours ? '24/7' : _hoursController.text.trim(),
          is24Hours: _is24Hours,
          deliveryType: _supportsDelivery ? _deliveryType : 'none',
          allowChat: DirectoryItemModel.directoryChatEnabled &&
                  !_isShortEmergencyNumber
              ? _allowChat
              : false,
          twoGisUrl: _twoGisController.text.trim(),
          instagramUrl: _instagramController.text.trim(),
          tiktokUrl: _tiktokController.text.trim(),
          photos: uploadedPhotos,
          tags: tags,
          paymentMethods: _isShortEmergencyNumber
              ? const []
              : List<String>.from(_paymentMethods),
          menuItems: _supportsMenuItems ? finalMenu : const [],
          status: widget.isAdminMode ? widget.existingItem!.status : 'pending',
          rejectionReason: widget.isAdminMode
              ? widget.existingItem!.rejectionReason
              : '',
          updatedAt: now,
        );
        if (widget.isAdminMode) {
          await DirectoryService.updateItemByAdmin(updated);
        } else {
          await DirectoryService.updateItemByOwner(updated);
        }
      } else {
        final item = DirectoryItemModel(
          id: '',
          section: _section,
          subCategory: _subCategory,
          title: DirectoryActionHelpers.capitalizeFirst(_titleController.text),
          description:
              DirectoryActionHelpers.capitalizeFirst(_descController.text),
          city: _city,
          address:
              DirectoryActionHelpers.capitalizeFirst(_addressController.text),
          phone: phone,
          extraPhones: _collectExtraPhones(phone),
          whatsapp: whatsapp,
          workingHours: _is24Hours ? '24/7' : _hoursController.text.trim(),
          is24Hours: _is24Hours,
          deliveryType: _supportsDelivery ? _deliveryType : 'none',
          allowChat: DirectoryItemModel.directoryChatEnabled &&
                  !_isShortEmergencyNumber
              ? _allowChat
              : false,
          twoGisUrl: _twoGisController.text.trim(),
          instagramUrl: _instagramController.text.trim(),
          tiktokUrl: _tiktokController.text.trim(),
          photos: uploadedPhotos,
          tags: tags,
          paymentMethods: _isShortEmergencyNumber
              ? const []
              : List<String>.from(_paymentMethods),
          menuItems: _supportsMenuItems ? finalMenu : const [],
          status: widget.isAdminMode ? 'approved' : 'pending',
          authorId: uid,
          authorName: authorName,
          isVerified: widget.isAdminMode,
          createdAt: now,
          updatedAt: now,
        );
        await DirectoryService.submitItem(item, isAdmin: widget.isAdminMode);
        _draftClearedOnSubmit = true;
        _clearDraft();
      }

      if (!mounted) return;
      final String snackMsg;
      if (widget.isAdminMode) {
        snackMsg = TranslationService.t('dir_admin_saved', lang);
      } else if (widget.existingItem != null) {
        snackMsg = TranslationService.t('dir_edit_sent_success', lang);
      } else {
        snackMsg = TranslationService.t('dir_submit_success', lang);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(snackMsg),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${TranslationService.t('dir_save_error', lang)}$e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _showModerationHelpDialog(String lang) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              Icons.verified_user_outlined,
              color: AppColors.primary,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                TranslationService.t('dir_user_add_title', lang),
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          widget.existingItem != null
              ? TranslationService.t('dir_edit_moderation_banner', lang)
              : TranslationService.t('dir_moderation_banner', lang),
          style: GoogleFonts.inter(
            fontSize: 14,
            height: 1.45,
            color: AppColors.subtextLight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'OK',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _selectSection(DirectorySection sec) {
    setState(() {
      _section = sec;
      _subCategory = _defaultSubCategory(sec);
      if (!_supportsDelivery) {
        _deliveryType = 'none';
      }
    });
    if (_hasDraftContent) {
      _saveDraft(immediate: true);
    }
  }

  Future<void> _showSectionPickerSheet(String lang) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                TranslationService.t('dir_section_label', lang),
                style: GoogleFonts.inter(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 12),
              for (final sec in DirectorySection.values) ...[
                Material(
                  color: sec == _section
                      ? AppColors.primaryLight
                      : const Color(0xFFF8FAFD),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      _selectSection(sec);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: sec == _section
                              ? AppColors.primary
                              : AppColors.borderLight,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF5F7FA),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: DirectorySectionIcon(
                                section: sec,
                                size: 28,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              sec.flatTitle(lang),
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textDark,
                              ),
                            ),
                          ),
                          if (sec == _section)
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (sec != DirectorySection.values.last)
                  const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSubCategoryPickerSheet(String lang) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.72,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  TranslationService.t('dir_subcat_label', lang),
                  style: GoogleFonts.inter(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: _section == DirectorySection.masters
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: DirectorySectionX.mastersGroups
                                .map((group) => Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                group.icon,
                                                size: 16,
                                                color: AppColors.primary,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                TranslationService.t(
                                                  group.titleKey,
                                                  lang,
                                                ),
                                                style: GoogleFonts.inter(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.subtextLight,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          for (final cat
                                              in group.subCategories) ...[
                                            _subCategoryOptionRow(
                                              ctx,
                                              cat,
                                              lang,
                                            ),
                                            const SizedBox(height: 6),
                                          ],
                                        ],
                                      ),
                                    ))
                                .toList(),
                          )
                        : Column(
                            children: _section.subCategories
                                .where((c) => c != 'Все')
                                .map((cat) => Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: _subCategoryOptionRow(
                                        ctx,
                                        cat,
                                        lang,
                                      ),
                                    ))
                                .toList(),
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

  Widget _subCategoryOptionRow(BuildContext ctx, String cat, String lang) {
    final selected = _subCategory == cat;
    return Material(
      color: selected ? AppColors.primaryLight : const Color(0xFFF8FAFD),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          setState(() {
            _subCategory = cat;
            if (!_supportsDelivery) _deliveryType = 'none';
          });
          if (_hasDraftContent) {
            _saveDraft(immediate: true);
          }
          Navigator.pop(ctx);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.borderLight,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  TranslationService.translateDirectorySubCategory(cat, lang),
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<AppConfigProvider>(context).language;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.white,
        centerTitle: true,
        leadingWidth: 50,
        leading: IconButton(
          onPressed: () {
            if (_activeTab == 1) {
              _setActiveTab(0);
            } else {
              Navigator.pop(context);
            }
          },
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 19,
            color: Color(0xFF2563EB),
          ),
        ),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            widget.existingItem != null
                ? (widget.isAdminMode
                    ? TranslationService.t('dir_edit_title', lang)
                    : TranslationService.t('dir_edit_my_title', lang))
                : (widget.isAdminMode
                    ? TranslationService.t('dir_admin_add_title', lang)
                    : TranslationService.t('dir_user_add_title', lang)),
            maxLines: 1,
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ),
        actions: [
          if (_hasDraftContent && !_submitting && widget.existingItem == null)
            IconButton(
              key: const ValueKey('dir_clear_draft_btn'),
              icon: const Icon(
                Icons.delete_sweep_outlined,
                color: Color(0xFF667085),
                size: 22,
              ),
              tooltip: _clearDraftTooltip(lang),
              onPressed: () => _confirmClearDraft(lang),
            ),
          if (widget.isAdminMode)
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.primaryBorder),
                ),
                child: Text(
                  TranslationService.t('dir_admin_badge', lang),
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            )
          else
            IconButton(
              onPressed: () => _showModerationHelpDialog(lang),
              icon: const Icon(
                Icons.help_outline_rounded,
                color: AppColors.primary,
                size: 24,
              ),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: _showValidationErrors
            ? AutovalidateMode.always
            : AutovalidateMode.disabled,
        child: Column(
          children: [
            _buildTopTabSwitcher(lang),
            Expanded(
              child: ClipRect(
                child: _activeTab == 0
                    ? _buildMainInfoTab(lang)
                    : _buildAdditionalTab(lang),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopTabSwitcher(String lang) {
    final bool onStep2 = _activeTab == 1;
    const Color activeBlue = Color(0xFF2563EB);
    const Color mutedBorder = Color(0xFFCBD5E1);
    const Color mutedLine = Color(0xFFDCE5F4);

    Widget stepCircle(int index, {required bool done, required bool current}) {
      return Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: (done || current) ? activeBlue : Colors.white,
          border: Border.all(
            color: (done || current) ? activeBlue : mutedBorder,
            width: 1.5,
          ),
        ),
        child: done
            ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
            : Text(
                '${index + 1}',
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: current ? Colors.white : const Color(0xFF64748B),
                ),
              ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFEEF2F8)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setActiveTab(0),
                  child: stepCircle(0, done: onStep2, current: !onStep2),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: SizedBox(
                        height: 3,
                        child: onStep2
                            ? const ColoredBox(color: activeBlue)
                            : const Row(
                                children: [
                                  Expanded(
                                    child: ColoredBox(color: activeBlue),
                                  ),
                                  Expanded(
                                    child: ColoredBox(color: mutedLine),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setActiveTab(1),
                  child: stepCircle(1, done: false, current: onStep2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setActiveTab(0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        TranslationService.t('dir_tab_main_info', lang),
                        maxLines: 1,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight:
                              !onStep2 ? FontWeight.w700 : FontWeight.w500,
                          color: !onStep2
                              ? const Color(0xFF172033)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _setActiveTab(1),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        TranslationService.t('dir_tab_additional', lang),
                        maxLines: 1,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight:
                              onStep2 ? FontWeight.w700 : FontWeight.w500,
                          color: onStep2
                              ? const Color(0xFF172033)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMainInfoTab(String lang) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const ValueKey('dir_submit_tab_0'),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            children: [
        Container(
          margin: const EdgeInsets.only(bottom: _cardGap),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF4FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFD6E4FF)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_rounded,
                size: 18,
                color: Color(0xFF2563EB),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  TranslationService.t(
                    switch (_section) {
                      DirectorySection.medicine => 'dir_submit_info_med',
                      DirectorySection.autoServices => 'dir_submit_info_auto',
                      DirectorySection.masters => 'dir_submit_info_masters',
                      DirectorySection.emergency => 'dir_submit_info_emerg',
                      DirectorySection.hotSprings =>
                        'dir_submit_info_hotsprings',
                      DirectorySection.hotels => 'dir_submit_info_hotels',
                      DirectorySection.flowers => 'dir_submit_info_flowers',
                      DirectorySection.cafe => 'dir_submit_info_banner',
                    },
                    lang,
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF1E3A8A),
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFEEF2F8)),
            boxShadow: AppShadows.card(false),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Категория *
              _fieldLabel(TranslationService.t('dir_category_req', lang)),
              const SizedBox(height: _labelGap),
              _selectorTile(
                leading: DirectorySectionIcon(section: _section, size: 26),
                text: _section.flatTitle(lang),
                onTap: () => _showSectionPickerSheet(lang),
              ),
              const SizedBox(height: _fieldGap),

              // 2. Подкатегория *
              _fieldLabel(TranslationService.t('dir_subcat_req', lang)),
              const SizedBox(height: _labelGap),
              _selectorTile(
                leading: Icon(
                  _section.fallbackIcon,
                  size: 20,
                  color: _section.accentColor,
                ),
                text: TranslationService.translateDirectorySubCategory(
                  _subCategory,
                  lang,
                ),
                onTap: () => _showSubCategoryPickerSheet(lang),
              ),
              const SizedBox(height: _fieldGap),

              // 3. Название организации *
              KeyedSubtree(
                key: _titleFieldKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel(
                      TranslationService.t(
                        switch (_section) {
                          DirectorySection.masters => 'dir_master_name_req',
                          DirectorySection.emergency => 'dir_emerg_name_req',
                          DirectorySection.hotSprings =>
                            'dir_hotsprings_name_req',
                          DirectorySection.hotels => 'dir_hotels_name_req',
                          DirectorySection.flowers => 'dir_flowers_name_req',
                          _ => 'dir_org_name_req',
                        },
                        lang,
                      ),
                    ),
                    const SizedBox(height: _labelGap),
                    TextFormField(
                      controller: _titleController,
                      maxLength: 100,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: const [CapitalizeFirstLetterFormatter()],
                      onChanged: (_) {
                        if (_showValidationErrors) setState(() {});
                      },
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textDark,
                      ),
                      decoration: _softInputDeco(
                        hint: TranslationService.t('dir_org_name_hint', lang),
                        hasError: _showValidationErrors && _isTitleInvalid,
                        prefixIcon: Icon(
                          Icons.storefront_outlined,
                          size: 20,
                          color: (_showValidationErrors && _isTitleInvalid)
                              ? AppColors.danger
                              : AppColors.primary,
                        ),
                      ).copyWith(counterText: ''),
                      validator: (v) => (v == null || v.trim().length < 2)
                          ? TranslationService.t('dir_title_err', lang)
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: _fieldGap),

              // 4. Город * + Адрес
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(TranslationService.t('dir_city_req', lang)),
                        const SizedBox(height: _labelGap),
                        Material(
                          color: AppColors.bgLight,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              LocationSelector.showLocationPicker(
                                context,
                                lang: lang,
                                selectedLocation: _city,
                                displayCities: [
                                  if (widget.isAdminMode) 'Все',
                                  ...KazakhstanLocations.getAllLocations(),
                                ],
                                itemLabelBuilder: (item) => item == 'Все'
                                    ? TranslationService.t(
                                        'dir_all_district', lang)
                                    : item,
                                onLocationSelected: (c) {
                                  setState(() => _city = c);
                                  if (_hasDraftContent) {
                                    _saveDraft(immediate: true);
                                  }
                                },
                              );
                            },
                            child: Container(
                              height: 48,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFE8EEF7),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_rounded,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _city,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: AppColors.subtextLight,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(
                          TranslationService.t(
                            switch (_section) {
                              DirectorySection.masters =>
                                'dir_address_master_short',
                              _ => 'dir_address_short',
                            },
                            lang,
                          ),
                        ),
                        const SizedBox(height: _labelGap),
                        TextFormField(
                          controller: _addressController,
                          textCapitalization: TextCapitalization.sentences,
                          inputFormatters: const [
                            CapitalizeFirstLetterFormatter(),
                          ],
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textDark,
                          ),
                          decoration: _softInputDeco(
                            hint: TranslationService.t(
                              'dir_address_hint_short',
                              lang,
                            ),
                            prefixIcon: const Icon(
                              Icons.map_outlined,
                              size: 18,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: _fieldGap),

              // 5. Телефон *
              KeyedSubtree(
                key: _phoneFieldKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel(TranslationService.t('dir_phone_req', lang)),
                    const SizedBox(height: _labelGap),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            onChanged: (_) {
                              if (_showValidationErrors) setState(() {});
                            },
                            inputFormatters: _isShortEmergencyNumber
                                ? [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(6),
                                  ]
                                : [
                                    _KzLeadingDigitStripper(),
                                    _phoneMask,
                                  ],
                            style: GoogleFonts.inter(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textDark,
                            ),
                            decoration: _isShortEmergencyNumber
                                ? _softInputDeco(
                                    hint: TranslationService.t(
                                      'dir_short_num_hint',
                                      lang,
                                    ),
                                    hasError: _showValidationErrors &&
                                        _isPhoneInvalid,
                                    prefixIcon: Icon(
                                      Icons.call_outlined,
                                      size: 19,
                                      color: (_showValidationErrors &&
                                              _isPhoneInvalid)
                                          ? AppColors.danger
                                          : AppColors.primary,
                                    ),
                                  )
                                : _softKzPhoneDeco(
                                    hasError: _showValidationErrors &&
                                        _isPhoneInvalid,
                                  ),
                            validator: (v) {
                              final digits =
                                  (v ?? '').replaceAll(RegExp(r'\D'), '');
                              if (_isShortEmergencyNumber) {
                                return digits.length < 3
                                    ? TranslationService.t(
                                        'dir_short_num_err',
                                        lang,
                                      )
                                    : null;
                              }
                              return digits.length != 10
                                  ? TranslationService.t(
                                      'dir_phone_10_err',
                                      lang,
                                    )
                                  : null;
                            },
                          ),
                        ),
                  if (!_isShortEmergencyNumber &&
                      _extraPhoneControllers.length < _maxPhones - 1) ...[
                    const SizedBox(width: 8),
                    Tooltip(
                      message: TranslationService.t('dir_add_btn', lang),
                      child: SizedBox(
                        width: 48,
                        height: 50,
                        child: Material(
                          color: const Color(0xFFE8F1FE),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: Color(0xFFC7DCFD)),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: _addExtraPhoneField,
                            child: const Icon(
                              Icons.add_rounded,
                              color: Color(0xFF2563EB),
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
                  ],
                ),
              ),
              for (int i = 0; i < _extraPhoneControllers.length; i++) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _extraPhoneControllers[i],
                        keyboardType: TextInputType.phone,
                        onChanged: (_) {
                          if (_showValidationErrors) setState(() {});
                        },
                        inputFormatters: [
                          _KzLeadingDigitStripper(),
                          _extraPhoneMasks[i],
                        ],
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textDark,
                        ),
                        decoration: _softKzPhoneDeco(
                          hasError:
                              _showValidationErrors && _isExtraPhoneInvalid(i),
                        ),
                        validator: (v) {
                          final digits =
                              (v ?? '').replaceAll(RegExp(r'\D'), '');
                          if (digits.isEmpty) return null;
                          return digits.length != 10
                              ? TranslationService.t('dir_phone_10_err', lang)
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 48,
                      height: 50,
                      child: Material(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _removeExtraPhoneField(i),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Color(0xFFDC2626),
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (!_isShortEmergencyNumber)
                CheckboxListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: EdgeInsets.zero,
                  value: _sameWhatsApp,
                  onChanged: (v) {
                    setState(() => _sameWhatsApp = v ?? true);
                    _saveDraft(immediate: true);
                  },
                  title: Text(
                    TranslationService.t('dir_same_wa_cb', lang),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.subtextLight,
                    ),
                  ),
                ),
              if (!_sameWhatsApp && !_isShortEmergencyNumber) ...[
                const SizedBox(height: 6),
                KeyedSubtree(
                  key: _whatsappFieldKey,
                  child: TextFormField(
                    controller: _whatsappController,
                    keyboardType: TextInputType.phone,
                    onChanged: (_) {
                      if (_showValidationErrors) setState(() {});
                    },
                    inputFormatters: [
                      _KzLeadingDigitStripper(),
                      _whatsappMask,
                    ],
                    style: GoogleFonts.inter(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textDark,
                    ),
                    decoration: _softKzPhoneDeco(
                      hint: TranslationService.t('dir_wa_label', lang),
                      hasError: _showValidationErrors && _isWhatsappInvalid,
                    ),
                    validator: (v) {
                      final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                      if (digits.isEmpty) return null;
                      return digits.length != 10
                          ? TranslationService.t('dir_phone_10_err', lang)
                          : null;
                    },
                  ),
                ),
              ],
              const SizedBox(height: _fieldGap),

              // 6. Фотографии (до 3 шт.)
              _fieldLabel(
                TranslationService.t(
                  _section == DirectorySection.masters
                      ? 'dir_photos_work_label'
                      : 'dir_photos_label',
                  lang,
                ),
              ),
              const SizedBox(height: _labelGap),
              _buildCoverPhotosRow(lang),

              // 7. Меню и блюда (для Кафе и Баз отдыха — перенесено со 2-й вкладки на 1-ю!)
              if (_hasCatalog) ...[
                const SizedBox(height: _fieldGap),
                _buildMenuCardOnMainTab(lang),
              ],
            ],
          ),
        ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFEEF2F8))),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () => _handleNextTab(lang),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  TranslationService.t('dir_next_btn', lang),
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCoverPhotosRow(String lang) {
    final allSources = [
      ..._existingPhotoUrls.map(DirectoryPhotoSource.url),
      ..._newPhotoFiles.map(DirectoryPhotoSource.file),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final double tileWidth =
            ((constraints.maxWidth - 16) / 3).floorToDouble().clamp(0.0, 200.0);
        const double tileHeight = 86;

        final tiles = <Widget>[
          for (int i = 0; i < _existingPhotoUrls.length; i++)
            _photoTile(
              width: tileWidth,
              height: tileHeight,
              image: Image.network(
                _existingPhotoUrls[i],
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: AppColors.bgLight,
                  child: const Icon(
                    Icons.image_outlined,
                    color: AppColors.subtextDark,
                    size: 22,
                  ),
                ),
              ),
              isMain: i == 0,
              mainBadgeLabel: TranslationService.t('dir_main_photo', lang),
              makeMainTooltip:
                  TranslationService.t('dir_make_main_photo', lang),
              onMakeMain: i == 0
                  ? null
                  : () => setState(() {
                        final url = _existingPhotoUrls.removeAt(i);
                        _existingPhotoUrls.insert(0, url);
                      }),
              onTap: () => DirectoryPhotoViewer.openSources(
                context,
                allSources,
                initialIndex: i,
                title: _titleController.text.trim(),
              ),
              onRemove: () =>
                  setState(() => _existingPhotoUrls.removeAt(i)),
            ),
          for (int i = 0; i < _newPhotoFiles.length; i++)
            _photoTile(
              width: tileWidth,
              height: tileHeight,
              image: Image.file(_newPhotoFiles[i], fit: BoxFit.cover),
              isMain: _existingPhotoUrls.isEmpty && i == 0,
              mainBadgeLabel: TranslationService.t('dir_main_photo', lang),
              makeMainTooltip:
                  TranslationService.t('dir_make_main_photo', lang),
              onMakeMain: (_existingPhotoUrls.isEmpty && i == 0)
                  ? null
                  : () {
                      setState(() {
                        final file = _newPhotoFiles.removeAt(i);
                        _newPhotoFiles.insert(0, file);
                      });
                      _saveDraft(immediate: true);
                    },
              onTap: () => DirectoryPhotoViewer.openSources(
                context,
                allSources,
                initialIndex: _existingPhotoUrls.length + i,
                title: _titleController.text.trim(),
              ),
              onRemove: () {
                setState(() => _newPhotoFiles.removeAt(i));
                _saveDraft(immediate: true);
              },
            ),
          if (allSources.length < _maxPhotos)
            GestureDetector(
              onTap: () => _pickCoverPhotos(lang),
              child: Container(
                width: tileWidth,
                height: tileHeight,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: AppColors.bgLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFC7D9FA)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.photo_camera_rounded,
                      color: AppColors.primary,
                      size: 24,
                    ),
                    const SizedBox(height: 5),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        TranslationService.t('dir_add_photo_btn', lang),
                        maxLines: 1,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ];

        return Row(
          children: [
            for (int i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              tiles[i],
            ],
          ],
        );
      },
    );
  }

  Widget _buildMenuCardOnMainTab(String lang) {
    final bool isHotSprings = _section == DirectorySection.hotSprings;
    final bool isFlowers = _section == DirectorySection.flowers;
    final String baseTitle = TranslationService.t(
      isHotSprings
          ? 'dir_price_list'
          : isFlowers
              ? 'dir_flowers_catalog_card_title'
              : 'dir_menu_card_title',
      lang,
    );
    final String titleText = _menuDrafts.isNotEmpty
        ? '$baseTitle (${_menuDrafts.length})'
        : baseTitle;
    final String subtitle = TranslationService.t(
      isHotSprings
          ? 'dir_price_card_sub'
          : isFlowers
              ? 'dir_flowers_catalog_card_sub'
              : 'dir_menu_card_sub',
      lang,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isHotSprings
                      ? const Color(0xFFEBFAFB)
                      : isFlowers
                          ? const Color(0xFFFFF0F6)
                          : const Color(0xFFFFF5EB),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isHotSprings
                      ? Icons.hot_tub_rounded
                      : isFlowers
                          ? Icons.local_florist_rounded
                          : Icons.restaurant_rounded,
                  color: isHotSprings
                      ? AppColors.catHotSprings
                      : isFlowers
                          ? const Color(0xFFEC4899)
                          : AppColors.catCafe,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          titleText,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF2F8),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            TranslationService.t('dir_optional_badge', lang),
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.subtextLight,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.subtextLight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: TextButton.icon(
              onPressed: () => _openMenuDishEditor(lang),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  TranslationService.t(
                    isHotSprings
                        ? 'dir_add_price_btn'
                        : isFlowers
                            ? 'dir_flowers_add_item_btn'
                            : 'dir_add_dish_btn',
                    lang,
                  ),
                  maxLines: 1,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: AppColors.primaryLight,
                foregroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          if (_menuDrafts.isNotEmpty) ...[
            const SizedBox(height: 10),
            ..._menuDrafts.asMap().entries.map((e) {
              final d = e.value;
              final allDishSources = [
                ...d.item.allPhotos.map(DirectoryPhotoSource.url),
                ...d.localPhotos.map(DirectoryPhotoSource.file),
              ];
              final hasDishPhoto = allDishSources.isNotEmpty;
              final firstSource = hasDishPhoto ? allDishSources.first : null;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openMenuDishEditor(lang, editIndex: e.key),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          if (hasDishPhoto && firstSource != null)
                            GestureDetector(
                              onTap: () => DirectoryPhotoViewer.openSources(
                                context,
                                allDishSources,
                                title: d.item.name,
                                subtitle: _formatDraftPrice(d.item.price, lang),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      firstSource.file != null
                                          ? Image.file(
                                              firstSource.file!,
                                              fit: BoxFit.cover,
                                            )
                                          : Image.network(
                                              firstSource.url!,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  _dishDraftPlaceholder(),
                                            ),
                                      if (allDishSources.length > 1)
                                        Positioned(
                                          right: 2,
                                          bottom: 2,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black
                                                  .withValues(alpha: 0.68),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '${allDishSources.length}',
                                              style: GoogleFonts.inter(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else
                            _dishDraftPlaceholder(),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${d.item.name} • ${_formatDraftPrice(d.item.price, lang)}',
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                Text(
                                  '${TranslationService.translateDirectorySubCategory(d.item.category, lang)}${d.item.description.isNotEmpty ? ' • ${d.item.description}' : ''}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: AppColors.subtextLight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: TranslationService.t(
                              'dir_dish_edit_btn',
                              lang,
                            ),
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            padding: EdgeInsets.zero,
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            onPressed: () =>
                                _openMenuDishEditor(lang, editIndex: e.key),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            padding: EdgeInsets.zero,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.redAccent,
                              size: 20,
                            ),
                            onPressed: () {
                              setState(() => _menuDrafts.removeAt(e.key));
                              _saveDraft(immediate: true);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildAdditionalTab(String lang) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const ValueKey('dir_submit_tab_1'),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              if (!_isShortEmergencyNumber) ...[
                _buildCollapsiblePaymentCard(lang),
                const SizedBox(height: _cardGap),
              ],
              _buildCollapsibleScheduleCard(lang),
              if (_hasOptionalServices) ...[
                const SizedBox(height: _cardGap),
                _buildOptionalServicesCard(lang),
              ],
              if (_supportsDelivery) ...[
                const SizedBox(height: _cardGap),
                _buildDeliveryCard(lang),
              ],
              if (_section == DirectorySection.hotSprings ||
                  _section == DirectorySection.hotels ||
                  _section == DirectorySection.flowers) ...[
                const SizedBox(height: _cardGap),
                _buildHotSpringsTagsCard(lang),
              ],
              const SizedBox(height: _cardGap),
              _buildDescriptionCard(lang),
              const SizedBox(height: _cardGap),
              _buildCollapsibleSocialAndMapCard(lang),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFEEF2F8))),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _submitting ? null : () => _openPreview(lang),
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          TranslationService.t('dir_preview_btn', lang),
                          maxLines: 1,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF172033),
                        side: const BorderSide(color: Color(0xFFD6E0EE)),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 6,
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _submitting ? null : () => _submit(lang),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _submitButtonLabel(lang),
                                maxLines: 1,
                                style: GoogleFonts.inter(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCollapsiblePaymentCard(String lang) {
    const allOptions = DirectoryItemModel.standardPaymentMethods;
    final hasSelection = _paymentMethods.isNotEmpty;
    final selectedSummary = _paymentMethods
        .map((m) => _paymentDisplayLabel(m, lang))
        .join(', ');

    final String subtitle = _expandPayment
        ? TranslationService.t('dir_payment_card_sub_open', lang)
        : (hasSelection
            ? selectedSummary
            : TranslationService.t('dir_payment_card_sub_closed', lang));

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _expandPayment
              ? AppColors.primaryBorder
              : const Color(0xFFE8EEF7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() => _expandPayment = !_expandPayment),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryLight,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.credit_card_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TranslationService.t('dir_payment_label', lang),
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          softWrap: true,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: (!_expandPayment && hasSelection)
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: (!_expandPayment && hasSelection)
                                ? AppColors.success
                                : AppColors.subtextLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _expandPayment
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.chevron_right_rounded,
                    color: AppColors.subtextLight,
                  ),
                ],
              ),
            ),
          ),
          if (_expandPayment)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: allOptions.map((method) {
                  final selected = _paymentMethods.contains(method);
                  return GestureDetector(
                    onTap: () => _togglePaymentMethod(method),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primary : AppColors.bgLight,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: selected
                              ? AppColors.primary
                              : const Color(0xFFE4E9F2),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _paymentDisplayLabel(method, lang),
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color:
                                  selected ? Colors.white : AppColors.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCollapsibleScheduleCard(String lang) {
    final dayLabels =
        TranslationService.t('dir_sched_days_short', lang).split(',');
    final hasValue = _is24Hours || _hoursController.text.trim().isNotEmpty;
    final String subtitle = _expandSchedule
        ? TranslationService.t('dir_schedule_card_sub_open', lang)
        : (_is24Hours
            ? TranslationService.t('dir_open_247', lang)
            : (_hoursController.text.trim().isNotEmpty
                ? _hoursController.text.trim()
                : TranslationService.t('dir_schedule_card_sub_closed', lang)));

    Widget timePickerCard(
      String label,
      TimeOfDay? value,
      VoidCallback onTap, {
      Key? key,
    }) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.subtextLight,
              ),
            ),
            const SizedBox(height: 6),
            Material(
              key: key,
              color: AppColors.bgLight,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: value != null
                      ? const Color(0xFF93C5FD)
                      : const Color(0xFFE4E9F2),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 18,
                          color: value != null
                              ? AppColors.primary
                              : AppColors.subtextLight,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                value != null
                                    ? DirectoryScheduleHelpers.formatTimeOfDay(
                                        value,
                                      )
                                    : '--:--',
                                maxLines: 1,
                                style: GoogleFonts.inter(
                                  fontSize: 14.5,
                                  height: 1.15,
                                  letterSpacing: 0.4,
                                  fontWeight: FontWeight.w700,
                                  color: value != null
                                      ? AppColors.textDark
                                      : AppColors.subtextDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _expandSchedule
              ? AppColors.primaryBorder
              : const Color(0xFFE8EEF7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() => _expandSchedule = !_expandSchedule),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryLight,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.schedule_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TranslationService.t(
                            'dir_schedule_card_title',
                            lang,
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          softWrap: true,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: (!_expandSchedule && hasValue)
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: (!_expandSchedule && hasValue)
                                ? AppColors.success
                                : AppColors.subtextLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_expandSchedule) ...[
                    GestureDetector(
                      onTap: () {
                        setState(() => _is24Hours = !_is24Hours);
                        _saveDraft(immediate: true);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _is24Hours
                              ? AppColors.success
                              : const Color(0xFFE6F9F0),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '24/7',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color:
                                _is24Hours ? Colors.white : AppColors.success,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.keyboard_arrow_up_rounded,
                      color: AppColors.subtextLight,
                    ),
                  ] else
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.subtextLight,
                    ),
                ],
              ),
            ),
          ),
          if (_expandSchedule && !_is24Hours)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: List.generate(7, (idx) {
                      final dayNum = idx + 1;
                      final selected = _workDays.contains(dayNum);
                      final label = idx < dayLabels.length
                          ? dayLabels[idx]
                          : DirectoryScheduleHelpers.shortWeekdaysRu[idx];
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: idx < 6 ? 5 : 0),
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                if (selected && _workDays.length > 1) {
                                  _workDays.remove(dayNum);
                                } else {
                                  _workDays.add(dayNum);
                                }
                                _syncScheduleText();
                              });
                              _saveDraft(immediate: true);
                            },
                            child: Container(
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.bgLight,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  label,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? Colors.white
                                        : AppColors.subtextLight,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      timePickerCard(
                        TranslationService.t('dir_sched_open_label', lang),
                        _openTime,
                        () => _pickScheduleTime(isOpen: true),
                      ),
                      const SizedBox(width: 10),
                      timePickerCard(
                        TranslationService.t('dir_sched_close_label', lang),
                        _closeTime,
                        () => _pickScheduleTime(isOpen: false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _hasBreak
                          ? const Color(0xFFFFFBEB)
                          : AppColors.bgLight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _hasBreak
                            ? const Color(0xFFFDE68A)
                            : const Color(0xFFE4E9F2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.free_breakfast_outlined,
                          size: 18,
                          color: _hasBreak
                              ? const Color(0xFFD97706)
                              : AppColors.subtextLight,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            TranslationService.t(
                              'dir_sched_break_label',
                              lang,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                        Switch.adaptive(
                          key: const ValueKey('dir_sched_break_switch'),
                          value: _hasBreak,
                          activeTrackColor: AppColors.primary,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onChanged: (enabled) {
                            setState(() {
                              _hasBreak = enabled;
                              if (enabled) {
                                _breakStartTime ??=
                                    const TimeOfDay(hour: 13, minute: 0);
                                _breakEndTime ??=
                                    const TimeOfDay(hour: 14, minute: 0);
                              } else {
                                _breakStartTime = null;
                                _breakEndTime = null;
                              }
                              _syncScheduleText();
                            });
                            _saveDraft(immediate: true);
                          },
                        ),
                      ],
                    ),
                  ),
                  if (_hasBreak) ...[
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        timePickerCard(
                          TranslationService.t(
                            'dir_sched_break_start_label',
                            lang,
                          ),
                          _breakStartTime,
                          () => _pickBreakTime(isStart: true),
                          key: const ValueKey('dir_sched_break_start_btn'),
                        ),
                        const SizedBox(width: 10),
                        timePickerCard(
                          TranslationService.t(
                            'dir_sched_break_end_label',
                            lang,
                          ),
                          _breakEndTime,
                          () => _pickBreakTime(isStart: false),
                          key: const ValueKey('dir_sched_break_end_btn'),
                        ),
                      ],
                    ),
                  ],
                  if (_openTime != null || _closeTime != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _hoursController.text,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            setState(() {
                              _openTime = null;
                              _closeTime = null;
                              _hasBreak = false;
                              _breakStartTime = null;
                              _breakEndTime = null;
                              _hoursController.clear();
                            });
                            _saveDraft(immediate: true);
                          },
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: AppColors.subtextLight,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOptionalServicesCard(String lang) {
    final (IconData cardIcon, String baseTitleKey, String addBtnKey) =
        switch (_section) {
      DirectorySection.medicine => (
          Icons.medical_services_outlined,
          'dir_med_services_card_title',
          'dir_med_add_service_btn',
        ),
      DirectorySection.autoServices => (
          Icons.build_outlined,
          'dir_auto_services_card_title',
          'dir_auto_add_service_btn',
        ),
      DirectorySection.masters => (
          Icons.handyman_outlined,
          'dir_auto_services_card_title',
          'dir_auto_add_service_btn',
        ),
      DirectorySection.emergency => (
          Icons.contact_phone_outlined,
          'dir_emerg_contacts_card_title',
          'dir_emerg_add_contact_btn',
        ),
      DirectorySection.hotSprings => (
          Icons.hotel_outlined,
          'dir_hotsprings_rooms_card_title',
          'dir_hotsprings_add_room_btn',
        ),
      DirectorySection.hotels => (
          Icons.hotel_outlined,
          'dir_hotsprings_rooms_card_title',
          'dir_hotels_add_room_btn',
        ),
      DirectorySection.flowers => (
          Icons.local_florist_outlined,
          'dir_flowers_catalog_card_title',
          'dir_flowers_add_item_btn',
        ),
      DirectorySection.cafe => (
          Icons.restaurant_menu_rounded,
          'dir_menu_card_title',
          'dir_add_dish_btn',
        ),
    };
    final String baseTitle = TranslationService.t(baseTitleKey, lang);
    final String titleText =
        _menuDrafts.isNotEmpty ? '$baseTitle (${_menuDrafts.length})' : baseTitle;
    final String addBtnText = TranslationService.t(addBtnKey, lang);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8EEF7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: Color(0xFFF2F6FE),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  cardIcon,
                  color: const Color(0xFF2563EB),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  titleText,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: TextButton.icon(
              onPressed: () => _openMenuDishEditor(lang),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  addBtnText,
                  maxLines: 1,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFF2F6FE),
                foregroundColor: const Color(0xFF2563EB),
                side: const BorderSide(color: Color(0xFFD6E4FF)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          if (_menuDrafts.isNotEmpty) ...[
            const SizedBox(height: 10),
            ..._menuDrafts.asMap().entries.map((e) {
              final d = e.value;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFD),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE8EEF7)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.item.name,
                            maxLines: 2,
                            softWrap: true,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _section == DirectorySection.emergency
                                ? '${TranslationService.translateDirectorySubCategory(d.item.category, lang)}${d.item.phone.isNotEmpty ? ' • ${d.item.phone}' : ''}'
                                : d.item.category.trim().isEmpty
                                    ? _formatDraftPrice(d.item.price, lang)
                                    : '${TranslationService.translateDirectorySubCategory(d.item.category, lang)} • ${_formatDraftPrice(d.item.price, lang)}',
                            maxLines: 2,
                            softWrap: true,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.subtextLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: TranslationService.t(
                        (_section == DirectorySection.hotSprings ||
                                _section == DirectorySection.hotels)
                            ? 'dir_edit_room_title'
                            : _section == DirectorySection.emergency
                                ? 'dir_edit_contact_title'
                                : 'dir_edit_service_title',
                        lang,
                      ),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      onPressed: () =>
                          _openMenuDishEditor(lang, editIndex: e.key),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.redAccent,
                        size: 20,
                      ),
                      onPressed: () {
                        setState(() => _menuDrafts.removeAt(e.key));
                        _saveDraft(immediate: true);
                      },
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildDeliveryCard(String lang) {
    final bool hasDelivery = _deliveryType != 'none';

    Widget optionRow(String code, String labelKey) {
      final bool selected = _deliveryType == code;
      return InkWell(
        key: ValueKey('delivery_opt_$code'),
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          setState(
            () => _deliveryType = selected ? 'none' : code,
          );
          _saveDraft(immediate: true);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFF2563EB) : Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFF2563EB)
                        : const Color(0xFFCBD5E1),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  TranslationService.t(labelKey, lang),
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF172033),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8EEF7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppColors.successLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.delivery_dining_rounded,
                  color: AppColors.success,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  TranslationService.t('dir_delivery_label', lang),
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              Switch.adaptive(
                value: hasDelivery,
                activeTrackColor: AppColors.primary,
                onChanged: (enabled) {
                  setState(
                    () => _deliveryType = enabled ? 'free' : 'none',
                  );
                  _saveDraft(immediate: true);
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          optionRow('free', 'dir_delivery_free'),
          optionRow('courier', 'dir_delivery_courier'),
        ],
      ),
    );
  }

  Widget _buildHotSpringsTagsCard(String lang) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8EEF7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel(_featuresLabel(lang)),
          if (_section.presetTags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _section.presetTags.map((preset) {
                final selected = _hasTagSelected(preset, lang);
                return FilterChip(
                  selected: selected,
                  visualDensity: const VisualDensity(
                    horizontal: -2,
                    vertical: -3,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  label: Text(
                    TranslationService.translateDirectorySubCategory(
                      preset,
                      lang,
                    ),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AppColors.textDark,
                    ),
                  ),
                  selectedColor: AppColors.primary,
                  checkmarkColor: Colors.white,
                  backgroundColor: AppColors.bgLight,
                  side: BorderSide(
                    color: selected
                        ? AppColors.primary
                        : const Color(0xFFCBD5E1),
                  ),
                  onSelected: (_) => _togglePresetTag(preset, lang),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 10),
          TextFormField(
            controller: _tagsController,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: const [CapitalizeFirstLetterFormatter()],
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textDark,
            ),
            decoration: _softInputDeco(hint: _featuresHint(lang)),
          ),
        ],
      ),
    );
  }

  Widget _buildDescriptionCard(String lang) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8EEF7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppColors.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.description_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      TranslationService.t('dir_desc_label', lang),
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      TranslationService.t('dir_desc_card_sub', lang),
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: AppColors.subtextLight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _descController,
            minLines: 3,
            maxLines: 6,
            maxLength: 2000,
            textInputAction: TextInputAction.newline,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: const [CapitalizeFirstLetterFormatter()],
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textDark,
            ),
            decoration: _softInputDeco(hint: _descHintForSection(lang)),
          ),
        ],
      ),
    );
  }

  Widget _buildCollapsibleSocialAndMapCard(String lang) {
    final filledParts = <String>[
      if (_instagramController.text.trim().isNotEmpty) 'Instagram',
      if (_tiktokController.text.trim().isNotEmpty) 'TikTok',
      if (_twoGisController.text.trim().isNotEmpty) '2GIS',
    ];
    final hasAny = filledParts.isNotEmpty;
    final String subtitle = (!_expandSocialAndMap && hasAny)
        ? filledParts.join(', ')
        : TranslationService.t('dir_social_map_sub', lang);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _expandSocialAndMap
              ? AppColors.primaryBorder
              : const Color(0xFFE8EEF7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () =>
                setState(() => _expandSocialAndMap = !_expandSocialAndMap),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryLight,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.public_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TranslationService.t('dir_social_map_title', lang),
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          softWrap: true,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: (!_expandSocialAndMap && hasAny)
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: (!_expandSocialAndMap && hasAny)
                                ? AppColors.success
                                : AppColors.subtextLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _expandSocialAndMap
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.chevron_right_rounded,
                    color: AppColors.subtextLight,
                  ),
                ],
              ),
            ),
          ),
          if (_expandSocialAndMap)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_isShortEmergencyNumber) ...[
                    TextFormField(
                      controller: _instagramController,
                      keyboardType: TextInputType.url,
                      onChanged: (_) => setState(() {}),
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textDark,
                      ),
                      decoration: _softInputDeco(
                        hint: TranslationService.t('dir_instagram_hint', lang),
                        label: 'Instagram',
                        prefixIcon: const Icon(
                          Icons.camera_alt_outlined,
                          size: 19,
                          color: Color(0xFFE1306C),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _tiktokController,
                      keyboardType: TextInputType.url,
                      onChanged: (_) => setState(() {}),
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textDark,
                      ),
                      decoration: _softInputDeco(
                        hint: TranslationService.t('dir_tiktok_hint', lang),
                        label: 'TikTok',
                        prefixIcon: const Icon(
                          Icons.music_note_rounded,
                          size: 19,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextFormField(
                    controller: _twoGisController,
                    keyboardType: TextInputType.url,
                    onChanged: (_) => setState(() {}),
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textDark,
                    ),
                    decoration: _softInputDeco(
                      hint: 'https://go.2gis.com/...',
                      label: TranslationService.t('dir_2gis_label', lang),
                      prefixIcon: const Icon(
                        Icons.location_on_rounded,
                        size: 19,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  if (DirectoryItemModel.directoryChatEnabled &&
                      !_isShortEmergencyNumber) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                TranslationService.t(
                                  'dir_allow_chat_switch',
                                  lang,
                                ),
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textDark,
                                ),
                              ),
                              Text(
                                TranslationService.t(
                                  'dir_allow_chat_sub',
                                  lang,
                                ),
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: AppColors.subtextLight,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Switch.adaptive(
                          value: _allowChat,
                          activeTrackColor: AppColors.primary,
                          onChanged: (v) {
                            setState(() => _allowChat = v);
                            if (_hasDraftContent) {
                              _saveDraft(immediate: true);
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _selectorTile({
    required Widget leading,
    required String text,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.bgLight,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE8EEF7)),
          ),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.subtextLight,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _submitButtonLabel(String lang) {
    if (widget.existingItem != null) {
      return widget.isAdminMode
          ? TranslationService.t('dir_save_changes', lang)
          : TranslationService.t('dir_save_and_moderate', lang);
    }
    return widget.isAdminMode
        ? TranslationService.t('dir_publish_now', lang)
        : TranslationService.t('dir_send_moderation', lang);
  }

  String _descHintForSection(String lang) {
    if (_subCategory == 'Бытовая техника') {
      return TranslationService.t('dir_desc_hint_appliances', lang);
    }
    switch (_section) {
      case DirectorySection.cafe:
        return TranslationService.t('dir_desc_hint_cafe', lang);
      case DirectorySection.medicine:
        return TranslationService.t('dir_desc_hint_med', lang);
      case DirectorySection.autoServices:
        return TranslationService.t('dir_desc_hint_auto', lang);
      case DirectorySection.masters:
        return TranslationService.t('dir_desc_hint_masters', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_desc_hint_hotsprings', lang);
      case DirectorySection.hotels:
        return TranslationService.t('dir_desc_hint_hotels', lang);
      case DirectorySection.flowers:
        return TranslationService.t('dir_desc_hint_flowers', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_desc_hint_emerg', lang);
    }
  }

  void _openPreview(String lang) {
    final phone = _isShortEmergencyNumber
        ? _phoneController.text.trim()
        : (_phoneController.text.replaceAll(RegExp(r'\D'), '').isNotEmpty
            ? _assembleKzPhone(_phoneController.text)
            : '');
    final whatsapp = _sameWhatsApp
        ? (_isShortEmergencyNumber ? '' : phone)
        : (_whatsappController.text.replaceAll(RegExp(r'\D'), '').isNotEmpty
            ? _assembleKzPhone(_whatsappController.text)
            : '');
    final tags = (_section == DirectorySection.hotSprings ||
            _section == DirectorySection.hotels ||
            _section == DirectorySection.flowers)
        ? _tagsController.text
            .split(',')
            .map(DirectoryActionHelpers.capitalizeFirst)
            .where((e) => e.isNotEmpty)
            .take(8)
            .toList()
        : const <String>[];
    final now = DateTime.now();

    final draftItem = DirectoryItemModel(
      id: widget.existingItem?.id ?? 'preview',
      section: _section,
      subCategory: _subCategory,
      title: DirectoryActionHelpers.capitalizeFirst(_titleController.text),
      description: DirectoryActionHelpers.capitalizeFirst(_descController.text),
      city: _city,
      address: DirectoryActionHelpers.capitalizeFirst(_addressController.text),
      phone: phone,
      extraPhones: _collectExtraPhones(phone),
      whatsapp: whatsapp,
      workingHours: _is24Hours ? '24/7' : _hoursController.text.trim(),
      is24Hours: _is24Hours,
      deliveryType: _supportsDelivery ? _deliveryType : 'none',
      allowChat: DirectoryItemModel.directoryChatEnabled &&
                  !_isShortEmergencyNumber
              ? _allowChat
              : false,
      twoGisUrl: _twoGisController.text.trim(),
      instagramUrl:
          _isShortEmergencyNumber ? '' : _instagramController.text.trim(),
      tiktokUrl: _isShortEmergencyNumber ? '' : _tiktokController.text.trim(),
      photos: List<String>.from(_existingPhotoUrls),
      tags: tags,
      paymentMethods:
          _isShortEmergencyNumber ? const [] : List<String>.from(_paymentMethods),
      menuItems: _supportsMenuItems
          ? _menuDrafts.map((d) => d.item).toList()
          : const [],
      status: widget.isAdminMode ? 'approved' : 'pending',
      authorId: widget.existingItem?.authorId ?? '',
      isVerified: widget.isAdminMode,
      createdAt: now,
      updatedAt: now,
    );

    final coverSources = <DirectoryPhotoSource>[
      ..._existingPhotoUrls.map(DirectoryPhotoSource.url),
      ..._newPhotoFiles.map(DirectoryPhotoSource.file),
    ];
    final menuEntries = _supportsMenuItems
        ? _menuDrafts
            .map((d) => (item: d.item, localPhotos: d.localPhotos))
            .toList()
        : const <({DirectoryMenuItem item, List<File> localPhotos})>[];

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DirectoryPreviewScreen(
          draftItem: draftItem,
          coverSources: coverSources,
          menuEntries: menuEntries,
          submitLabel: _submitButtonLabel(lang),
          onConfirmSubmit: () => _submit(lang),
        ),
      ),
    );
  }

  Widget _fieldLabel(String text) {
    final baseStyle = GoogleFonts.inter(
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: AppColors.textDark,
    );
    if (text.endsWith(' *')) {
      return Text.rich(
        TextSpan(
          text: text.substring(0, text.length - 2),
          style: baseStyle,
          children: [
            TextSpan(
              text: ' *',
              style: baseStyle.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }
    return Text(text, style: baseStyle);
  }

  InputDecoration _softInputDeco({
    required String hint,
    String? label,
    Widget? prefixIcon,
    bool hasError = false,
  }) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppColors.subtextLight,
        ),
        hintStyle: GoogleFonts.inter(
          fontSize: 13.5,
          color: AppColors.subtextDark,
        ),
        errorMaxLines: 2,
        errorStyle: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.danger,
          height: 1.2,
        ),
        prefixIcon: prefixIcon,
        prefixIconConstraints:
            const BoxConstraints(minWidth: 38, minHeight: 38),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        filled: true,
        fillColor: hasError ? const Color(0xFFFFF5F5) : const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFDCE5F2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: hasError ? AppColors.danger : const Color(0xFFDCE5F2),
            width: hasError ? 1.5 : 1.0,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.8),
        ),
      );

  InputDecoration _softKzPhoneDeco({String? hint, bool hasError = false}) =>
      InputDecoration(
        hintText: hint ?? '(___) ___-__-__',
        hintStyle: GoogleFonts.inter(
          fontSize: 14,
          color: AppColors.subtextDark,
        ),
        errorMaxLines: 2,
        errorStyle: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.danger,
          height: 1.2,
        ),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 12, right: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.call_outlined,
                color: hasError ? AppColors.danger : AppColors.primary,
                size: 19,
              ),
              const SizedBox(width: 8),
              Text(
                '+7',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        filled: true,
        fillColor: hasError ? const Color(0xFFFFF5F5) : const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFDCE5F2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: hasError ? AppColors.danger : const Color(0xFFDCE5F2),
            width: hasError ? 1.5 : 1.0,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.8),
        ),
      );

  Widget _dishDraftPlaceholder() {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6E5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(
        Icons.restaurant_menu_rounded,
        color: Color(0xFFEA580C),
        size: 22,
      ),
    );
  }

  Widget _photoTile({
    required double width,
    required double height,
    required Widget image,
    required VoidCallback onRemove,
    VoidCallback? onTap,
    bool isMain = false,
    String mainBadgeLabel = 'Главное',
    String makeMainTooltip = 'Сделать главным',
    VoidCallback? onMakeMain,
  }) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: onTap,
            child: Container(
              foregroundDecoration: isMain
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.primary, width: 2),
                    )
                  : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: image,
              ),
            ),
          ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: onRemove,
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
        if (isMain)
          Positioned(
            left: 4,
            right: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                mainBadgeLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          )
        else if (onMakeMain != null)
          Positioned(
            left: 4,
            bottom: 4,
            child: Tooltip(
              message: makeMainTooltip,
              child: GestureDetector(
                onTap: onMakeMain,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.star_outline_rounded,
                    size: 14,
                    color: Colors.white,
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

class _KzLeadingDigitStripper extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final oldDigits = oldValue.text.replaceAll(RegExp(r'\D'), '');
    final newDigits = newValue.text.replaceAll(RegExp(r'\D'), '');

    // Не даём начинать ввод с «8» — код +7 уже подставлен.
    if (oldDigits.isEmpty && newDigits == '8') {
      return oldValue;
    }

    // При вставке полного 11-значного номера (8707... или +7707...) убираем ведущую 8/7.
    if (newDigits.length == 11 &&
        (newDigits.startsWith('8') || newDigits.startsWith('7'))) {
      final local10 = newDigits.substring(1);
      return TextEditingValue(
        text: local10,
        selection: TextSelection.collapsed(offset: local10.length),
      );
    }
    return newValue;
  }
}

class _MenuDraft {
  final DirectoryMenuItem item;
  final List<File> localPhotos;

  _MenuDraft({required this.item, this.localPhotos = const []});
}
