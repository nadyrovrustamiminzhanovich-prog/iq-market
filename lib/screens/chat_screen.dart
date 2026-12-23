import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';
import 'package:iqmarket/models/ad_model.dart';
import 'package:iqmarket/models/message_model.dart';
import 'package:iqmarket/providers/app_config_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iqmarket/services/translation_service.dart';

import 'package:iqmarket/constants/voice_limits_config.dart';
import 'package:iqmarket/constants/chat_limits_config.dart';
import 'package:iqmarket/services/chat_service.dart';
import 'package:iqmarket/services/user_service.dart';
import 'package:iqmarket/services/ad_service.dart';
import 'package:iqmarket/services/storage_service.dart';
import 'package:iqmarket/screens/seller_profile_screen.dart';
import 'package:iqmarket/widgets/phone_required_bottom_sheet.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:iqmarket/services/analytics_service.dart';

import 'package:iqmarket/widgets/secure_image_viewer.dart';
import 'package:iqmarket/services/chat_audio_service.dart';
import 'package:iqmarket/services/chat_upload_manager.dart';
import 'package:iqmarket/widgets/chat/chat_message_list.dart';

import '../widgets/chat/chat_background_painter.dart';
import '../widgets/chat/chat_headers.dart';
import '../widgets/chat/chat_input.dart';
import '../widgets/chat/chat_context_menu.dart';
import '../widgets/chat/chat_empty_state.dart';
import 'package:iqmarket/widgets/chat/chat_access_denied_view.dart';
import 'package:iqmarket/widgets/chat/chat_offer_actions.dart';
import 'package:iqmarket/widgets/chat/chat_media_picker.dart';
import 'package:iqmarket/widgets/chat/chat_voice_recorder_controller.dart';
import 'package:iqmarket/services/chat_security_validator.dart';

class ChatScreen extends StatefulWidget {
  final AdModel ad;
  final String? chatId;
  final AudioRecorder? recorder;
  final FirebaseFirestore? firestore;
  const ChatScreen({super.key, required this.ad, this.chatId, this.recorder, this.firestore});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _msgFocusNode = FocusNode();
  
  // "Идёт набор" — только для presence-индикатора "печатает..." у собеседника,
  // сбрасывается таймером через 2.5с паузы (см. _updateMyTyping). Кнопка
  // отправить/микрофон раньше была завязана на ЭТОТ флаг напрямую — из-за
  // таймера она откатывалась на микрофон через 2.5с паузы в наборе текста,
  // даже если текст в поле остался. Кнопка теперь смотрит на _hasText.
  bool _isTyping = false;
  // Отражает реальное содержимое _msgController (см. _onMessageTextChanged) —
  // единственный источник истины для кнопки отправить/микрофон в ChatInput.
  bool _hasText = false;
  Timer? _typingTimer;
  
  late final AudioRecorder _recorder;
  late final ChatVoiceRecorderController _recorderController;
  late final AudioPlayer _audioPlayer;
  
  String? _currentPlayingId;
  Duration _currentPos = Duration.zero;
  Duration _currentDur = Duration.zero;
  String _currentUserName = 'Пользователь';
  String? _sellerAvatarUrl;
  String? _otherUserPhone;

  String get _otherUserId {
    final uid = UserService.currentUid;
    if (uid == null) return widget.ad.userId;
    
    final explicitChatId = widget.chatId;
    if (explicitChatId != null && explicitChatId.isNotEmpty) {
      // Срез по префиксу/суффиксу вместо split('_'): telegram_<id> содержит '_'.
      final prefix = '${uid}_';
      if (explicitChatId.startsWith(prefix) && explicitChatId.length > prefix.length) {
        return explicitChatId.substring(prefix.length);
      }
      final suffix = '_$uid';
      if (explicitChatId.endsWith(suffix) && explicitChatId.length > suffix.length) {
        return explicitChatId.substring(0, explicitChatId.length - suffix.length);
      }
    }
    return widget.ad.userId;
  }

  late Stream<List<MessageModel>> _messagesStream;
  final Map<String, UploadTask> _activeUploads = {};
  final Map<String, String> _localAudioPaths = {};
  final Map<String, String> _localImagePaths = {};
  bool _showEmoji = false;
  DateTime? _lastTypingSentTime;
  // Раньше markAsRead вызывался на КАЖДОЙ перерисовке StreamBuilder, пока
  // оставалось хоть одно непрочитанное сообщение — лишний запрос+запись в
  // Firestore на каждый ре-снапшот (в т.ч. двойной fire локальный кэш+сервер).
  // Теперь вызываем повторно только если набор непрочитанных id реально
  // изменился с прошлого раза.
  Set<String> _lastMarkAsReadUnreadIds = {};
  // 🔒 AudioPlayer stream subscriptions — хранятся явно для отмены в dispose()
  StreamSubscription? _audioPositionSub;
  StreamSubscription? _audioDurationSub;
  StreamSubscription? _audioCompleteSub;

  bool _isChatValidating = false;
  bool _isAccessDenied = false;
  // true  → чат СУЩЕСТВУЕТ, но uid не в participants (или permission-denied при чтении).
  // false → чат реально удалён / другая ошибка — показываем старый текст «Чат недоступен».
  bool _isWrongAccount = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cleanupOrphanedVoiceTempFiles();
    // Слушаем контроллер напрямую, а не только TextField.onChanged — так
    // _hasText остаётся верным и при программных изменениях текста (вставка
    // эмодзи, автоподстановка текста торга через onWriteOffer, _msgController.clear()
    // при отправке), а не только при наборе с клавиатуры.
    _msgController.addListener(_onMessageTextChanged);
    _recorder = widget.recorder ?? AudioRecorder();
    _recorderController = ChatVoiceRecorderController(recorder: _recorder);
    _audioPlayer = AudioPlayer();
    _audioPlayer.setReleaseMode(ReleaseMode.release);
    _audioPlayer.setAudioContext(AudioContext(
      android: AudioContextAndroid(
        isSpeakerphoneOn: true,
        stayAwake: false,
        contentType: AndroidContentType.music,
        usageType: AndroidUsageType.media,
        audioFocus: AndroidAudioFocus.gain,
      ),
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.playback,
        options: {},
      ),
    ));
    
    final otherId = _otherUserId;
    final explicitChatId = widget.chatId;

    _audioPositionSub = _audioPlayer.onPositionChanged.listen((p) {
      if (mounted) setState(() => _currentPos = p);
    });
    _audioDurationSub = _audioPlayer.onDurationChanged.listen((d) {
      if (mounted) setState(() => _currentDur = d);
    });
    _audioCompleteSub = _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _currentPlayingId = null);
    });
    
    if (widget.recorder == null) {
      _isChatValidating = true;
      _validateChatId(explicitChatId != null && explicitChatId.isNotEmpty
          ? explicitChatId
          : ChatService.getChatId(otherId));
      _loadUserNames();
    } else {
      _isChatValidating = false;
      _isAccessDenied = false;
      _messagesStream = const Stream.empty();
    }
  }

  StreamSubscription<DocumentSnapshot>? _otherUserSub;

  void _loadUserNames() async {
    final me = await UserService.getUserById(UserService.currentUid ?? '');
    if (me != null && mounted) setState(() => _currentUserName = me.name);

    final otherId = _otherUserId;
    if (otherId.isNotEmpty) {
      _otherUserSub?.cancel();
      _otherUserSub = UserService.users.doc(otherId).snapshots().listen((snap) {
        if (snap.exists && mounted) {
          final data = snap.data() as Map<String, dynamic>?;
          if (data != null) {
            setState(() {
              _sellerAvatarUrl = data['photoUrl'];
              if (data['phone'] != null) {
                _otherUserPhone = data['phone'];
              }
            });
          }
        }
      });
    }
  }

  void _validateChatId(String chatId) async {
    final result = await ChatSecurityValidator.validate(
      chatId: chatId,
      otherUserId: _otherUserId,
      isFromPush: widget.chatId != null,
    );

    if (!mounted) return;
    setState(() {
      _isChatValidating = false;
      _isAccessDenied = !result.isValid;
      _isWrongAccount = result.isWrongAccount;
      if (result.isValid) {
        _messagesStream = result.messagesStream;
        ChatService.activeChatId = result.activeChatId;
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      if (_recorderController.isRecording) {
        _handleRecordingCancelled();
      }
      _updateMyTyping(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _msgController.removeListener(_onMessageTextChanged);
    _typingTimer?.cancel();
    _audioPositionSub?.cancel();
    _audioDurationSub?.cancel();
    _audioCompleteSub?.cancel();
    _otherUserSub?.cancel();
    _recorderController.dispose();
    _recorder.dispose();
    _audioPlayer.dispose();
    _msgController.dispose();
    _scrollController.dispose();
    _msgFocusNode.dispose();
    ChatService.updateTypingStatus(_otherUserId, false);
    final expectedChatId = widget.chatId ?? ChatService.getChatId(_otherUserId);
    if (ChatService.activeChatId == expectedChatId) {
      ChatService.activeChatId = null;
    }
    super.dispose();
  }

  void _onMessageTextChanged() {
    final has = _msgController.text.trim().isNotEmpty;
    if (has != _hasText && mounted) setState(() => _hasText = has);
  }

  void _updateMyTyping(bool isTyping) {
    _typingTimer?.cancel();
    if (isTyping) {
      final now = DateTime.now();
      if (!_isTyping || _lastTypingSentTime == null || now.difference(_lastTypingSentTime!).inSeconds >= 5) {
        ChatService.updateTypingStatus(_otherUserId, true);
        _lastTypingSentTime = now;
      }
      if (!_isTyping) {
        setState(() => _isTyping = true);
      }
      _typingTimer = Timer(const Duration(milliseconds: 2500), () {
        if (mounted && _isTyping) {
          ChatService.updateTypingStatus(_otherUserId, false);
          setState(() {
            _isTyping = false;
            _lastTypingSentTime = null;
          });
        }
      });
    } else {
      if (_isTyping) {
        ChatService.updateTypingStatus(_otherUserId, false);
        setState(() {
          _isTyping = false;
          _lastTypingSentTime = null;
        });
      }
    }
  }

  Future<void> _sendMessage() async {
    final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
    if (Provider.of<AppConfigProvider>(context, listen: false).isUserBlocked(_otherUserId)) return;
    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    // Тихая синхронизация номера (если указан в профиле) для метаданных пушей,
    // но не блокируем отправку сообщения в чат при отсутствии номера у покупателя.
    String userPhone = StorageService.getString('user_phone') ?? '';
    if (userPhone.trim().isEmpty) {
      final currentUserUid = UserService.currentUid;
      final currentUserModel = currentUserUid != null ? await UserService.getUserById(currentUserUid) : null;
      if (currentUserModel?.phone.isNotEmpty == true) {
        userPhone = currentUserModel!.phone;
        StorageService.setString('user_phone', userPhone);
      }
    }

    final backupText = _msgController.text;
    _typingTimer?.cancel();
    _msgController.clear();
    ChatService.updateTypingStatus(_otherUserId, false);
    setState(() {
      _isTyping = false;
      _lastTypingSentTime = null;
    });
    _scrollToBottom();
    
    try {
      final msgId = await ChatService.sendMessage(
        ad: widget.ad,
        text: text,
        senderName: _currentUserName,
        recipientId: _otherUserId,
        rethrowOnError: true,
      );
      if (msgId == null) {
        throw Exception('Сообщение не сохранено в БД');
      }
      _playSentSound();
    } catch (e) {
      if (mounted) {
        _msgController.text = backupText;
        // Firestore отклонил запись правилами (permission-denied) — например,
        // получатель заблокировал отправителя, или отправителя забанили.
        // Интернет тут ни при чём: старый текст «проверьте интернет» на
        // рабочей сети выглядел как баг приложения. Настоящий обрыв связи
        // (таймаут/нет сети) по-прежнему получает исходную формулировку.
        final bool isPermissionIssue = e is FirebaseException && e.code == 'permission-denied';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(TranslationService.t(
              isPermissionIssue ? 'errSendMsgFailed' : 'errSendMsgInternet',
              lang,
            )),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _startRecording() async {
    final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
    await _recorderController.startRecording(
      context: context,
      lang: lang,
      onStateChanged: () {
        if (mounted) setState(() {});
      },
      onMaxDurationReached: () {
        if (mounted) _stopRecording();
      },
    );
  }

  Future<void> _handleRecordingCancelled() async {
    await _recorderController.handleRecordingCancelled(
      onStateChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _stopRecording() async {
    final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
    await _recorderController.stopRecording(
      context: context,
      ad: widget.ad,
      currentUserName: _currentUserName,
      otherUserId: _otherUserId,
      lang: lang,
      onStateChanged: () {
        if (mounted) setState(() {});
      },
      onTypingReset: () => _updateMyTyping(false),
      onSentSound: _playSentSound,
      onUploadVoice: (msgId, path, chatId) {
        _localAudioPaths[msgId] = path;
        _uploadVoiceMessageWithRetry(msgId, path, chatId);
      },
    );
  }

  Future<void> _cleanupOrphanedVoiceTempFiles() => ChatUploadManager.cleanupOrphanedVoiceTempFiles();

  Future<void> _markUploadFailed(String msgId) => ChatUploadManager.markUploadFailed(_otherUserId, msgId);

  void _retryFailedUpload(MessageModel msg) {
    final chatId = ChatService.getChatId(_otherUserId);
    final path = msg.type == 'audio' ? _localAudioPaths[msg.id] : _localImagePaths[msg.id];

    if (path != null && File(path).existsSync()) {
      ChatService.updateMessage(_otherUserId, msg.id, {'uploadFailed': false}).catchError((e) {
        debugPrint('[CHAT_SCREEN] Could not clear uploadFailed before retry: $e');
      });
      if (msg.type == 'audio') {
        _uploadVoiceMessageWithRetry(msg.id, path, chatId);
      } else {
        _uploadImageWithRetry(msg.id, path, chatId);
      }
      return;
    }

    if (mounted) {
      final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(TranslationService.t('errFileGoneRetry', lang)),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _uploadVoiceMessageWithRetry(String msgId, String path, String chatId, {int attempt = 1}) {
    final task = ChatUploadManager.uploadVoice(
      otherUserId: _otherUserId,
      msgId: msgId,
      path: path,
      chatId: chatId,
      onComplete: (attached) {
        if (mounted) {
          setState(() {
            _activeUploads.remove(msgId);
          });
          if (!attached) {
            final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        TranslationService.t('errVoiceAttachFailed', lang),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                backgroundColor: Colors.orangeAccent,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                duration: const Duration(seconds: 4),
              ),
            );
          }
        }
      },
      onError: (e, stack) async {
        final isRetryable = ChatUploadManager.isRetryableError(e);
        const delays = [500, 1500, 3000];

        if (isRetryable && attempt <= delays.length) {
          final delayMs = delays[attempt - 1];
          debugPrint('[CHAT_SCREEN] Voice upload failed (retryable). Retrying attempt $attempt in ${delayMs}ms. Error: $e');
          await Future.delayed(Duration(milliseconds: delayMs));
          _uploadVoiceMessageWithRetry(msgId, path, chatId, attempt: attempt + 1);
        } else {
          final String cid = ChatService.getChatId(_otherUserId);
          AnalyticsService.logStoragePermissionError(e, stack, 'voice_messages/$cid');
          await _markUploadFailed(msgId);
          if (mounted) {
            setState(() {
            _activeUploads.remove(msgId);
          });
            final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.cloud_off_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        TranslationService.t('errVoiceUploadFailedRetry', lang),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                backgroundColor: Colors.redAccent,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                duration: const Duration(seconds: 4),
              ),
            );
          }
        }
      },
    );

    if (mounted) {
      setState(() {
        _activeUploads[msgId] = task;
      });
    }
  }

  void _uploadImageWithRetry(String msgId, String path, String chatId, {int attempt = 1}) {
    final task = ChatUploadManager.uploadImage(
      otherUserId: _otherUserId,
      msgId: msgId,
      path: path,
      chatId: chatId,
      onComplete: (attached) {
        if (mounted) {
          setState(() {
            _activeUploads.remove(msgId);
          });
          if (!attached) {
            final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(TranslationService.t('errPhotoAttachFailed', lang)),
                backgroundColor: Colors.orangeAccent,
              ),
            );
          }
        }
      },
      onError: (e, stack) async {
        final isRetryable = ChatUploadManager.isRetryableError(e);
        const delays = [500, 1500, 3000];

        if (isRetryable && attempt <= delays.length) {
          final delayMs = delays[attempt - 1];
          debugPrint('[CHAT_SCREEN] Photo upload failed (retryable). Retrying attempt $attempt in ${delayMs}ms. Error: $e');
          await Future.delayed(Duration(milliseconds: delayMs));
          _uploadImageWithRetry(msgId, path, chatId, attempt: attempt + 1);
        } else {
          final String cid = ChatService.getChatId(_otherUserId);
          AnalyticsService.logStoragePermissionError(e, stack, 'chat_media/$cid');
          await _markUploadFailed(msgId);
          if (mounted) {
            setState(() {
            _activeUploads.remove(msgId);
          });
            final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(TranslationService.t('errPhotoUploadFailedRetry', lang)),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
        }
      },
    );

    if (mounted) {
      setState(() {
        _activeUploads[msgId] = task;
      });
    }
  }

  void _playTapSound() => ChatAudioService.playTapSound();
  void _playSentSound() => ChatAudioService.playSentSound();

  void _playVoice(String id, String url) async {
    final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
    try {
      debugPrint('Playing voice: id=$id, url=$url');
      if (_currentPlayingId == id) {
        await _audioPlayer.pause();
        if (mounted) setState(() => _currentPlayingId = null);
      } else {
        _playTapSound();
        await ChatAudioService.playVoiceMessage(
          player: _audioPlayer,
          id: id,
          url: url,
          localPath: _localAudioPaths[id],
        );
        if (mounted) {
          setState(() {
            _currentPlayingId = id;
            _currentPos = Duration.zero;
            _currentDur = Duration.zero;
          });
        }
      }
    } catch (e) {
      debugPrint('Error playing voice: $e');
      if (mounted) {
        setState(() {
          _currentPlayingId = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              TranslationService.t('errPlayback', lang).replaceAll('{error}', e.toString()),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _pickMedia() {
    final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
    final isBlocked = Provider.of<AppConfigProvider>(context, listen: false).isUserBlocked(_otherUserId);
    ChatMediaPicker.pickAndSendMedia(
      context: context,
      ad: widget.ad,
      otherUserId: _otherUserId,
      currentUserName: _currentUserName,
      lang: lang,
      isUserBlocked: isBlocked,
      onSentSound: _playSentSound,
      onScrollToBottom: _scrollToBottom,
      onImagePending: (msgId, localPath) {
        if (mounted) {
          setState(() {
            _localImagePaths[msgId] = localPath;
          });
        }
      },
      onUploadCompressed: (msgId, sourcePath, chatId) {
        _uploadCompressedImageInBackground(msgId, sourcePath, chatId);
      },
    );
  }

  void _uploadCompressedImageInBackground(String msgId, String sourcePath, String chatId) {
    ChatMediaPicker.uploadCompressedImageInBackground(
      msgId: msgId,
      sourcePath: sourcePath,
      chatId: chatId,
      onUpload: _uploadImageWithRetry,
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = Provider.of<AppConfigProvider>(context);
    final lang = config.language;

    if (_isChatValidating) {
      return const Scaffold(
        backgroundColor: Color(0xFFF1F5F9),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF2864E8)),
        ),
      );
    }

    if (_isAccessDenied) {
      return ChatAccessDeniedView(
        isWrongAccount: _isWrongAccount,
        lang: lang,
      );
    }

    final isBlocked = config.isUserBlocked(_otherUserId);
    const chatBg = Color(0xFFF1F5F9); 
    const myBubbleColor = Color(0xFF2864E8);
    const otherBubbleColor = Colors.white;

    final secondsRemaining = VoiceLimitsConfig.maxDurationSeconds - _recorderController.recordSeconds;
    final isWarning = secondsRemaining <= VoiceLimitsConfig.warningThresholdSeconds;
    final String cancelText = isWarning
        ? TranslationService.t('voice_limit_warning', lang).replaceAll('{sec}', '$secondsRemaining')
        : TranslationService.t('record_cancel_hint', lang);

    return Scaffold(
      backgroundColor: chatBg,
      body: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: ChatBackgroundPainter())),
          Column(children: [
            SizedBox(height: MediaQuery.of(context).padding.top + 120),
            Expanded(
              child: StreamBuilder<List<MessageModel>>(
                stream: _messagesStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Color(0xFF2864E8)));
                  final messages = snapshot.data ?? [];
                  if (messages.isEmpty) return _buildEmptyState();
                  
                  // ✅ Real-time WhatsApp read receipt trigger: mark unread incoming messages as read.
                  // Вызываем только если набор непрочитанных id изменился с прошлого
                  // раза — иначе один и тот же ещё-не-подтверждённый набор дёргал бы
                  // markAsRead на каждый ре-снапшот (локальный кэш + серверное ack).
                  final unreadIds = messages
                      .where((m) => m.senderId == _otherUserId && !m.isRead)
                      .map((m) => m.id)
                      .toSet();
                  if (unreadIds.isNotEmpty && !setEquals(unreadIds, _lastMarkAsReadUnreadIds)) {
                    _lastMarkAsReadUnreadIds = unreadIds;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      ChatService.markAsRead(_otherUserId, targetChatId: ChatService.activeChatId);
                    });
                  }

                  return _buildMessageList(messages, myBubbleColor, otherBubbleColor);
                },
              ),
            ),
            if (isBlocked)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                margin: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 16, left: 16, right: 16),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.block_flipped, color: Colors.redAccent, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        TranslationService.t('blocked_user_banner', lang),
                        style: GoogleFonts.inter(color: Colors.redAccent, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              )
            else
              ChatInput(
                controller: _msgController,
                focusNode: _msgFocusNode,
                isTyping: _hasText,
                isRecording: _recorderController.isRecording,
                recordSeconds: _recorderController.recordSeconds,
                showEmoji: _showEmoji,
                hintText: TranslationService.t('chat_input_hint', lang),
                recordCancelText: cancelText,
                onToggleEmoji: () => setState(() => _showEmoji = !_showEmoji),
                onTextChanged: (v) => _updateMyTyping(v.isNotEmpty),
                onAttach: () => _pickMedia(),
                onSend: _sendMessage,
                onLongPressStart: _startRecording,
                onLongPressEnd: _stopRecording,
                onRecordingCancelled: _handleRecordingCancelled,
                onEmojiSelected: (emoji) {
                  // P10 FIX: preserve cursor at end, don't reset it to start
                  final text = _msgController.text;
                  final newText = text + emoji;
                  _msgController.value = TextEditingValue(
                    text: newText,
                    selection: TextSelection.collapsed(offset: newText.length),
                  );
                  _updateMyTyping(true);
                },
                emojis: ChatLimitsConfig.defaultEmojis,
              ),
          ]),
          Positioned(
            top: 0, left: 0, right: 0,
            child: Column(
              children: [
                ChatGlassHeader(
                  ad: widget.ad, sellerAvatarUrl: _sellerAvatarUrl,
                  onBack: () => Navigator.of(context).maybePop(),
                  onProfileTap: _navigateToSellerProfile,
                  firestore: widget.firestore,
                  onCall: () async {
                    final phoneNum = (_otherUserPhone != null && _otherUserPhone!.isNotEmpty)
                        ? _otherUserPhone!
                        : (widget.ad.userPhone ?? '');
                    if (phoneNum.trim().isNotEmpty) {
                      final url = Uri.parse('tel:$phoneNum');
                      if (await canLaunchUrl(url)) await launchUrl(url);
                    } else {
                      PhoneRequiredBottomSheet.showMissingNotice(
                        context,
                        targetUserName: widget.ad.userName,
                        onChatTap: () {
                          _msgFocusNode.requestFocus();
                        },
                      );
                    }
                  },
                ),
                ChatAdInfoBar(ad: widget.ad),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const ChatEmptyState();
  }

  Widget _buildMessageList(List<MessageModel> messages, Color myColor, Color otherColor) {
    final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
    return ChatMessageList(
      messages: messages,
      scrollController: _scrollController,
      lang: lang,
      sellerAvatarUrl: _sellerAvatarUrl,
      myColor: myColor,
      otherColor: otherColor,
      currentPlayingId: _currentPlayingId,
      currentPos: _currentPos,
      currentDur: _currentDur,
      localImagePaths: _localImagePaths,
      onPlayVoice: _playVoice,
      onLongPress: _showContextMenu,
      onImageTap: _showFullScreenImage,
      onRetryUpload: _retryFailedUpload,
      onAcceptOffer: (msg) => ChatOfferActions.acceptOffer(context, msg, lang),
      onDeclineOffer: (msg) => ChatOfferActions.declineOffer(context, msg, lang),
      onVoiceOffer: () => ChatOfferActions.voiceOffer(context, lang),
      onCallOffer: () => ChatOfferActions.callOffer(
        context,
        otherUserPhone: _otherUserPhone,
        fallbackPhone: widget.ad.userPhone ?? '',
        targetUserName: widget.ad.userName,
        msgFocusNode: _msgFocusNode,
        lang: lang,
      ),
    );
  }

  void _showContextMenu(MessageModel msg) {
    ChatContextMenu.show(
      context: context,
      msg: msg,
      otherUserId: _otherUserId,
    );
  }

  void _showFullScreenImage(String url) {
    if (url.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SecureImageViewerScreen(
          imageUrl: url,
          heroTag: 'chat_msg_img_$url',
        ),
      ),
    );
  }

  void _navigateToSellerProfile() async {
    showDialog(context: context, barrierDismissible: false, builder: (context) => const Center(child: CircularProgressIndicator(color: Colors.white)));
    try {
      final adsStream = AdService.getAdsByUserStream(_otherUserId);
      final adsList = await adsStream.first;
      final ads = adsList;
      
      if (mounted) {
        final lang = Provider.of<AppConfigProvider>(context, listen: false).language;
        Navigator.pop(context);
        Navigator.push(context, MaterialPageRoute(builder: (_) => SellerProfileScreen(seller: widget.ad, lang: lang, sellerAds: ads)));
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
    }
  }
}
