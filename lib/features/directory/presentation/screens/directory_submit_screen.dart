import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import 'package:iqmarket/data/kazakhstan_locations.dart';
import 'package:iqmarket/features/directory/data/directory_service.dart';
import 'package:iqmarket/features/directory/data/models/directory_models.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_action_helpers.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_dish_editor_sheet.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_photo_viewer.dart';
import 'package:iqmarket/features/directory/presentation/widgets/directory_section_icon.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/translation_service.dart';
import 'package:iqmarket/services/user_service.dart';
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

class _DirectorySubmitScreenState extends State<DirectorySubmitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late DirectorySection _section;
  late String _subCategory;
  late String _city;
  late bool _is24Hours;
  String _deliveryType = 'none';
  bool _allowChat = true;
  bool _showOptional = false;
  bool _isShortEmergencyNumber = false;
  bool _sameWhatsApp = true;
  bool _submitting = false;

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

  static const int _maxPhotos = 10;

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

  final List<String> _existingPhotoUrls = [];
  final List<File> _newPhotoFiles = [];
  final List<_MenuDraft> _menuDrafts = [];
  final List<String> _paymentMethods = [];

  bool get _supportsDelivery =>
      _section == DirectorySection.cafe ||
      (_section == DirectorySection.medicine && _subCategory == 'Аптека');

  @override
  void initState() {
    super.initState();
    final existing = widget.existingItem;
    if (existing != null) {
      _section = existing.section;
      final rawSub = existing.subCategory;
      final normalizedSub = switch (rawSub) {
        'Фастфуд' => 'Донер и фастфуд',
        'Выпечка' => 'Торты и выпечка',
        'Массаж / Массажист' => 'Массаж',
        'Грузоперевозки' => 'Грузоперевозки / Спецтехника',
        'Горячие источники' || 'Базы отдыха' => 'Горячие источники и базы отдыха',
        'Аптека 24/7' => 'Аптека',
        'УЗИ и анализы' || 'УЗИ' || 'Анализы / Лаборатория' => 'Лаборатория',
        'Шиномонтаж' || 'Автомойка' => 'СТО и авто',
        'Мебельщик' => 'Другое',
        'Холодильники' || 'Стиральные машины' || 'Кондиционеры' => 'Бытовая техника',
        'Ремонт телефонов и ПК' => 'Телефоны и ПК',
        _ => rawSub,
      };
      final validSubs = _section.subCategories.where((c) => c != 'Все');
      _subCategory = validSubs.contains(normalizedSub)
          ? normalizedSub
          : _defaultSubCategory(_section);
      _city = existing.city;
      _is24Hours = existing.is24Hours || rawSub == 'Аптека 24/7';
      _deliveryType = (_supportsDelivery &&
              (existing.deliveryType == 'free' ||
                  existing.deliveryType == 'courier'))
          ? existing.deliveryType
          : 'none';
      _allowChat = existing.allowChat;
      _titleController.text = existing.title;
      final existingDigits = existing.phone.replaceAll(RegExp(r'\D'), '');
      if (existing.section == DirectorySection.emergency &&
          existingDigits.isNotEmpty &&
          existingDigits.length <= 5) {
        _isShortEmergencyNumber = true;
        _phoneController.text = existing.phone;
      } else {
        final localPhone = _extractLocalKzDigits(existing.phone);
        _phoneController.text =
            localPhone.isNotEmpty ? _phoneMask.maskText(localPhone) : '';
      }
      final localWa = _extractLocalKzDigits(existing.whatsapp);
      _whatsappController.text =
          localWa.isNotEmpty ? _whatsappMask.maskText(localWa) : '';
      _sameWhatsApp =
          existing.whatsapp.isEmpty || existing.whatsapp == existing.phone;
      _addressController.text = existing.address;
      _hoursController.text = existing.workingHours;
      _twoGisController.text = existing.twoGisUrl;
      _instagramController.text = existing.instagramUrl;
      _tiktokController.text = existing.tiktokUrl;
      _tagsController.text = existing.tags.join(', ');
      _descController.text = existing.description;
      _existingPhotoUrls.addAll(existing.photos);
      _paymentMethods.addAll(existing.paymentMethods);
      for (final m in existing.menuItems) {
        _menuDrafts.add(_MenuDraft(item: m));
      }
      _showOptional = existing.is24Hours ||
          existing.workingHours.isNotEmpty ||
          existing.tags.isNotEmpty ||
          existing.description.isNotEmpty ||
          existing.twoGisUrl.isNotEmpty ||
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
      _showOptional = false;
    }
  }

  String _defaultSubCategory(DirectorySection sec) {
    final cats = sec.subCategories.where((c) => c != 'Все').toList();
    return cats.isNotEmpty ? cats.first : 'Все';
  }

  int get _optionalFilledCount {
    int count = 0;
    if (_is24Hours || _hoursController.text.trim().isNotEmpty) count++;
    if (_tagsController.text.trim().isNotEmpty) count++;
    if (_descController.text.trim().isNotEmpty) count++;
    if (_twoGisController.text.trim().isNotEmpty) count++;
    if (_instagramController.text.trim().isNotEmpty) count++;
    if (_tiktokController.text.trim().isNotEmpty) count++;
    return count;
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
  }

  String _featuresLabel(String lang) {
    switch (_section) {
      case DirectorySection.cafe:
        return TranslationService.t('dir_features_label_cafe', lang);
      case DirectorySection.medicine:
        return TranslationService.t('dir_features_label_med', lang);
      case DirectorySection.masters:
        return TranslationService.t('dir_features_label_masters', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_features_label_emerg', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_features_label_hotsprings', lang);
    }
  }

  String _featuresHint(String lang) {
    switch (_section) {
      case DirectorySection.cafe:
        return TranslationService.t('dir_features_hint_cafe', lang);
      case DirectorySection.medicine:
        return TranslationService.t('dir_features_hint_med', lang);
      case DirectorySection.masters:
        return TranslationService.t('dir_features_hint_masters', lang);
      case DirectorySection.emergency:
        return TranslationService.t('dir_features_hint_emerg', lang);
      case DirectorySection.hotSprings:
        return TranslationService.t('dir_features_hint_hotsprings', lang);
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
  }

  Future<void> _addCustomPaymentMethod(String lang) async {
    final ctrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          TranslationService.t('dir_payment_custom_title', lang),
          style: GoogleFonts.inter(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: const [CapitalizeFirstLetterFormatter()],
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF0F172A),
          ),
          decoration: InputDecoration(
            hintText: TranslationService.t('dir_payment_custom_hint', lang),
            hintStyle: GoogleFonts.inter(
              fontSize: 13.5,
              color: const Color(0xFF94A3B8),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(TranslationService.t('cancel', lang)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
            ),
            child: Text(TranslationService.t('dir_add_btn', lang)),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (added != null && added.isNotEmpty && mounted) {
      final normalized = DirectoryActionHelpers.capitalizeFirst(added);
      final exists = _paymentMethods
          .any((m) => m.toLowerCase() == normalized.toLowerCase());
      if (!exists) {
        setState(() => _paymentMethods.add(normalized));
      }
    }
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

  @override
  void dispose() {
    _titleController.dispose();
    _phoneController.dispose();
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
    final total = _existingPhotoUrls.length + _newPhotoFiles.length;
    if (total >= _maxPhotos) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(TranslationService.t('dir_photos_max_err', lang))),
      );
      return;
    }
    final picked = await _picker.pickMultiImage(limit: _maxPhotos - total);
    if (picked.isNotEmpty && mounted) {
      setState(() {
        for (final x in picked.take(_maxPhotos - total)) {
          _newPhotoFiles.add(File(x.path));
        }
      });
    }
  }

  Future<void> _openMenuDishEditor(String lang, {int? editIndex}) async {
    final existing = editIndex != null ? _menuDrafts[editIndex] : null;
    final draft = await DirectoryDishEditorSheet.show(
      context,
      lang: lang,
      existingDish: existing?.item,
      existingLocalPhoto: existing?.localPhoto,
      isHotSprings: _section == DirectorySection.hotSprings,
    );
    if (draft == null || !mounted) return;
    final cleanedItem = (draft.photoRemoved && draft.localPhoto == null)
        ? draft.item.copyWith(photoUrl: '')
        : draft.item;
    final nextDraft = _MenuDraft(
      item: cleanedItem,
      localPhoto: draft.localPhoto,
    );
    setState(() {
      if (editIndex != null) {
        _menuDrafts[editIndex] = nextDraft;
      } else {
        _menuDrafts.add(nextDraft);
      }
    });
  }

  Future<void> _submit(String lang) async {
    if (!_formKey.currentState!.validate()) return;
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
      for (final draft in _menuDrafts) {
        String photoUrl = draft.item.photoUrl;
        if (draft.localPhoto != null) {
          final url = await DirectoryService.uploadDirectoryPhoto(
            draft.localPhoto!,
            uid,
            isMenuPhoto: true,
          );
          if (url != null) photoUrl = url;
        }
        finalMenu.add(
          DirectoryMenuItem(
            id: draft.item.id,
            name: draft.item.name,
            category: draft.item.category,
            price: draft.item.price,
            description: draft.item.description,
            photoUrl: photoUrl,
          ),
        );
      }

      final tags = _tagsController.text
          .split(',')
          .map(DirectoryActionHelpers.capitalizeFirst)
          .where((e) => e.isNotEmpty)
          .take(8)
          .toList();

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
          whatsapp: whatsapp,
          workingHours: _is24Hours ? '24/7' : _hoursController.text.trim(),
          is24Hours: _is24Hours,
          deliveryType: _supportsDelivery ? _deliveryType : 'none',
          allowChat: _isShortEmergencyNumber ? false : _allowChat,
          twoGisUrl: _twoGisController.text.trim(),
          instagramUrl: _instagramController.text.trim(),
          tiktokUrl: _tiktokController.text.trim(),
          photos: uploadedPhotos,
          tags: tags,
          paymentMethods: _isShortEmergencyNumber
              ? const []
              : List<String>.from(_paymentMethods),
          menuItems: (_section == DirectorySection.cafe ||
                  _section == DirectorySection.hotSprings)
              ? finalMenu
              : const [],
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
          whatsapp: whatsapp,
          workingHours: _is24Hours ? '24/7' : _hoursController.text.trim(),
          is24Hours: _is24Hours,
          deliveryType: _supportsDelivery ? _deliveryType : 'none',
          allowChat: _isShortEmergencyNumber ? false : _allowChat,
          twoGisUrl: _twoGisController.text.trim(),
          instagramUrl: _instagramController.text.trim(),
          tiktokUrl: _tiktokController.text.trim(),
          photos: uploadedPhotos,
          tags: tags,
          paymentMethods: _isShortEmergencyNumber
              ? const []
              : List<String>.from(_paymentMethods),
          menuItems: (_section == DirectorySection.cafe ||
                  _section == DirectorySection.hotSprings)
              ? finalMenu
              : const [],
          status: widget.isAdminMode ? 'approved' : 'pending',
          authorId: uid,
          authorName: authorName,
          isVerified: widget.isAdminMode,
          createdAt: now,
          updatedAt: now,
        );
        await DirectoryService.submitItem(item, isAdmin: widget.isAdminMode);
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
          backgroundColor: const Color(0xFF10B981),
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

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<AppConfigProvider>(context).language;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.existingItem != null
              ? (widget.isAdminMode
                  ? TranslationService.t('dir_edit_title', lang)
                  : TranslationService.t('dir_edit_my_title', lang))
              : (widget.isAdminMode
                  ? TranslationService.t('dir_admin_add_title', lang)
                  : TranslationService.t('dir_user_add_title', lang)),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
        actions: widget.isAdminMode
            ? [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(right: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFDBEAFE)),
                    ),
                    child: Text(
                      TranslationService.t('dir_admin_badge', lang),
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF2563EB),
                      ),
                    ),
                  ),
                ),
              ]
            : null,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          children: [
            if (!widget.isAdminMode)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFDBEAFE)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_user_outlined,
                        color: Color(0xFF2563EB), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.existingItem != null
                            ? TranslationService.t(
                                'dir_edit_moderation_banner', lang)
                            : TranslationService.t('dir_moderation_banner', lang),
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1E3A8A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            _sectionLabel(TranslationService.t('dir_section_label', lang)),
            const SizedBox(height: 8),
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisExtent: 56,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              children: DirectorySection.values.map((sec) {
                final selected = sec == _section;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _section = sec;
                      _subCategory = _defaultSubCategory(sec);
                      if (!_supportsDelivery) {
                        _deliveryType = 'none';
                      }
                      if (sec != DirectorySection.emergency) {
                        _isShortEmergencyNumber = false;
                      }
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: sec.gradientColors),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? sec.accentColor : sec.borderColor,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: DirectorySectionIcon(
                              section: sec,
                              size: 22,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            sec.flatTitle(lang),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            _sectionLabel(TranslationService.t('dir_subcat_label', lang)),
            const SizedBox(height: 8),
            if (_section == DirectorySection.masters)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: DirectorySectionX.mastersGroups.map((group) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              group.icon,
                              size: 16,
                              color: const Color(0xFF2563EB),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              TranslationService.t(group.titleKey, lang),
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: group.subCategories.map((cat) {
                            final selected = _subCategory == cat;
                            return ChoiceChip(
                              label: Text(
                                TranslationService.translateDirectorySubCategory(
                                  cat,
                                  lang,
                                ),
                              ),
                              selected: selected,
                              selectedColor: const Color(0xFF2563EB),
                              backgroundColor: Colors.white,
                              labelStyle: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? Colors.white
                                    : const Color(0xFF334155),
                              ),
                              onSelected: (_) => setState(() {
                                _subCategory = cat;
                                if (!_supportsDelivery) {
                                  _deliveryType = 'none';
                                }
                              }),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _section.subCategories
                    .where((c) => c != 'Все')
                    .map((cat) {
                  final selected = _subCategory == cat;
                  return ChoiceChip(
                    label: Text(TranslationService.translateDirectorySubCategory(cat, lang)),
                    selected: selected,
                    selectedColor: const Color(0xFF2563EB),
                    backgroundColor: Colors.white,
                    labelStyle: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : const Color(0xFF334155),
                    ),
                    onSelected: (_) => setState(() {
                      _subCategory = cat;
                      if (!_supportsDelivery) {
                        _deliveryType = 'none';
                      }
                    }),
                  );
                }).toList(),
              ),
            if (_supportsDelivery) ...[
              const SizedBox(height: 16),
              _sectionLabel(TranslationService.t('dir_delivery_label', lang)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  ('free', 'dir_delivery_free', Icons.card_giftcard_rounded),
                  ('courier', 'dir_delivery_courier', Icons.two_wheeler_rounded),
                ].map((opt) {
                  final code = opt.$1;
                  final labelKey = opt.$2;
                  final icon = opt.$3;
                  final selected = _deliveryType == code;
                  return ChoiceChip(
                    avatar: Icon(
                      icon,
                      size: 16,
                      color: selected ? Colors.white : const Color(0xFF475569),
                    ),
                    label: Text(TranslationService.t(labelKey, lang)),
                    selected: selected,
                    selectedColor: const Color(0xFF059669),
                    backgroundColor: Colors.white,
                    labelStyle: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : const Color(0xFF334155),
                    ),
                    onSelected: (isSelected) =>
                        setState(() => _deliveryType = isSelected ? code : 'none'),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _titleController,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: const [CapitalizeFirstLetterFormatter()],
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF0F172A),
              ),
              decoration: _inputDeco(
                TranslationService.t('dir_title_label', lang),
                _section == DirectorySection.cafe
                    ? TranslationService.t('dir_title_hint_cafe', lang)
                    : (_section == DirectorySection.medicine
                        ? TranslationService.t('dir_title_hint_med', lang)
                        : (_section == DirectorySection.emergency
                            ? TranslationService.t('dir_title_hint_emerg', lang)
                            : (_section == DirectorySection.hotSprings
                                ? TranslationService.t(
                                    'dir_title_hint_hotsprings',
                                    lang,
                                  )
                                : TranslationService.t(
                                    'dir_title_hint_masters',
                                    lang,
                                  )))),
              ),
              validator: (v) => (v == null || v.trim().length < 2)
                  ? TranslationService.t('dir_title_err', lang)
                  : null,
            ),
            const SizedBox(height: 12),
            // Город / Село
            InkWell(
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
                      ? TranslationService.t('dir_all_district', lang)
                      : item,
                  onLocationSelected: (c) => setState(() => _city = c),
                );
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on_rounded,
                        color: Color(0xFF2563EB), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${TranslationService.t('dir_city_field_prefix', lang)}$_city',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _addressController,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: const [CapitalizeFirstLetterFormatter()],
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF0F172A),
              ),
              decoration: _inputDeco(
                TranslationService.t('dir_address_label', lang),
                TranslationService.t('dir_address_hint', lang),
              ),
            ),
            const SizedBox(height: 12),
            if (_section == DirectorySection.emergency)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _isShortEmergencyNumber,
                onChanged: (v) {
                  setState(() {
                    _isShortEmergencyNumber = v ?? false;
                    _phoneController.clear();
                    if (_isShortEmergencyNumber) _sameWhatsApp = false;
                  });
                },
                title: Text(
                  TranslationService.t('dir_short_emerg_cb', lang),
                  style: GoogleFonts.inter(
                      fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: _isShortEmergencyNumber
                  ? [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ]
                  : [
                      _KzLeadingDigitStripper(),
                      _phoneMask,
                    ],
              decoration: _isShortEmergencyNumber
                  ? _inputDeco(
                      TranslationService.t('dir_short_num_label', lang),
                      TranslationService.t('dir_short_num_hint', lang),
                    )
                  : _kzPhoneDeco(TranslationService.t('dir_phone_call_label', lang)),
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                if (_isShortEmergencyNumber) {
                  return digits.length < 3
                      ? TranslationService.t('dir_short_num_err', lang)
                      : null;
                }
                return digits.length != 10
                    ? TranslationService.t('dir_phone_10_err', lang)
                    : null;
              },
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _sameWhatsApp,
              onChanged: (v) => setState(() => _sameWhatsApp = v ?? true),
              title: Text(
                TranslationService.t('dir_same_wa_cb', lang),
                style: GoogleFonts.inter(
                    fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
            if (!_sameWhatsApp) ...[
              TextFormField(
                controller: _whatsappController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  _KzLeadingDigitStripper(),
                  _whatsappMask,
                ],
                decoration: _kzPhoneDeco(TranslationService.t('dir_wa_label', lang)),
                validator: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                  if (digits.isEmpty) return null;
                  return digits.length != 10
                      ? TranslationService.t('dir_phone_10_err', lang)
                      : null;
                },
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            _sectionLabel(TranslationService.t('dir_photos_label', lang)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ..._existingPhotoUrls.asMap().entries.map((e) {
                  final allSources = [
                    ..._existingPhotoUrls.map(DirectoryPhotoSource.url),
                    ..._newPhotoFiles.map(DirectoryPhotoSource.file),
                  ];
                  return _photoTile(
                    image: Image.network(e.value, fit: BoxFit.cover),
                    onTap: () => DirectoryPhotoViewer.openSources(
                      context,
                      allSources,
                      initialIndex: e.key,
                      title: _titleController.text.trim(),
                    ),
                    onRemove: () =>
                        setState(() => _existingPhotoUrls.removeAt(e.key)),
                  );
                }),
                ..._newPhotoFiles.asMap().entries.map((e) {
                  final allSources = [
                    ..._existingPhotoUrls.map(DirectoryPhotoSource.url),
                    ..._newPhotoFiles.map(DirectoryPhotoSource.file),
                  ];
                  return _photoTile(
                    image: Image.file(e.value, fit: BoxFit.cover),
                    onTap: () => DirectoryPhotoViewer.openSources(
                      context,
                      allSources,
                      initialIndex: _existingPhotoUrls.length + e.key,
                      title: _titleController.text.trim(),
                    ),
                    onRemove: () =>
                        setState(() => _newPhotoFiles.removeAt(e.key)),
                  );
                }),
                if (_existingPhotoUrls.length + _newPhotoFiles.length < _maxPhotos)
                  GestureDetector(
                    onTap: () => _pickCoverPhotos(lang),
                    child: Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.add_a_photo_outlined,
                              color: Color(0xFF2563EB)),
                          const SizedBox(height: 4),
                          Text(
                            TranslationService.t('dir_photo_btn', lang),
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (_section == DirectorySection.cafe ||
                _section == DirectorySection.hotSprings) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _sectionLabel(
                      '${TranslationService.t(_section == DirectorySection.hotSprings ? 'dir_price_header' : 'dir_menu_header', lang)} (${_menuDrafts.length})',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _openMenuDishEditor(lang),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                      TranslationService.t(
                        _section == DirectorySection.hotSprings
                            ? 'dir_add_price_btn'
                            : 'dir_add_dish_btn',
                        lang,
                      ),
                    ),
                  ),
                ],
              ),
              if (_menuDrafts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    TranslationService.t(
                      _section == DirectorySection.hotSprings
                          ? 'dir_price_empty_hint'
                          : 'dir_menu_empty_hint',
                      lang,
                    ),
                    style: GoogleFonts.inter(
                        fontSize: 12.5, color: const Color(0xFF64748B)),
                  ),
                )
              else
                ..._menuDrafts.asMap().entries.map((e) {
                  final d = e.value;
                  final hasDishPhoto =
                      d.localPhoto != null || d.item.photoUrl.isNotEmpty;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () =>
                            _openMenuDishEditor(lang, editIndex: e.key),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              if (hasDishPhoto)
                                GestureDetector(
                                  onTap: () => DirectoryPhotoViewer.openSources(
                                    context,
                                    [
                                      d.localPhoto != null
                                          ? DirectoryPhotoSource.file(
                                              d.localPhoto,
                                            )
                                          : DirectoryPhotoSource.url(
                                              d.item.photoUrl,
                                            ),
                                    ],
                                    title: d.item.name,
                                    subtitle: DirectoryActionHelpers.formatTenge(
                                      d.item.price,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: SizedBox(
                                      width: 48,
                                      height: 48,
                                      child: d.localPhoto != null
                                          ? Image.file(
                                              d.localPhoto!,
                                              fit: BoxFit.cover,
                                            )
                                          : Image.network(
                                              d.item.photoUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  _dishDraftPlaceholder(),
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
                                      '${d.item.name} • ${DirectoryActionHelpers.formatTenge(d.item.price)}',
                                      style: GoogleFonts.inter(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${TranslationService.translateDirectorySubCategory(d.item.category, lang)}${d.item.description.isNotEmpty ? ' • ${d.item.description}' : ''}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: const Color(0xFF64748B),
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
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  color: Color(0xFF2563EB),
                                  size: 20,
                                ),
                                onPressed: () =>
                                    _openMenuDishEditor(lang, editIndex: e.key),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Colors.redAccent,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    setState(() => _menuDrafts.removeAt(e.key)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
            if (!_isShortEmergencyNumber) ...[
              const SizedBox(height: 18),
              _buildPaymentMethodsSection(lang),
            ],
            const SizedBox(height: 18),
            _buildOptionalCard(lang),
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _submitting ? null : () => _submit(lang),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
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
                    : Text(
                        widget.existingItem != null
                            ? (widget.isAdminMode
                                ? TranslationService.t('dir_save_changes', lang)
                                : TranslationService.t(
                                    'dir_save_and_moderate', lang))
                            : (widget.isAdminMode
                                ? TranslationService.t('dir_publish_now', lang)
                                : TranslationService.t(
                                    'dir_send_moderation', lang)),
                        style: GoogleFonts.inter(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodsSection(String lang) {
    final allOptions = <String>[
      ...DirectoryItemModel.standardPaymentMethods,
      ..._paymentMethods.where(
        (m) => !DirectoryItemModel.standardPaymentMethods.contains(m),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.payments_outlined,
                size: 18,
                color: Color(0xFF059669),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  TranslationService.t('dir_payment_label', lang),
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            TranslationService.t('dir_payment_helper', lang),
            style: GoogleFonts.inter(
              fontSize: 12,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              ...allOptions.map((method) {
                final selected = _paymentMethods.contains(method);
                return FilterChip(
                  selected: selected,
                  label: Text(
                    TranslationService.translateDirectorySubCategory(
                      method,
                      lang,
                    ),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color:
                          selected ? Colors.white : const Color(0xFF334155),
                    ),
                  ),
                  selectedColor: const Color(0xFF059669),
                  checkmarkColor: Colors.white,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: selected
                        ? const Color(0xFF059669)
                        : const Color(0xFFCBD5E1),
                  ),
                  onSelected: (_) => _togglePaymentMethod(method),
                );
              }),
              ActionChip(
                label: Text(
                  TranslationService.t('dir_payment_add_custom', lang),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2563EB),
                  ),
                ),
                backgroundColor: const Color(0xFFEFF6FF),
                side: const BorderSide(color: Color(0xFFBFDBFE)),
                onPressed: () => _addCustomPaymentMethod(lang),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOptionalCard(String lang) {
    final filledCount = _optionalFilledCount;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _showOptional
              ? const Color(0xFFBFDBFE)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _showOptional = !_showOptional),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      size: 18,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TranslationService.t(
                              'dir_optional_section_title', lang),
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          filledCount > 0
                              ? '${TranslationService.t('dir_optional_filled_prefix', lang)}$filledCount'
                              : TranslationService.t(
                                  'dir_optional_section_sub', lang),
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: filledCount > 0
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: filledCount > 0
                                ? const Color(0xFF059669)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _showOptional
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: const Color(0xFF64748B),
                  ),
                ],
              ),
            ),
          ),
          if (_showOptional)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _is24Hours,
                    onChanged: (v) => setState(() => _is24Hours = v),
                    title: Text(
                      TranslationService.t('dir_is24_switch', lang),
                      style: GoogleFonts.inter(
                          fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (!_is24Hours) ...[
                    TextFormField(
                      controller: _hoursController,
                      onChanged: (_) => setState(() {}),
                      decoration: _inputDeco(
                        TranslationService.t('dir_hours_label', lang),
                        '09:00 – 22:00',
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _sectionLabel(_featuresLabel(lang)),
                  if (_section.presetTags.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      TranslationService.t('dir_features_helper', lang),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: _section.presetTags.map((preset) {
                        final selected = _hasTagSelected(preset, lang);
                        return FilterChip(
                          selected: selected,
                          label: Text(
                            TranslationService.translateDirectorySubCategory(
                                preset, lang),
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFF334155),
                            ),
                          ),
                          selectedColor: const Color(0xFF2563EB),
                          checkmarkColor: Colors.white,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: selected
                                ? const Color(0xFF2563EB)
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
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: _inputDeco(
                      TranslationService.t('dir_tags_label', lang),
                      _featuresHint(lang),
                    ),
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
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: _inputDeco(
                      TranslationService.t('dir_desc_label', lang),
                      _subCategory == 'Бытовая техника'
                          ? TranslationService.t(
                              'dir_desc_hint_appliances',
                              lang,
                            )
                          : TranslationService.t('dir_desc_hint', lang),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _twoGisController,
                    keyboardType: TextInputType.url,
                    onChanged: (_) => setState(() {}),
                    decoration: _inputDeco(
                      TranslationService.t('dir_2gis_label', lang),
                      'https://go.2gis.com/...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _instagramController,
                    keyboardType: TextInputType.url,
                    onChanged: (_) => setState(() {}),
                    decoration: _inputDeco(
                      TranslationService.t('dir_instagram_label', lang),
                      TranslationService.t('dir_instagram_hint', lang),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _tiktokController,
                    keyboardType: TextInputType.url,
                    onChanged: (_) => setState(() {}),
                    decoration: _inputDeco(
                      TranslationService.t('dir_tiktok_label', lang),
                      TranslationService.t('dir_tiktok_hint', lang),
                    ),
                  ),
                  if (!_isShortEmergencyNumber) ...[
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _allowChat,
                      onChanged: (v) => setState(() => _allowChat = v),
                      title: Text(
                        TranslationService.t('dir_allow_chat_switch', lang),
                        style: GoogleFonts.inter(
                            fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        TranslationService.t('dir_allow_chat_sub', lang),
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF0F172A),
        ),
      );

  InputDecoration _inputDeco(String label, String hint) => InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: GoogleFonts.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF64748B),
        ),
        hintStyle: GoogleFonts.inter(
          fontSize: 13.5,
          color: const Color(0xFF94A3B8),
        ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      );

  InputDecoration _kzPhoneDeco(String label) => InputDecoration(
        labelText: label,
        hintText: '(700) 000-00-00',
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 14, right: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.phone_outlined,
                  color: Color(0xFF64748B), size: 19),
              const SizedBox(width: 8),
              Text(
                '+7',
                style: GoogleFonts.inter(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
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
    required Widget image,
    required VoidCallback onRemove,
    VoidCallback? onTap,
  }) {
    return Stack(
      children: [
        GestureDetector(
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(width: 82, height: 82, child: image),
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
              child: const Icon(Icons.close_rounded,
                  size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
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
  final File? localPhoto;

  _MenuDraft({required this.item, this.localPhoto});
}
