import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/services/auth_service.dart';
import 'package:iqmarket/translations/profile_strings.dart';
import 'package:iqmarket/theme/app_colors.dart';

class ProfileSecuritySheet {
  static void show({
    required BuildContext context,
    required String lang,
    required bool isDark,
  }) {
    final surfaceColor = AppColors.surface(isDark);
    final txtColor = AppColors.text(isDark);
    final subtxtColor = AppColors.subtext(isDark);
    final primaryColor = AppColors.primary;

    String t(String key) {
      return profileStrings[key]?[lang] ?? profileStrings[key]?['Русский'] ?? key;
    }

    void showLocalError(String msg) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
      );
    }

    final currentPasswordController = TextEditingController();
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();
    bool isLoading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: subtxtColor.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 25),
                const Icon(Icons.shield_outlined, color: AppColors.primary, size: 54),
                const SizedBox(height: 20),
                Text(
                  t('change_password'),
                  style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w900, color: txtColor),
                ),
                const SizedBox(height: 10),
                Text(
                  t('enter_new_password_desc'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: subtxtColor, fontSize: 13),
                ),
                const SizedBox(height: 25),
                _buildField(t('current_password'), currentPasswordController, true, txtColor, subtxtColor),
                const SizedBox(height: 15),
                _buildField(t('new_password'), passwordController, true, txtColor, subtxtColor),
                const SizedBox(height: 15),
                _buildField(t('confirm_password'), confirmController, true, txtColor, subtxtColor),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : () async {
                      if (currentPasswordController.text.isEmpty) {
                        showLocalError(t('current_password_required'));
                        return;
                      }
                      if (passwordController.text.length < 6) {
                        showLocalError(t('min_6_chars'));
                        return;
                      }
                      if (passwordController.text != confirmController.text) {
                        showLocalError(t('passwords_dont_match'));
                        return;
                      }
                      if (passwordController.text == currentPasswordController.text) {
                        showLocalError(t('same_as_current_password'));
                        return;
                      }

                      setModalState(() => isLoading = true);
                      try {
                        await AuthService.reauthenticateWithPassword(currentPasswordController.text);
                        await AuthService.updatePassword(passwordController.text);
                        if (context.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(t('password_changed_success')),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      } on FirebaseAuthException catch (e) {
                        switch (e.code) {
                          case 'wrong-password':
                          case 'invalid-credential':
                            showLocalError(t('wrong_current_password'));
                            break;
                          case 'too-many-requests':
                            showLocalError(t('too_many_requests_pwd'));
                            break;
                          case 'network-request-failed':
                            showLocalError(t('network_error_pwd'));
                            break;
                          case 'weak-password':
                            showLocalError(t('min_6_chars'));
                            break;
                          default:
                            showLocalError('${t('error')}: ${e.message ?? e.code}');
                        }
                      } catch (e) {
                        showLocalError('${t('error')}: $e');
                      } finally {
                        setModalState(() => isLoading = false);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : Text(
                            t('updatePasswordBtn'),
                            style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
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
      currentPasswordController.dispose();
      passwordController.dispose();
      confirmController.dispose();
    });
  }

  static Widget _buildField(
    String label,
    TextEditingController controller,
    bool isPassword,
    Color txtColor,
    Color subtxtColor,
  ) {
    return TextField(
      controller: controller,
      obscureText: isPassword,
      style: TextStyle(color: txtColor, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: subtxtColor, fontSize: 14),
        filled: true,
        fillColor: subtxtColor.withValues(alpha: 0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
