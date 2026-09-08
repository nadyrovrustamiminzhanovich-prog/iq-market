import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:iqmarket/services/auth_service.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/services/telegram_bot_service.dart';
import 'package:iqmarket/translations/profile_strings.dart';
import 'package:iqmarket/theme/app_colors.dart';

class ProfileVerificationSheet extends StatefulWidget {
  final String lang;
  final bool isDark;
  final Function(String phone) onVerified;

  const ProfileVerificationSheet({
    super.key,
    required this.lang,
    required this.isDark,
    required this.onVerified,
  });

  static void show({
    required BuildContext context,
    required String lang,
    required bool isDark,
    required Function(String phone) onVerified,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ProfileVerificationSheet(
        lang: lang,
        isDark: isDark,
        onVerified: onVerified,
      ),
    );
  }

  @override
  State<ProfileVerificationSheet> createState() => _ProfileVerificationSheetState();
}

class _ProfileVerificationSheetState extends State<ProfileVerificationSheet> {
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  final MaskTextInputFormatter _phoneMask = MaskTextInputFormatter(
    mask: '+7 (###) ###-##-##',
    filter: {"#": RegExp(r'[0-9]')},
  );

  StreamSubscription? _tgSessionSub;
  Timer? _timer;
  bool _isTimerRunning = false;
  int _timerSeconds = 60;
  String? _tgSessionToken;
  String _tgCode = '';
  String? _sheetError;
  bool _isWaitingForBot = false;
  bool _isVerifying = false;

  String _t(String key) {
    return profileStrings[key]?[widget.lang] ?? profileStrings[key]?['Русский'] ?? key;
  }

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    String initialPhone = user?.phoneNumber ?? '';
    if (initialPhone.isEmpty) {
      initialPhone = StorageService.getString('user_phone') ?? '';
    }
    if (initialPhone.isNotEmpty) {
      final digits = initialPhone.replaceAll(RegExp(r'\D'), '');
      String localDigits = digits;
      if (digits.length == 11 && (digits.startsWith('7') || digits.startsWith('8'))) {
        localDigits = digits.substring(1);
      } else if (digits.length > 11) {
        localDigits = digits.substring(digits.length - 10);
      }
      _phoneCtrl.text = _phoneMask.maskText(localDigits);
    }
  }

  @override
  void dispose() {
    _tgSessionSub?.cancel();
    _timer?.cancel();
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _isTimerRunning = true;
    _timerSeconds = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (mounted && _timerSeconds > 0) {
        setState(() => _timerSeconds--);
      } else {
        _isTimerRunning = false;
        t.cancel();
        if (mounted) setState(() {});
      }
    });
  }

  Future<void> _startTelegramAuth() async {
    String cleanPhone = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.startsWith('8') && cleanPhone.length == 11) {
      cleanPhone = '7${cleanPhone.substring(1)}';
    } else if (cleanPhone.length == 10) {
      cleanPhone = '7$cleanPhone';
    }

    // Operator validation
    if (cleanPhone.length != 11) {
      setState(() => _sheetError = _t('phone_length_error'));
      return;
    }
    if (!cleanPhone.startsWith('7')) {
      setState(() => _sheetError = _t('phone_start_error'));
      return;
    }

    final operatorCode = cleanPhone.substring(1, 4);
    final validPrefixes = [
      '700', '701', '702', '703', '704', '705', '706', '707', '708', '709',
      '747', '750', '751', '760', '761', '762', '763', '764',
      '771', '775', '776', '777', '778'
    ];
    if (!validPrefixes.contains(operatorCode)) {
      setState(() => _sheetError = '${_t('operator_code_error')}: $operatorCode! ❌');
      return;
    }

    setState(() {
      _isWaitingForBot = true;
      _sheetError = null;
    });

    try {
      _tgSessionToken = await AuthService.startTelegramSession(phone: cleanPhone);
      _tgSessionSub?.cancel();
      _tgSessionSub = AuthService.watchTelegramSession(_tgSessionToken!).listen((snap) {
        if (!snap.exists) return;
        final data = snap.data();
        if (data == null) return;

        final String? chatId = data['chat_id'];
        final String? otp = data['otp'];

        if (chatId != null && otp != null && otp.isNotEmpty) {
          _tgSessionSub?.cancel();
          if (mounted) {
            setState(() {
              _tgCode = otp;
              _isWaitingForBot = false;
              _sheetError = null;
            });
            _startTimer();
          }
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isWaitingForBot = false;
          _sheetError = '${_t('session_start_error')}: $e';
        });
      }
    }
  }

  Future<void> _verifyOtp() async {
    setState(() => _isVerifying = true);
    try {
      final callable = FirebaseFunctions.instance.httpsCallable('verifyTelegramOtp');
      final result = await callable.call({
        'otp': _codeCtrl.text.trim(),
        'phone': _phoneCtrl.text,
        'sessionToken': _tgSessionToken,
      });

      if (result.data['success'] == true) {
        widget.onVerified(_phoneCtrl.text);
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_t('account_verified_success')),
              backgroundColor: const Color(0xFF229ED9),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        throw Exception('Ошибка проверки кода');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _sheetError = '${_t('error')}: $e';
        });
      }
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final surfaceColor = AppColors.surface(isDark);
    final txtColor = AppColors.text(isDark);
    final subtxtColor = AppColors.subtext(isDark);
    final primaryColor = AppColors.primary;

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(35)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          top: 24,
          left: 24,
          right: 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: subtxtColor.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 24),
            Icon(Icons.shield_rounded, color: primaryColor, size: 48),
            const SizedBox(height: 16),
            Text(
              _t('verification_title'),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: txtColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _t('verification_desc'),
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: subtxtColor,
                height: 1.4,
              ),
            ),

            if (_tgCode.isNotEmpty) ...[
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF229ED9), Color(0xFF0088CC)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0088CC).withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.telegram, color: Colors.white, size: 22),
                        const SizedBox(width: 10),
                        Text(
                          _t('code_sent_tg'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            color: Colors.white.withValues(alpha: 0.9),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _tgCode,
                        style: GoogleFonts.firaCode(
                          fontSize: 24,
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 4.0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _t('code_received_bot'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_isWaitingForBot) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF0088CC).withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFF0088CC).withValues(alpha: 0.15)),
                ),
                child: Column(
                  children: [
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(color: Color(0xFF0088CC), strokeWidth: 3),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _t('waiting_bot_start'),
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: txtColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _t('tg_start_instruction'),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: subtxtColor,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () async {
                        if (_tgSessionToken != null) {
                          final botUrl = TelegramBotService.buildBotUrl(_tgSessionToken!);
                          await launchUrl(Uri.parse(botUrl), mode: LaunchMode.externalApplication);
                        }
                      },
                      icon: const Icon(Icons.telegram, color: Colors.white, size: 18),
                      label: Text(_t('reopen_telegram')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0088CC),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Phone Input
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: subtxtColor.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: primaryColor.withValues(alpha: 0.1)),
              ),
              child: TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                inputFormatters: [_phoneMask],
                style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, color: txtColor),
                enabled: !_isWaitingForBot && !_isTimerRunning,
                decoration: InputDecoration(
                  hintText: '+7 (700) 000-00-00',
                  hintStyle: TextStyle(color: subtxtColor.withValues(alpha: 0.4)),
                  border: InputBorder.none,
                  suffixIcon: _isTimerRunning
                      ? Container(
                          alignment: Alignment.centerRight,
                          width: 50,
                          child: Text(
                            '$_timerSeconds с',
                            style: TextStyle(color: primaryColor, fontWeight: FontWeight.w900),
                          ),
                        )
                      : (_isWaitingForBot
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : TextButton(
                              onPressed: _startTelegramAuth,
                              child: Text(
                                _t('next').toUpperCase(),
                                style: const TextStyle(fontWeight: FontWeight.w900),
                              ),
                            )),
                  suffixIconConstraints: const BoxConstraints(minWidth: 80, minHeight: 0),
                ),
              ),
            ),

            if (_isTimerRunning) ...[
              const SizedBox(height: 20),
              Text(
                _t('enter_6_digit_code'),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: subtxtColor.withValues(alpha: 0.7),
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 12),
              Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(
                    opacity: 0.0,
                    child: TextField(
                      controller: _codeCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      autofocus: true,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (v) => setState(() {}),
                      decoration: const InputDecoration(counterText: "", border: InputBorder.none),
                    ),
                  ),
                  IgnorePointer(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(6, (index) {
                        String char = "";
                        if (_codeCtrl.text.length > index) {
                          char = _codeCtrl.text[index];
                        }
                        bool isFocused = _codeCtrl.text.length == index;
                        if (_codeCtrl.text.length == 6 && index == 5) {
                          isFocused = true;
                        }
                        return Container(
                          width: 44,
                          height: 52,
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isFocused
                                  ? const Color(0xFF229ED9)
                                  : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08)),
                              width: isFocused ? 2.2 : 1.0,
                            ),
                            boxShadow: isFocused
                                ? [
                                    BoxShadow(
                                      color: const Color(0xFF229ED9).withValues(alpha: 0.2),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    )
                                  ]
                                : [],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            char,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: txtColor,
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
              if (_sheetError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _sheetError!,
                  style: GoogleFonts.inter(
                    color: Colors.redAccent,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _isVerifying ? null : _verifyOtp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF229ED9),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    elevation: 0,
                  ),
                  child: _isVerifying
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(_t('confirm_code'), style: const TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ] else ...[
              if (_sheetError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _sheetError!,
                  style: GoogleFonts.inter(
                    color: Colors.redAccent,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
