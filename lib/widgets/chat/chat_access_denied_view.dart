import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/services/translation_service.dart';

class ChatAccessDeniedView extends StatelessWidget {
  final bool isWrongAccount;
  final String lang;

  const ChatAccessDeniedView({
    super.key,
    required this.isWrongAccount,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Text(TranslationService.t('chat', lang)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black87),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isWrongAccount ? Icons.manage_accounts_outlined : Icons.lock_outline_rounded,
                size: 64,
                color: isWrongAccount ? const Color(0xFF2864E8) : Colors.redAccent,
              ),
              const SizedBox(height: 16),
              Text(
                isWrongAccount
                    ? TranslationService.t('chatUnavailableWrongAccountTitle', lang)
                    : TranslationService.t('chatUnavailableTitle', lang),
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isWrongAccount ? const Color(0xFF2864E8) : Colors.redAccent,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isWrongAccount
                    ? TranslationService.t('chatUnavailableWrongAccountDesc', lang)
                    : TranslationService.t('chatUnavailableDesc', lang),
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 14, color: Colors.grey[600]),
              ),
              if (isWrongAccount) ...[
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: Text(TranslationService.t('chatUnavailableBackBtn', lang)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2864E8),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
