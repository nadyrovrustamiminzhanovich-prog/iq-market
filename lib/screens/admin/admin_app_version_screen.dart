import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:iqmarket/services/version_service.dart';
import 'package:iqmarket/widgets/update_available_sheet.dart';

/// Экран управления обновлениями приложения для администратора (app_config/version_info).
class AdminAppVersionScreen extends StatefulWidget {
  const AdminAppVersionScreen({super.key});

  @override
  State<AdminAppVersionScreen> createState() => _AdminAppVersionScreenState();
}

class _AdminAppVersionScreenState extends State<AdminAppVersionScreen> {
  final _latestCodeCtrl = TextEditingController(
    text: VersionService.currentVersionCode.toString(),
  );
  final _latestNameCtrl = TextEditingController(
    text: VersionService.currentVersionName,
  );
  final _minCodeCtrl = TextEditingController(text: '1');
  final _storeUrlCtrl = TextEditingController(
    text: VersionService.defaultStoreUrl,
  );
  final _changelogRuCtrl = TextEditingController();
  final _changelogKkCtrl = TextEditingController();
  final _changelogUgCtrl = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentConfig();
  }

  @override
  void dispose() {
    _latestCodeCtrl.dispose();
    _latestNameCtrl.dispose();
    _minCodeCtrl.dispose();
    _storeUrlCtrl.dispose();
    _changelogRuCtrl.dispose();
    _changelogKkCtrl.dispose();
    _changelogUgCtrl.dispose();
    super.dispose();
  }

  String _rawChangelogToText(dynamic raw) {
    if (raw is List) {
      return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).join('\n');
    }
    if (raw is String) return raw.trim();
    return '';
  }

  Future<void> _loadCurrentConfig() async {
    try {
      final data = await VersionService.fetchRawVersionConfig();
      if (!mounted) return;
      if (data != null) {
        final latestCode = data['latest_version_code'];
        final minCode = data['min_version_code'] ?? data['min_supported_version_code'];
        final latestName = (data['latest_version_name'] as String?)?.trim() ?? '';
        final storeUrl = (data['store_url'] as String?)?.trim() ?? '';
        final nestedChangelog = data['changelog'] is Map
            ? Map<String, dynamic>.from(data['changelog'] as Map)
            : const <String, dynamic>{};

        if (latestCode != null) _latestCodeCtrl.text = latestCode.toString();
        if (latestName.isNotEmpty) _latestNameCtrl.text = latestName;
        if (minCode != null) _minCodeCtrl.text = minCode.toString();
        if (storeUrl.isNotEmpty) _storeUrlCtrl.text = storeUrl;

        _changelogRuCtrl.text = _rawChangelogToText(
          data['changelog_ru'] ?? nestedChangelog['changelog_ru'] ?? nestedChangelog['ru'],
        );
        _changelogKkCtrl.text = _rawChangelogToText(
          data['changelog_kk'] ?? nestedChangelog['changelog_kk'] ?? nestedChangelog['kk'],
        );
        _changelogUgCtrl.text = _rawChangelogToText(
          data['changelog_ug'] ?? nestedChangelog['changelog_ug'] ?? nestedChangelog['ug'],
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось загрузить настройки: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  int? get _parsedLatest => int.tryParse(_latestCodeCtrl.text.trim());
  int? get _parsedMin => int.tryParse(_minCodeCtrl.text.trim());

  void _previewSheet() {
    final latest = _parsedLatest ?? VersionService.currentVersionCode;
    final preview = UpdateChangelog(
      storeUrl: _storeUrlCtrl.text.trim().isNotEmpty
          ? _storeUrlCtrl.text.trim()
          : VersionService.defaultStoreUrl,
      latestVersionCode: latest,
      latestVersionName: _latestNameCtrl.text.trim(),
      changelogByLang: {
        'changelog_ru': _changelogRuCtrl.text.trim(),
        'changelog_kk': _changelogKkCtrl.text.trim(),
        'changelog_ug': _changelogUgCtrl.text.trim(),
      },
    );
    UpdateAvailableSheet.show(context, preview, recordDismissOnClose: false);
  }

  Future<void> _saveConfig() async {
    final latest = _parsedLatest;
    final min = _parsedMin;
    final latestName = _latestNameCtrl.text.trim();

    if (latest == null || latest < 1) {
      _showError('Укажите корректный код последней версии (число >= 1).');
      return;
    }
    if (min == null || min < 1) {
      _showError('Укажите корректный минимальный код версии (число >= 1).');
      return;
    }
    if (min > latest) {
      _showError('Минимальная версия ($min) не может быть выше последней ($latest).');
      return;
    }
    if (latestName.isEmpty) {
      _showError('Укажите название версии (например, 1.0.3).');
      return;
    }

    if (min > 1) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Включить жёсткую блокировку?'),
          content: Text(
            'Минимальная версия установлена в $min. Все пользователи со сборкой ниже $min не смогут войти в приложение и увидят экран обязательного обновления.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
              child: const Text('Подтвердить', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() => _isSaving = true);
    try {
      await VersionService.saveVersionConfig(
        latestVersionCode: latest,
        latestVersionName: latestName,
        minVersionCode: min,
        storeUrl: _storeUrlCtrl.text,
        changelogRu: _changelogRuCtrl.text,
        changelogKk: _changelogKkCtrl.text,
        changelogUg: _changelogUgCtrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Настройки обновления сохранены в Firestore ✅'),
          backgroundColor: Color(0xFF16A879),
        ),
      );
    } catch (e) {
      _showError('Ошибка сохранения: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: const Color(0xFFEF4444)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF0F172A), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Обновление приложения',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildStatusCard(),
                  const SizedBox(height: 14),
                  _buildVersionsCard(),
                  const SizedBox(height: 14),
                  _buildChangelogCard(),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSaving ? null : _previewSheet,
                          icon: Icon(PhosphorIcons.eye(), size: 18),
                          label: const Text('Предпросмотр'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            foregroundColor: const Color(0xFF0F172A),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: _isSaving ? null : _saveConfig,
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(PhosphorIcons.floppyDisk(), size: 18),
                          label: Text(_isSaving ? 'Сохранение...' : 'Сохранить в Firestore'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2864E8),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  Widget _buildStatusCard() {
    final latest = _parsedLatest;
    final min = _parsedMin;
    final latestName = _latestNameCtrl.text.trim();

    late String badgeText;
    late Color badgeColor;

    if (latest == null || min == null || latest < 1 || min < 1 || min > latest) {
      badgeText = 'Ошибка: проверьте номера версий (мин. версия <= последней)';
      badgeColor = const Color(0xFFEF4444);
    } else if (min > 1) {
      badgeText = 'Включена жёсткая блокировка (сборки < $min будут заблокированы)';
      badgeColor = const Color(0xFFF59E0B);
    } else if (latest > VersionService.currentVersionCode) {
      final label = latestName.isNotEmpty ? 'v$latestName / код $latest' : 'код $latest';
      badgeText = 'Активно мягкое обновление (до $label)';
      badgeColor = const Color(0xFF2864E8);
    } else {
      badgeText = 'Мягкое обновление готово к релизу (блокировки отключены)';
      badgeColor = const Color(0xFF16A879);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(PhosphorIcons.deviceMobile(), size: 18, color: const Color(0xFF667085)),
              const SizedBox(width: 8),
              Text(
                'Текущая сборка на этом телефоне: v${VersionService.currentVersionName} (код ${VersionService.currentVersionCode})',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF667085),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              badgeText,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: badgeColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVersionsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Номера версий и ссылка',
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _latestCodeCtrl,
                  label: 'Код новой сборки',
                  hint: '6',
                  isNumber: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _latestNameCtrl,
                  label: 'Название версии',
                  hint: '1.0.3',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _minCodeCtrl,
            label: 'Минимальная обязательная версия',
            hint: '1',
            isNumber: true,
          ),
          const SizedBox(height: 6),
          Text(
            'Оставьте 1 для мягкого обновления. Поднимайте только при критической поломке старых сборок.',
            style: GoogleFonts.inter(
              fontSize: 11.5,
              color: const Color(0xFF667085),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _storeUrlCtrl,
            label: 'Ссылка на Google Play',
            hint: VersionService.defaultStoreUrl,
          ),
        ],
      ),
    );
  }

  Widget _buildChangelogCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Что нового (каждая строка — отдельный пункт)',
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _changelogRuCtrl,
            label: 'Русский (changelog_ru)',
            hint: 'Отправка фото при шаринге в WhatsApp\nУлучшена стабильность чатов',
            maxLines: 4,
          ),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _changelogKkCtrl,
            label: 'Қазақша (changelog_kk)',
            hint: 'WhatsApp-қа суретпен бөлісу қосылды\nЧат тұрақтылығы жақсартылды',
            maxLines: 4,
          ),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _changelogUgCtrl,
            label: 'Уйғурчә (changelog_ug)',
            hint: 'WhatsApp-та рәсим билән бөлүшүш қошулди\nЧат муқимлиғи яхшиланди',
            maxLines: 4,
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    bool isNumber = false,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      keyboardType: isNumber
          ? TextInputType.number
          : (maxLines > 1 ? TextInputType.multiline : TextInputType.text),
      inputFormatters: isNumber ? [FilteringTextInputFormatter.digitsOnly] : null,
      maxLines: maxLines,
      onChanged: isNumber || controller == _latestNameCtrl ? (_) => setState(() {}) : null,
      style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF0F172A)),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF94A3B8)),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF2864E8), width: 1.5),
        ),
      ),
    );
  }
}
