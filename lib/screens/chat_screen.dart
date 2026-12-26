import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'cafe_logo_image.dart';
import 'package:uuid/uuid.dart';
import '../services/assistant_controller.dart';
import '../services/chat_history_service.dart';
import '../services/app_error_service.dart';
import '../services/choice_builder.dart';
import '../services/conversation_context_service.dart';
import '../design/tokens.dart';
import 'chat/choice_bar.dart';
import 'chat/empty_state.dart';
import 'chat/input_bar.dart';
import 'chat/messages_list.dart';

/// شاشة المحادثة — Premium Chat Interface
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _S();
}

class _S extends State<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _stt = SpeechToText();
  bool _busy = false;
  List<ChatChoice> _choices = const [];
  String? _choicePendingId;
  bool _listening = false;

  String? _errorMsg;
  final _msgs = <ChatMessage>[];

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _initStt();
  }

  /// استعادة الرسائل المحفوظة عند فتح الشاشة (§7).
  Future<void> _loadHistory() async {
    await ChatHistoryService.init();
    await ConversationContextService.init();
    final saved = ChatHistoryService.all();
    if (!mounted) return;
    setState(() {
      _msgs
        ..clear()
        ..addAll(saved);
      _refreshChoices(); // عملية معلّقة لسه صالحة بعد إعادة فتح الشاشة
    });
    _scrollToBottom();
  }

  Future<void> _initStt() async {
    final ok = await _stt.initialize(
      onError: (err) {
        if (!mounted) return;
        setState(() {
          _listening = false;
          _errorMsg = _parseError(err);
        });
        if (_errorMsg != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(_errorMsg!), backgroundColor: AppColors.danger),
          );
        }
      },
      onStatus: (s) {
        // الإرسال بقى من onResult فقط — تغيير حالة التسجيل لا يُسقط أمرًا
        // ولا يُرسل النص مرتين.
        if (s == 'done' || s == 'notListening') {
          if (mounted) setState(() => _listening = false);
        }
      },
    );
    if (!ok && mounted) {
      setState(() => _errorMsg = 'المصوت غير متاح على جهازك');
    }
  }

  String _parseError(dynamic err) {
    final msg = err.errorMsg?.toString() ?? '';
    if (msg.contains('timeout') || msg.contains('speech_timeout')) {
      return 'لم يتم اكتشاف أي كلام، حاول مرة أخرى';
    }
    if (msg.contains('no_match') || msg.contains('notRecognized')) {
      return 'لم أتمكن من التعرف على الكلام، حاول مجددًا';
    }
    if (msg.contains('permission') || msg.contains('unavailable')) {
      return 'يرجى السماح بالوصول للميكروفون من إعدادات الجهاز';
    }
    if (msg.contains('network')) {
      return 'خطأ في الاتصال بالإنترنت';
    }
    return 'حدث خطأ أثناء التعرف على الكلام';
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    _stt.stop();
    super.dispose();
  }

  /// إرسال رسالة — محمي من الإرسال المزدوج، ورسالة المستخدم لا تُفقد أبدًا
  /// حتى لو فشلت العملية (§7)، وأي خطأ يظهر كرسالة عربية مفهومة (§8).
  Future<void> _send(String rawText) {
    final t = rawText.trim();
    return _exec(t, (id) => AssistantController.handle(t, messageId: id));
  }

  /// ضغطة على زر اختيار: نفس مسار الإرسال، لكن مربوطة بمعرّف العملية المعلّقة.
  Future<void> _sendChoice(ChatChoice c) {
    final id = _choicePendingId;
    if (id == null) return Future.value();
    return _exec(c.label, (_) => AssistantController.handleChoice(id, c));
  }

  /// الأزرار بتتولّد من العملية المعلّقة الحالية (لو فيه واحدة وصالحة).
  void _refreshChoices() {
    final p = ConversationContextService.pending();
    _choicePendingId = p?.id;
    _choices = ChoiceBuilder.forPending(p);
  }

  Future<void> _exec(
      String t, Future<String> Function(String messageId) action) async {
    if (t.isEmpty || _busy) return;
    _busy = true;

    final userMsg = ChatMessage(
      id: const Uuid().v4(),
      role: ChatRole.user,
      text: t,
      time: DateTime.now(),
    );
    final statusMsg = ChatMessage(
      id: const Uuid().v4(),
      role: ChatRole.status,
      text: 'جارٍ التنفيذ…',
      time: DateTime.now(),
    );

    setState(() {
      _msgs.add(userMsg);
      _msgs.add(statusMsg);
      _text.clear();
    });
    _scrollToBottom();

    // نحفظ رسالة المستخدم فورًا — مش بتضيع لو العملية فشلت.
    try {
      await ChatHistoryService.append(userMsg);
    } catch (e, st) {
      AppErrorService.log('chat.saveUser', e, st);
    }

    String reply;
    try {
      reply = await action(userMsg.id);
    } catch (e, st) {
      AppErrorService.log('chat.handle', e, st);
      reply = AppErrorService.userMessage(e);
    }

    if (!mounted) return;
    final out = ChatMessage(
      id: const Uuid().v4(),
      role: ChatRole.assistant,
      text: reply,
      time: DateTime.now(),
    );
    setState(() {
      _msgs.removeWhere((m) => m.id == statusMsg.id);
      _msgs.add(out);
      _busy = false;
      _refreshChoices();
    });
    _scrollToBottom();

    try {
      await ChatHistoryService.append(out);
    } catch (e, st) {
      AppErrorService.log('chat.saveReply', e, st);
    }
  }

  /// مسح سجل المحادثة — بطلب صريح من المستخدم (§4).
  Future<void> _clearHistory() async {
    try {
      await ChatHistoryService.clear();
    } catch (e, st) {
      AppErrorService.log('chat.clearHistory', e, st);
    }
    if (!mounted) return;
    setState(() => _msgs.clear());
  }

  Future<void> _toggleListen() async {
    if (_listening) {
      await _stt.stop();
      setState(() {
        _listening = false;
        _errorMsg = null;
      });
      return;
    }

    // Check availability first
    final available = await _stt.initialize();
    if (!available) {
      setState(() => _errorMsg = 'المصوت غير متاح على جهازك');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                const Text('المصوت غير متاح على جهازك، تحقق من إعدادات الجهاز'),
            backgroundColor: AppColors.danger,
            action: SnackBarAction(
                label: 'حسنًا', textColor: Colors.white, onPressed: () {}),
          ),
        );
      }
      return;
    }

    // العربية لازم تتأكد من الجهاز (مش بنفترضها): بندوّر على لغة عربية متاحة
    // فعلًا، وبنفضّل مصر. لو مفيش، ما نسمعش بلغة غلط — الكتابة (أو إملاء لوحة
    // المفاتيح) تفضل متاحة.
    String? arLocale;
    try {
      final locales = await _stt.locales();
      String norm(String id) => id.replaceAll('-', '_').toLowerCase();
      final ar = locales.where((l) => norm(l.localeId).startsWith('ar')).toList();
      for (final l in ar) {
        if (norm(l.localeId) == 'ar_eg') arLocale = l.localeId;
      }
      arLocale ??= ar.isEmpty ? null : ar.first.localeId;
    } catch (e, st) {
      AppErrorService.log('chat.sttLocales', e, st);
    }
    if (arLocale == null) {
      if (mounted) {
        setState(() => _errorMsg = 'التعرف على الكلام بالعربية مش متاح على جهازك');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'التعرف على الكلام بالعربية مش متاح على جهازك. اكتب الأمر، أو استخدم الميكروفون اللي في لوحة المفاتيح (الإملاء) وراجع النص قبل الإرسال.'),
          ),
        );
      }
      return;
    }

    setState(() {
      _listening = true;
      _errorMsg = null;
    });

    await _stt.listen(
      listenOptions: SpeechListenOptions(
        localeId: arLocale,
        listenMode: ListenMode.confirmation,
      ),
      onResult: (r) {
        final words = r.recognizedWords.trim();
        if (words.isEmpty) return;
        // **ما بنبعتش أبدًا من الصوت.** النص بيدخل الحقل ويتراجع ويتعدّل،
        // والمستخدم هو اللي بيضغط «إرسال» — عشان أمر مالي ما يتنفّذش من
        // غلطة في التعرف على الكلام.
        setState(() {
          _text.text = words;
          _text.selection = TextSelection.collapsed(offset: words.length);
          if (r.finalResult) _listening = false;
        });
      },
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              clipBehavior: Clip.antiAlias,
              child: const CafeLogoImage(
                fallback: Icons.smart_toy_outlined,
                size: 18,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: AppSpace.x2),
            const Flexible(child: CafeNameText()),
          ],
        ),
        actions: [
          if (_listening)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpace.x2),
              child: ChatPulsingMic(),
            ),
          PopupMenuButton<String>(
            tooltip: 'خيارات المحادثة',
            onSelected: (v) {
              if (v == 'clear') _clearHistory();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'clear', child: Text('مسح المحادثة')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Messages
          Expanded(
            child: _msgs.isEmpty
                ? ChatEmptyState()
                : ChatMessagesList(msgs: _msgs, scroll: _scroll),
          ),

          // Loading bar
          if (_busy)
            const LinearProgressIndicator(
              backgroundColor: AppColors.surfaceMuted,
              color: AppColors.primary,
              minHeight: 2,
            ),

          // أزرار الاختيار الخاصة بالعملية المعلّقة (لو فيه)
          if (_choices.isNotEmpty && !_busy)
            ChatChoiceBar(choices: _choices, onTap: _sendChoice),

          // Input bar
          ChatInputBar(
            controller: _text,
            listening: _listening,
            busy: _busy,
            onSend: _send,
            onMic: _toggleListen,
          ),
        ],
      ),
    );
  }
}

