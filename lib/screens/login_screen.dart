import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'package:iqmarket/data/legal_texts.dart';

import 'package:iqmarket/services/storage_service.dart';
import 'package:provider/provider.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:iqmarket/providers/taxi_provider.dart';
import 'package:iqmarket/screens/home/home_screen.dart';
import 'package:iqmarket/translations/login_strings.dart';
import 'package:iqmarket/widgets/auth/auth_components.dart';
import 'package:iqmarket/widgets/auth/forgot_password_sheet.dart';
import 'package:iqmarket/widgets/auth/telegram_auth_flow.dart';
import 'package:iqmarket/widgets/auth/email_auth_form.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/services/auth_service.dart';
import 'package:iqmarket/services/network_service.dart';
import 'package:iqmarket/screens/legal_info_screen.dart';

class LoginScreen extends StatefulWidget {
  final String lang;
  final bool autoStartTelegramLogin;
  // Экран входа открывается из 7 разных мест приложения — обычно как
  // самостоятельный пункт меню, где после успешного входа правильно уйти на
  // главную. Но AuthGateBottomSheet открывает его как "заглушку" поверх
  // экрана, где пользователь что-то уже делал (товар/чат/жалоба) — раньше
  // pushReplacement на главную в любом случае терял это место, пользователь
  // терялся и терял начатое действие. Флаг включён ТОЛЬКО там.
  final bool returnToCallerOnSuccess;
  const LoginScreen({
    super.key,
    this.lang = 'Русский',
    this.autoStartTelegramLogin = false,
    this.returnToCallerOnSuccess = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isLogin = true;
  bool _showEmailForm = false;
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;

  String get _selectedLang {
    try {
      return Provider.of<AppConfigProvider>(context).language;
    } catch (e) {
      return widget.lang;
    }
  }
  bool _languageManuallyChanged = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoStartTelegramLogin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleTelegramLogin();
      });
    }
  }

  // ===================== TRANSLATIONS =====================
  String _t(String key) {
    return loginStrings[key]?[_selectedLang] ?? loginStrings[key]?['Русский'] ?? key;
  }

  Future<bool> _ensureOnline() async {
    if (await NetworkService.isOffline()) {
      _showError(_t('err_offline'));
      return false;
    }
    return true;
  }

  // ===================== FIREBASE ERROR HANDLER =====================
  String _firebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use': return _t('err_email_used');
      case 'user-not-found': return _t('err_user_not_found');
      case 'wrong-password': return _t('err_wrong_pwd');
      case 'invalid-credential': return _t('err_wrong_pwd');
      case 'weak-password': return _t('err_weak_pwd');
      case 'invalid-email': return _t('err_invalid_email');
      case 'too-many-requests': return _t('err_too_many');
      case 'network-request-failed': return _t('err_network_failed');
      default: return e.message ?? e.code;
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.redAccent, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));
  }

  void _showSuccess(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: const Color(0xFF10B981), behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));
  }

  // ===================== LEGAL TEXT =====================
  void _showLegalText(String title) {
    String content = LegalTexts.getTermsOfService(_selectedLang);
    if (title.contains('конфиденц') || title.contains('Құпия') || title.contains('Мәхпий')) {
      content = LegalTexts.getPrivacyPolicy(_selectedLang);
    }
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (c) => Container(
      height: MediaQuery.of(context).size.height * 0.85, padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      child: Column(children: [
        Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(10))),
        const SizedBox(height: 20),
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900), textAlign: TextAlign.center),
        const SizedBox(height: 20),
        Expanded(child: SingleChildScrollView(physics: const BouncingScrollPhysics(), child: Text(content, style: const TextStyle(color: Colors.black87, height: 1.6, fontSize: 13)))),
      ]),
    ));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ============================================================
  //                    FIREBASE AUTH METHODS
  // ============================================================

  Future<void> _handleRegister() async {
    if (_isLoading) return;
    if (!await _ensureOnline()) return;
    if (_nameController.text.trim().isEmpty) { _showError(_t('err_name')); return; }
    if (_emailController.text.trim().isEmpty || !_emailController.text.contains('@')) { _showError(_t('err_invalid_email')); return; }
    if (_passwordController.text.length < 6) { _showError(_t('err_weak_pwd')); return; }
    if (_passwordController.text != _confirmPasswordController.text) { _showError(_t('err_pwd_match')); return; }

    setState(() => _isLoading = true);
    try {
      await AuthService.registerWithEmail(
        _emailController.text.trim(),
        _passwordController.text,
        _nameController.text.trim(),
      ).timeout(const Duration(seconds: 25));
      
      _showSuccess(_t('success_reg'));
      
      // Строгая верификация: выходим из сессии, не пускаем внутрь
      await AuthService.signOut();
      
      if (!mounted) return;
      // Автоматически переключаем на вкладку "Вход"
      setState(() => _isLogin = true);
      _passwordController.clear();
      _confirmPasswordController.clear();
    } on TimeoutException {
      _showError(_t('err_timeout'));
    } on FirebaseAuthException catch (e) {
      _showError(_firebaseError(e));
    } catch (e) {
      _showError(_t('err_general') + ': $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleLogin() async {
    if (_isLoading) return;
    if (!await _ensureOnline()) return;
    if (_emailController.text.trim().isEmpty) { _showError(_t('err_invalid_email')); return; }
    if (_passwordController.text.isEmpty) { _showError(_t('err_wrong_pwd')); return; }

    setState(() => _isLoading = true);
    try {
      final userCred = await AuthService.loginWithEmail(
        _emailController.text.trim(),
        _passwordController.text,
      ).timeout(const Duration(seconds: 25));
      
      final user = userCred.user;
      if (user != null && !user.emailVerified) {
        final unverifiedEmail = _emailController.text.trim();
        final unverifiedPassword = _passwordController.text;
        await AuthService.signOut();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_t('email_not_verified')),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              action: SnackBarAction(
                label: _t('resend_email_btn'),
                textColor: Colors.white,
                onPressed: () => _resendVerificationEmail(unverifiedEmail, unverifiedPassword),
              ),
            ),
          );
        }
        return; // Жёстко блокируем вход!
      }

      await _finalizeLogin(
        user?.displayName ?? _emailController.text.split('@')[0],
        email: user?.email,
        photoUrl: user?.photoURL,
        isVerified: false,
      );
    } on TimeoutException {
      _showError(_t('err_timeout'));
    } on FirebaseAuthException catch (e) {
      _showError(_firebaseError(e));
    } catch (e) {
      _showError(_t('err_general') + ': $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Письмо при регистрации шлётся один раз (AuthService.registerWithEmail) —
  // если оно потерялось/ушло в спам, до этого фикса подтвердить почту было
  // физически невозможно. Логинимся заново теми же данными только чтобы
  // получить свежий User и вызвать sendEmailVerification ещё раз.
  Future<void> _resendVerificationEmail(String email, String password) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final cred = await AuthService.loginWithEmail(email, password).timeout(const Duration(seconds: 15));
      await cred.user?.sendEmailVerification();
      await AuthService.signOut();
      _showSuccess(_t('resend_email_sent'));
    } on TimeoutException {
      _showError(_t('err_timeout'));
    } on FirebaseAuthException catch (e) {
      _showError(_firebaseError(e));
    } catch (e) {
      _showError(_t('err_general') + ': $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleResetPassword(String email) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      await AuthService.resetPassword(email.trim());
      _showSuccess(_t('success_reset'));
    } on FirebaseAuthException catch (e) {
      _showError(_firebaseError(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onForgotPassword() {
    ForgotPasswordSheet.show(
      context: context,
      initialEmail: _emailController.text,
      lang: _selectedLang,
      onResetPassword: _handleResetPassword,
    );
  }

  // ===================== GOOGLE (v7) =====================
  Future<void> _handleGoogleSignIn() async {
    if (_isLoading) return;
    if (!await _ensureOnline()) return;
    setState(() => _isLoading = true);
    try {
      final uc = await AuthService.signInWithGoogle().timeout(const Duration(seconds: 25));
      if (uc != null) {
        await _finalizeLogin(
          uc.user?.displayName ?? 'Google User',
          email: uc.user?.email,
          photoUrl: uc.user?.photoURL,
          isVerified: false,
        );
      }
    } on TimeoutException {
      _showError(_t('err_timeout'));
    } on GoogleSignInException catch (e) {
      // google_sign_in v7 всегда бросает типизированный GoogleSignInException
      // с конкретным .code — раньше ошибки распознавались через
      // e.toString().contains('canceled'), что ловило "canceled" в описании
      // СОВСЕМ других сбоев. В частности, Android Credential Manager сам
      // закрывает окно выбора аккаунта кодом canceled не только по тапу
      // пользователя (например, если нет доступного аккаунта для выбора) —
      // поэтому нельзя утверждать, что это сделал именно пользователь.
      debugPrint('Google Sign-In Error: ${e.code} ${e.description} ${e.details}');
      final detail = '${e.description ?? ''} ${e.details ?? ''}'.toLowerCase();
      switch (e.code) {
        case GoogleSignInExceptionCode.canceled:
        case GoogleSignInExceptionCode.interrupted:
        case GoogleSignInExceptionCode.uiUnavailable:
          _showError(_t('google_err_closed'));
          break;
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          if (detail.contains('10') || detail.contains('developer')) {
            _showError(_t('google_err_dev'));
          } else {
            _showError(_t('google_err_config'));
          }
          break;
        case GoogleSignInExceptionCode.userMismatch:
          _showError(_t('google_err_mismatch'));
          break;
        case GoogleSignInExceptionCode.unknownError:
          _showError('${_t('err_google_failed')}: ${e.description ?? e.code}');
          break;
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'account-exists-with-different-credential' || e.code == 'invalid-credential') {
        _showError(_t('social_err_account_exists'));
      } else {
        _showError(_firebaseError(e));
      }
    } catch (e) {
      debugPrint('Google Sign-In Error: $e');
      final errStr = e.toString();
      if (errStr.contains('network_error') || errStr.contains('SocketException')) {
        _showError(_t('err_network_failed'));
      } else {
        _showError('${_t('err_google_failed')}: ${errStr.replaceAll('PlatformException', '')}');
      }
    } finally { if (mounted) setState(() => _isLoading = false); }
  }

  // ===================== APPLE =====================
  Future<void> _handleAppleSignIn() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final uc = await AuthService.signInWithApple();
      if (uc != null) {
        await _finalizeLogin(
          uc.user?.displayName ?? 'Apple User',
          email: uc.user?.email,
          isVerified: false,
        );
      }
    } on SignInWithAppleAuthorizationException catch (e) {
      // Apple, в отличие от Android Credential Manager, ставит code:.canceled
      // только по реальному действию пользователя — здесь это можно
      // утверждать безопасно.
      debugPrint('Apple Sign-In Error: ${e.code} ${e.message}');
      _showError(e.code == AuthorizationErrorCode.canceled ? _t('apple_err_canceled') : _t('apple_err_generic'));
    } on FirebaseAuthException catch (e) {
      if (e.code == 'account-exists-with-different-credential' || e.code == 'invalid-credential') {
        _showError(_t('social_err_account_exists'));
      } else {
        _showError(_firebaseError(e));
      }
    } catch (e) {
      debugPrint('Apple: $e');
      _showError(_t('apple_err_generic'));
    } finally { if (mounted) setState(() => _isLoading = false); }
  }

  // ===================== TELEGRAM BOT (Session-based) =====================
  void _handleTelegramLogin() async {
    if (_isLoading) return;
    if (!await _ensureOnline()) return;
    setState(() => _isLoading = true);
    try {
      await TelegramAuthFlow.start(
        context: context,
        lang: _selectedLang,
        onFinalize: ({
          required String displayName,
          required String verifiedPhone,
          required String telegramUsername,
        }) async {
          await _finalizeLogin(
            displayName,
            isVerified: true,
            accountType: null,
            verifiedPhone: verifiedPhone,
            telegramUsername: telegramUsername,
          );
        },
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ===================== FINALIZE =====================
  Future<void> _finalizeLogin(
    String name, {
    String? email,
    String? photoUrl,
    bool isVerified = false,
    String? accountType,
    String verifiedPhone = '',
    String telegramUsername = '',
  }) async {
    // 1. Сохраняем в Firebase Firestore
    final bool finalVerified;
    try {
      finalVerified = await UserService.syncUserAfterLogin(
        name: name,
        email: email,
        photoUrl: photoUrl,
        phone: verifiedPhone.isNotEmpty ? verifiedPhone : null,
        isVerified: isVerified,
        accountType: accountType,
        language: _selectedLang,
        isLanguageManuallyChanged: _languageManuallyChanged,
      );
    } catch (e) {
      // Раньше эта ошибка проглатывалась внутри syncUserAfterLogin, и вход
      // тихо продолжался без документа профиля в Firestore. Теперь явно
      // останавливаем вход здесь — пользователь уже залогинен в Firebase
      // Auth, но НЕ пускаем его дальше на главный экран с битым профилем.
      debugPrint('_finalizeLogin: profile sync failed: $e');
      if (mounted) _showError(_t('profile_sync_failed'));
      return;
    }

    // Номер, подтверждённый контактом в Телеграме, помечаем как верифицированный
    // и кладём в private/contact. Без этого аккаунт, созданный входом через
    // Телеграм, оставался вообще без телефона — позвонить и написать по нему
    // было нельзя, и админ не видел, с кем связываться.
    if (verifiedPhone.isNotEmpty) {
      await UserService.markPhoneVerifiedViaTelegram(
        phone: verifiedPhone,
        telegramUsername: telegramUsername,
      );
      await StorageService.setString('user_phone', verifiedPhone);
    }

    // 2. Локальное сохранение
    StorageService.saveProfile(name, photoUrl, false, accountType ?? 'Личный', isVerified: finalVerified);
    if (email != null) StorageService.setString('user_email', email);
    StorageService.setBool('taxi_logged_in', true);
    
    if (mounted) {
      try {
        final config = Provider.of<AppConfigProvider>(context, listen: false);
        await config.forceReload();
      } catch (e) {
        debugPrint('AppConfigProvider forceReload error: $e');
      }
      Provider.of<TaxiProvider>(context, listen: false).setLoginStatus(true);
      Provider.of<TaxiProvider>(context, listen: false).loadPreferences();
      // Пришли из AuthGateBottomSheet поверх чужого экрана (товар/чат/
      // жалоба и т.п.) — возвращаем туда же, а не на главную, чтобы не
      // терять место, откуда пользователь начинал. Саму попытку действия
      // (офер/избранное) он повторяет сам одним лишним тапом — экран, на
      // который он вернулся, сам перепроверяет статус входа при следующем
      // нажатии той же кнопки.
      if (widget.returnToCallerOnSuccess && Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => IQMarketHome()));
      }
    }
  }

  // ===================== BUILD =====================
  // ===================== BUILD =====================
  Widget _buildChoiceScreen() {
    return Column(
      key: const ValueKey('choiceScreen'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 20),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/logo.png',
                width: 90,
                height: 90,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 10),
              Text(
                'MARKET',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF007AFF),
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 35),
        Text(
          _t('welcome'),
          style: GoogleFonts.inter(
            fontSize: 32,
            fontWeight: FontWeight.w900,
            color: const Color(0xFF1A1D1E),
            letterSpacing: -0.5,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          _t('login_in_seconds'),
          style: GoogleFonts.inter(
            fontSize: 16,
            color: Colors.black54,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 40),

        AuthSocialLongButton(
          label: _t('authTelegram'),
          icon: const Icon(Icons.telegram_rounded, color: Colors.white, size: 30),
          onTap: _handleTelegramLogin,
          color: const Color(0xFF0088CC),
          textColor: Colors.white,
        ),

        AuthSocialLongButton(
          label: _t('authGoogle'),
          icon: Image.network(
            'https://img.icons8.com/color/96/google-logo.png',
            width: 26,
            height: 26,
            errorBuilder: (context, error, stackTrace) => const Icon(Icons.g_mobiledata_rounded, color: Color(0xFF4285F4), size: 26),
          ),
          onTap: _handleGoogleSignIn,
        ),

        if (Platform.isIOS)
          AuthSocialLongButton(
            label: _t('authApple'),
            icon: const Icon(Icons.apple, color: Colors.white, size: 28),
            onTap: _handleAppleSignIn,
            isDark: true,
          ),

        AuthSocialLongButton(
          label: _t('authEmail'),
          icon: const Icon(Icons.mail_outline_rounded, color: Color(0xFF4A80F0), size: 26),
          onTap: () {
            setState(() {
              _showEmailForm = true;
              _isLogin = true;
            });
          },
        ),

        const SizedBox(height: 25),
        Row(
          children: [
            Expanded(child: Divider(color: Colors.grey[200], thickness: 1.5)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _t('or'),
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Expanded(child: Divider(color: Colors.grey[200], thickness: 1.5)),
          ],
        ),
        const SizedBox(height: 25),

        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _t('no_acc'),
              style: GoogleFonts.inter(
                color: Colors.black54,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            GestureDetector(
              onTap: () {
                setState(() {
                  _showEmailForm = true;
                  _isLogin = false;
                });
              },
              child: Text(
                _t('reg_tab'),
                style: GoogleFonts.inter(
                  color: const Color(0xFF4A80F0),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text.rich(
            TextSpan(
              text: 'Входя в приложение, вы соглашаетесь с ',
              style: GoogleFonts.inter(fontSize: 11.5, color: Colors.black45, height: 1.3),
              children: [
                WidgetSpan(
                  child: GestureDetector(
                    onTap: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => LegalInfoScreen(lang: widget.lang)));
                    },
                    child: Text(
                      'Правилами пользования (EULA) и Политикой конфиденциальности',
                      style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF4A80F0), fontWeight: FontWeight.bold, decoration: TextDecoration.underline),
                    ),
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildEmailForm() {
    return EmailAuthForm(
      isLogin: _isLogin,
      lang: _selectedLang,
      nameController: _nameController,
      emailController: _emailController,
      passwordController: _passwordController,
      confirmPasswordController: _confirmPasswordController,
      onToggleMode: (s) => setState(() => _isLogin = s),
      onForgotPassword: _onForgotPassword,
      onLogin: _handleLogin,
      onRegister: _handleRegister,
      onBackToChoice: () => setState(() => _showEmailForm = false),
      onOpenLegal: () => _showLegalText(_t('tos_title')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_showEmailForm,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        setState(() => _showEmailForm = false);
      },
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFEFF6FF), Color(0xFFF8F9FB)],
          ),
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            automaticallyImplyLeading: false,
            leading: _showEmailForm
                ? IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black87),
                    onPressed: () => setState(() => _showEmailForm = false),
                  )
                : (Navigator.canPop(context)
                    ? IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black87),
                        onPressed: () => Navigator.of(context).pop(),
                      )
                    : null),
            actions: null,
          ),
          body: Stack(
            children: [
              SafeArea(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: _showEmailForm ? _buildEmailForm() : _buildChoiceScreen(),
                  ),
                ),
              ),
              if (_isLoading)
                Container(
                  color: Colors.black.withValues(alpha: 0.3),
                  child: const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF4A80F0),
                      strokeWidth: 3,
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