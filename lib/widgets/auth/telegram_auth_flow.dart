import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:iqmarket/services/auth_service.dart';
import 'package:iqmarket/services/telegram_bot_service.dart';
import 'package:iqmarket/translations/login_strings.dart';

class TelegramAuthFlow {
  static Future<void> start({
    required BuildContext context,
    required String lang,
    required Future<void> Function({
      required String displayName,
      required String verifiedPhone,
      required String telegramUsername,
    }) onFinalize,
  }) async {
    String t(String key) {
      return loginStrings[key]?[lang] ?? loginStrings[key]?['Русский'] ?? key;
    }

    String? tgSessionToken;
    String? tgBotUrl;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? tgSessionSub;
    Timer? tgCountdownTimer;
    bool tgHasNavigated = false;
    int tgCountdown = 4;
    StateSetter? tgSheetStateSetter;

    void showError(String msg) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }

    Future<void> openTelegramBot() async {
      if (tgBotUrl == null) return;
      try {
        final uri = Uri.parse(tgBotUrl);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else {
          showError(t('errTelegramNotInstalled'));
        }
      } catch (e) {
        showError(t('errTelegramNotInstalled'));
      }
    }

    void showOtpDialog(String chatId, String? customToken) {
      final otpCtrl = TextEditingController();
      bool isError = false;
      bool isDialogLoading = false;
      String? dialogErrorMsg;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, ss) {
            Future<void> onConfirm() async {
              if (isDialogLoading) return;
              final code = otpCtrl.text.trim();
              if (code.length < 6) return;

              ss(() {
                isDialogLoading = true;
                isError = false;
                dialogErrorMsg = null;
              });

              try {
                final tgResult = await AuthService.verifyOtpAndSignIn(
                  tgSessionToken!,
                  code,
                ).timeout(const Duration(seconds: 15));

                if (Navigator.of(ctx, rootNavigator: true).canPop()) {
                  Navigator.of(ctx, rootNavigator: true).pop();
                }

                await onFinalize(
                  displayName: tgResult.credential.user?.displayName ?? 'Telegram User',
                  verifiedPhone: tgResult.verifiedPhone,
                  telegramUsername: tgResult.telegramUsername,
                );
              } on TimeoutException {
                if (ctx.mounted) {
                  ss(() {
                    isDialogLoading = false;
                    dialogErrorMsg = t('err_timeout');
                  });
                }
              } catch (e) {
                debugPrint('[OTP_DIALOG] Verification error: $e');
                if (ctx.mounted) {
                  final String rawErr = e.toString().replaceAll('Exception:', '').trim();
                  final bool isWrongCode = rawErr.contains('Неверный') ||
                      rawErr.contains('permission-denied') ||
                      rawErr.contains('invalid-argument');
                  final bool isRateLimited = rawErr.contains('resource-exhausted');

                  if (isRateLimited) {
                    if (Navigator.of(ctx, rootNavigator: true).canPop()) {
                      Navigator.of(ctx, rootNavigator: true).pop();
                    }
                    tgSessionToken = null;
                    showError(t('tg_otp_rate_limited'));
                    return;
                  }

                  ss(() {
                    isDialogLoading = false;
                    if (isWrongCode) {
                      isError = true;
                      dialogErrorMsg = t('err_invalid_otp_retry');
                      otpCtrl.clear();
                    } else {
                      dialogErrorMsg = '${t('err_general')}$rawErr';
                    }
                  });
                }
              }
            }

            return PopScope(
              canPop: !isDialogLoading,
              child: Dialog(
                backgroundColor: Colors.transparent,
                insetPadding: const EdgeInsets.symmetric(horizontal: 24),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          )
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE5F5FF),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.telegram_rounded, color: Color(0xFF0088CC), size: 26),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  t('tg_otp_title'),
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 19,
                                    color: const Color(0xFF1A1D1E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Text(
                            t('tg_otp_desc'),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              color: Colors.black54,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.timer_outlined, color: Colors.green, size: 14),
                                const SizedBox(width: 6),
                                Text(
                                  t('otp_valid_5m'),
                                  style: GoogleFonts.inter(
                                    color: Colors.green.shade800,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          AbsorbPointer(
                            absorbing: isDialogLoading,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Opacity(
                                  opacity: 0.0,
                                  child: TextField(
                                    controller: otpCtrl,
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    autofocus: true,
                                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                    onChanged: (val) {
                                      ss(() {
                                        isError = false;
                                        dialogErrorMsg = null;
                                      });
                                      if (val.length == 6 && !isDialogLoading) {
                                        onConfirm();
                                      }
                                    },
                                    decoration: const InputDecoration(counterText: ''),
                                  ),
                                ),
                                IgnorePointer(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: List.generate(6, (i) {
                                      final char = otpCtrl.text.length > i ? otpCtrl.text[i] : '';
                                      final focused = otpCtrl.text.length == i ||
                                          (otpCtrl.text.length == 6 && i == 5);
                                      return AnimatedContainer(
                                        duration: const Duration(milliseconds: 120),
                                        width: 38,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          color: isDialogLoading
                                              ? const Color(0xFFF0F4F8)
                                              : (focused ? Colors.white : const Color(0xFFF6F8FA)),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: isError
                                                ? Colors.redAccent
                                                : (focused
                                                    ? const Color(0xFF0088CC)
                                                    : const Color(0xFFE6E8EB)),
                                            width: focused ? 2.2 : 1.0,
                                          ),
                                          boxShadow: focused
                                              ? [
                                                  BoxShadow(
                                                    color: const Color(0xFF0088CC).withValues(alpha: 0.15),
                                                    blurRadius: 6,
                                                    offset: const Offset(0, 2),
                                                  )
                                                ]
                                              : null,
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          char,
                                          style: GoogleFonts.inter(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w900,
                                            color: isDialogLoading
                                                ? const Color(0xFF1A1D1E).withValues(alpha: 0.5)
                                                : const Color(0xFF1A1D1E),
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 200),
                            child: isError
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Text(
                                      dialogErrorMsg ?? t('err_invalid_otp_retry'),
                                      style: GoogleFonts.inter(
                                        color: Colors.redAccent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  )
                                : (dialogErrorMsg != null
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: Text(
                                          dialogErrorMsg!,
                                          style: GoogleFonts.inter(
                                            color: Colors.redAccent,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      )
                                    : const SizedBox.shrink()),
                          ),
                          const SizedBox(height: 28),
                          Row(
                            children: [
                              Expanded(
                                child: TextButton(
                                  onPressed: isDialogLoading
                                      ? null
                                      : () {
                                          if (Navigator.of(ctx, rootNavigator: true).canPop()) {
                                            Navigator.of(ctx, rootNavigator: true).pop();
                                          }
                                        },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: Text(
                                    t('cancel'),
                                    style: GoogleFonts.inter(
                                      color: isDialogLoading
                                          ? Colors.grey.shade300
                                          : Colors.grey[600],
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: (otpCtrl.text.length < 6 || isDialogLoading)
                                      ? null
                                      : onConfirm,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF0088CC),
                                    disabledBackgroundColor:
                                        const Color(0xFF0088CC).withValues(alpha: 0.45),
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16)),
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    elevation: 0,
                                  ),
                                  child: isDialogLoading
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          dialogErrorMsg != null
                                              ? t('retry')
                                              : t('confirm'),
                                          style: GoogleFonts.inter(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    Future<void> checkTelegramSessionManually({bool isAutoCheck = false}) async {
      if (tgSessionToken == null) return;
      if (tgHasNavigated) return;

      if (!isAutoCheck) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('checking_auth')),
            duration: const Duration(seconds: 1),
          ),
        );
      }

      try {
        final snap = await FirebaseFirestore.instance
            .collection('tg_auth_sessions')
            .doc(tgSessionToken)
            .get()
            .timeout(const Duration(seconds: 10));

        if (tgHasNavigated) return;
        if (!snap.exists) {
          tgHasNavigated = true;
          tgSessionSub?.cancel();
          tgCountdownTimer?.cancel();
          if (Navigator.canPop(context)) Navigator.pop(context);
          showError(t('tg_session_expired'));
          tgSessionToken = null;
          return;
        }
        final data = snap.data();
        if (data == null) return;

        final String? chatId = data['chat_id'];
        final String? otp = data['otp'];
        final String? customToken = data['customToken'];

        if (chatId != null && otp != null && otp.isNotEmpty) {
          tgHasNavigated = true;
          tgSessionSub?.cancel();
          tgCountdownTimer?.cancel();

          if (Navigator.canPop(context)) Navigator.pop(context);

          showOtpDialog(chatId, customToken);
        } else {
          if (!isAutoCheck) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(t('bot_no_contact')),
                duration: const Duration(seconds: 3),
                backgroundColor: Colors.orangeAccent,
              ),
            );
          }
        }
      } on TimeoutException {
        if (!isAutoCheck) {
          showError(t('err_timeout'));
        }
      } catch (e) {
        if (!isAutoCheck) {
          showError(t('err_check_failed'));
        }
      }
    }

    Widget tgStep(String num, IconData icon, String title, String sub) {
      return Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(color: Color(0xFF0088CC), shape: BoxShape.circle),
            child: Center(child: Text(num, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15))),
          ),
          const SizedBox(width: 14),
          Icon(icon, color: const Color(0xFF0088CC), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF1A1D1E))),
                Text(sub, style: const TextStyle(color: Colors.black45, fontSize: 11)),
              ],
            ),
          ),
        ],
      );
    }

    try {
      final token = await AuthService.startTelegramSession().timeout(const Duration(seconds: 25));
      tgSessionToken = token;
      tgBotUrl = TelegramBotService.buildBotUrl(token);

      tgHasNavigated = false;

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          if (tgCountdownTimer == null || !tgCountdownTimer!.isActive) {
            tgCountdown = 4;
            tgCountdownTimer?.cancel();
            tgCountdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
              if (tgCountdown <= 0) {
                timer.cancel();
                openTelegramBot();
                return;
              }
              if (tgSheetStateSetter != null) {
                tgSheetStateSetter!(() {
                  tgCountdown--;
                });
              } else {
                tgCountdown--;
              }
            });
          }

          return StatefulBuilder(
            builder: (ctx, ss) {
              tgSheetStateSetter = ss;
              return Container(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(10))),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const RadialGradient(
                          colors: [Color(0xFFD6EEFF), Color(0xFFEBF5FF)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: const Color(0xFF0088CC).withValues(alpha: 0.18), blurRadius: 24, spreadRadius: 4),
                        ],
                      ),
                      child: const Icon(Icons.telegram_rounded, color: Color(0xFF0088CC), size: 52),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      t('tg_verification'),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1A1D1E)),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t('tg_verification_desc'),
                      style: const TextStyle(color: Colors.black45, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    tgStep('1', Icons.open_in_new_rounded, t('tg_step_1_title'), t('tg_step_1_desc')),
                    const SizedBox(height: 14),
                    tgStep('2', Icons.play_circle_outline_rounded, t('tg_step_2_title'), t('tg_step_2_desc')),
                    const SizedBox(height: 14),
                    tgStep('3', Icons.contact_phone_rounded, t('tg_step_3_title'), t('tg_step_3_desc')),
                    const SizedBox(height: 14),
                    tgStep('4', Icons.keyboard_rounded, t('tg_step_4_title'), t('tg_step_4_desc')),
                    const SizedBox(height: 28),
                    Builder(
                      builder: (context) {
                        final remaining = tgCountdown;
                        return Column(
                          children: [
                            if (remaining > 0)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0088CC).withValues(alpha: 0.07),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: const Color(0xFF0088CC).withValues(alpha: 0.15)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.timer_outlined, color: Color(0xFF0088CC), size: 20),
                                    const SizedBox(width: 10),
                                    Text(
                                      t('opening_tg_in').replaceAll('{sec}', remaining.toString()),
                                      style: const TextStyle(color: Color(0xFF0088CC), fontWeight: FontWeight.w700, fontSize: 14),
                                    ),
                                  ],
                                ),
                              )
                            else
                              GestureDetector(
                                onTap: openTelegramBot,
                                child: Container(
                                  width: double.infinity,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0088CC),
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: [BoxShadow(color: const Color(0xFF0088CC).withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6))],
                                  ),
                                  child: Center(
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.telegram_rounded, color: Colors.white, size: 22),
                                        const SizedBox(width: 10),
                                        Text(t('open_tg_btn'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 12),
                            GestureDetector(
                              onTap: openTelegramBot,
                              child: Text(
                                t('open_manually'),
                                style: const TextStyle(color: Color(0xFF0088CC), fontWeight: FontWeight.w700, fontSize: 13, decoration: TextDecoration.underline),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(color: const Color(0xFF0088CC).withValues(alpha: 0.5), strokeWidth: 2),
                        ),
                        const SizedBox(width: 10),
                        Text(t('waiting_confirm'), style: const TextStyle(color: Colors.black38, fontSize: 12)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () => checkTelegramSessionManually(),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(t('shared_contact_btn'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0088CC).withValues(alpha: 0.1),
                        foregroundColor: const Color(0xFF0088CC),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () {
                        tgSessionSub?.cancel();
                        tgCountdownTimer?.cancel();
                        tgSheetStateSetter = null;
                        Navigator.pop(ctx);
                      },
                      child: Text(t('cancel'), style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );

      tgSessionSub = AuthService.watchTelegramSession(token).listen((snap) {
        if (!tgHasNavigated && !snap.exists) {
          tgHasNavigated = true;
          tgSessionSub?.cancel();
          tgCountdownTimer?.cancel();
          if (Navigator.canPop(context)) Navigator.pop(context);
          showError(t('tg_session_expired'));
          tgSessionToken = null;
          return;
        }
        if (!snap.exists) return;
        final data = snap.data();
        if (data == null) return;

        final String? chatId = data['chat_id'];
        final String? otp = data['otp'];
        final String? customToken = data['customToken'];

        if (chatId != null && otp != null && otp.isNotEmpty && !tgHasNavigated) {
          tgHasNavigated = true;
          tgSessionSub?.cancel();
          tgCountdownTimer?.cancel();

          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          }

          showOtpDialog(chatId, customToken);
        }
      }, onError: (err) {
        debugPrint('watchTelegramSession error: $err');
        showError(t('errAuthSession').replaceAll('{error}', err.toString()));
      });
    } on TimeoutException {
      showError(t('err_timeout'));
    } catch (e) {
      debugPrint('Telegram Login Error: $e');
      showError(t('tg_err_general'));
    }
  }
}
