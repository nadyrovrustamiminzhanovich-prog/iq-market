import 'package:flutter/material.dart';
import 'package:iqmarket/translations/login_strings.dart';
import 'package:iqmarket/widgets/auth/auth_components.dart';

class ForgotPasswordSheet {
  static void show({
    required BuildContext context,
    required String initialEmail,
    required String lang,
    required Future<void> Function(String email) onResetPassword,
  }) {
    final resetEmailC = TextEditingController(text: initialEmail);
    bool isLoading = false;

    String t(String key) {
      return loginStrings[key]?[lang] ?? loginStrings[key]?['Русский'] ?? key;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 25),
                const Icon(Icons.lock_reset_rounded, color: Color(0xFF4A80F0), size: 54),
                const SizedBox(height: 20),
                Text(
                  t('forgot_title'),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                Text(
                  t('forgot_desc'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black54, fontSize: 13, height: 1.5),
                ),
                const SizedBox(height: 25),
                AuthField(
                  hint: t('email_hint'),
                  icon: Icons.email_outlined,
                  controller: resetEmailC,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 25),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: isLoading
                        ? null
                        : () async {
                            final email = resetEmailC.text.trim();
                            if (email.contains('@')) {
                              setModalState(() => isLoading = true);
                              try {
                                Navigator.pop(ctx);
                                await onResetPassword(email);
                              } finally {
                                setModalState(() => isLoading = false);
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4A80F0),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : Text(
                            t('forgot_send'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 15),
              ],
            ),
          ),
        ),
      ),
    ).then((_) {
      resetEmailC.dispose();
    });
  }
}
