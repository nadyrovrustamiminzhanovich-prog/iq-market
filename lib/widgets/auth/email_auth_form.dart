import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/translations/login_strings.dart';
import 'package:iqmarket/widgets/auth/auth_components.dart';

class EmailAuthForm extends StatefulWidget {
  final bool isLogin;
  final String lang;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final ValueChanged<bool> onToggleMode;
  final VoidCallback onForgotPassword;
  final VoidCallback onLogin;
  final VoidCallback onRegister;
  final VoidCallback onBackToChoice;
  final VoidCallback onOpenLegal;

  const EmailAuthForm({
    super.key,
    required this.isLogin,
    required this.lang,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.onToggleMode,
    required this.onForgotPassword,
    required this.onLogin,
    required this.onRegister,
    required this.onBackToChoice,
    required this.onOpenLegal,
  });

  @override
  State<EmailAuthForm> createState() => _EmailAuthFormState();
}

class _EmailAuthFormState extends State<EmailAuthForm> {
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  late final TapGestureRecognizer _tosRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _tosRecognizer = TapGestureRecognizer()..onTap = widget.onOpenLegal;
    _privacyRecognizer = TapGestureRecognizer()..onTap = widget.onOpenLegal;
  }

  @override
  void dispose() {
    _tosRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  String _t(String key) {
    return loginStrings[key]?[widget.lang] ?? loginStrings[key]?['Русский'] ?? key;
  }

  Widget _label(String t) => Text(
        t,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 14,
          color: Color(0xFF1A1D1E),
        ),
      );

  Widget _buildToggle() => Container(
        height: 58,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOutBack,
              alignment: widget.isLogin ? Alignment.centerLeft : Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF4A80F0),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF4A80F0).withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Row(
              children: [
                _togItem(_t('login_tab'), true),
                _togItem(_t('reg_tab'), false),
              ],
            ),
          ],
        ),
      );

  Widget _togItem(String t, bool s) => Expanded(
        child: GestureDetector(
          onTap: () => widget.onToggleMode(s),
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: Text(
              t,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: widget.isLogin == s ? Colors.white : Colors.black54,
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('emailForm'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Text(
          widget.isLogin ? _t('welcome') : _t('reg_tab'),
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w900,
            color: Color(0xFF1A1D1E),
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            widget.isLogin ? _t('sub_login') : _t('sub_reg'),
            key: ValueKey(widget.isLogin),
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(
              fontSize: 16,
              color: Colors.black54,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 35),
        _buildToggle(),
        const SizedBox(height: 35),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 300),
          crossFadeState: widget.isLogin ? CrossFadeState.showFirst : CrossFadeState.showSecond,
          firstChild: const SizedBox.shrink(),
          secondChild: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label(_t('name_label')),
                const SizedBox(height: 8),
                AuthField(hint: _t('name_hint'), icon: Icons.person_outline_rounded, controller: widget.nameController),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
        _label(_t('email_label')),
        const SizedBox(height: 8),
        AuthField(hint: _t('email_hint'), icon: Icons.email_outlined, controller: widget.emailController, keyboardType: TextInputType.emailAddress),
        const SizedBox(height: 20),
        _label(_t('pwd_label')),
        const SizedBox(height: 8),
        AuthField(
          hint: _t('pwd_hint'),
          icon: Icons.lock_outline_rounded,
          controller: widget.passwordController,
          isPassword: true,
          showToggle: true,
          isVisible: _showPassword,
          onToggle: () => setState(() => _showPassword = !_showPassword),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 300),
          crossFadeState: widget.isLogin ? CrossFadeState.showFirst : CrossFadeState.showSecond,
          firstChild: const SizedBox.shrink(),
          secondChild: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                _label(_t('confirm_label')),
                const SizedBox(height: 8),
                AuthField(
                  hint: _t('confirm_hint'),
                  icon: Icons.lock_outline_rounded,
                  controller: widget.confirmPasswordController,
                  isPassword: true,
                  showToggle: true,
                  isVisible: _showConfirmPassword,
                  onToggle: () => setState(() => _showConfirmPassword = !_showConfirmPassword),
                ),
              ],
            ),
          ),
        ),
        if (widget.isLogin)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: widget.onForgotPassword,
              child: Text(
                _t('forgot_pwd'),
                style: const TextStyle(
                  color: Color(0xFF4A80F0),
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        const SizedBox(height: 25),
        AuthMainButton(
          label: widget.isLogin ? _t('login_btn') : _t('reg_btn'),
          onPressed: widget.isLogin ? widget.onLogin : widget.onRegister,
        ),
        if (!widget.isLogin)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Text.rich(
              TextSpan(
                text: _t('tos_text'),
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
                children: [
                  TextSpan(
                    text: _t('tos_link'),
                    style: const TextStyle(color: Color(0xFF4A80F0), fontWeight: FontWeight.w600),
                    recognizer: _tosRecognizer,
                  ),
                  TextSpan(text: _t('tos_and')),
                  TextSpan(
                    text: _t('privacy_link'),
                    style: const TextStyle(color: Color(0xFF4A80F0), fontWeight: FontWeight.w600),
                    recognizer: _privacyRecognizer,
                  ),
                  TextSpan(text: _t('tos_suffix')),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(height: 25),
        Center(
          child: TextButton.icon(
            onPressed: widget.onBackToChoice,
            icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF4A80F0)),
            label: Text(
              _t('other_methods'),
              style: GoogleFonts.inter(
                color: const Color(0xFF4A80F0),
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
        const SizedBox(height: 30),
      ],
    );
  }
}
