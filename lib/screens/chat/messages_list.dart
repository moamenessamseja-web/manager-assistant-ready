/// قائمة الرسائل والفقاعات وفواصل الأيام.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/tokens.dart';
import '../../services/chat_history_service.dart';

/// Messages list with date separators
class ChatMessagesList extends StatelessWidget {
  final List<ChatMessage> msgs;
  final ScrollController scroll;

  const ChatMessagesList({super.key, required this.msgs, required this.scroll});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    String? lastDay;

    for (var i = 0; i < msgs.length; i++) {
      final m = msgs[i];
      if (m.dayKey != lastDay) {
        items.add(_DateSeparator(label: _dayLabel(m.dayKey)));
        lastDay = m.dayKey;
      }
      items.add(_Bubble(msg: m, showTail: !_isSameDayAndRole(msgs, i)));
    }

    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.x3,
        AppSpace.x2,
        AppSpace.x3,
        AppSpace.x2,
      ),
      children: items,
    );
  }

  bool _isSameDayAndRole(List<ChatMessage> msgs, int i) {
    if (i == msgs.length - 1) return false;
    final curr = msgs[i];
    final next = msgs[i + 1];
    return curr.role == next.role && curr.dayKey == next.dayKey;
  }
}

String _dayLabel(String key) {
  final parts = key.split('-');
  final d =
      DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final yesterday = today.subtract(const Duration(days: 1));
  if (d == today) return 'اليوم';
  if (d == yesterday) return 'أمس';
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// Pill-shaped date separator
class _DateSeparator extends StatelessWidget {
  final String label;

  const _DateSeparator({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.x3),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.x3,
            vertical: AppSpace.x1,
          ),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Text(
            label,
            style: AppText.caption.copyWith(
              fontSize: 11,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Chat bubble
class _Bubble extends StatelessWidget {
  final ChatMessage msg;
  final bool showTail;

  const _Bubble({required this.msg, required this.showTail});

  String get _time =>
      '${msg.time.hour.toString().padLeft(2, '0')}:${msg.time.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    // رسالة حالة (جارٍ التنفيذ…) — pill متوسط ومكتوم.
    if (msg.role == ChatRole.status) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.x2),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.x3,
              vertical: AppSpace.x1,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Text(
              msg.text,
              style: AppText.caption.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ),
      );
    }

    final isUser = msg.role == ChatRole.user;

    // User bubble: teal bg, white text, right-aligned
    // Assistant bubble: white bg, dark text, left-aligned
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.x1),
      child: Align(
        alignment: isUser
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          child: Column(
            crossAxisAlignment:
                isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: isUser ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadiusDirectional.only(
                    // Top-left (start) is rounded for user, sharp for assistant
                    topStart: Radius.circular(isUser ? AppRadius.lg : 0),
                    // Top-right (end) is sharp for user, rounded for assistant
                    topEnd: Radius.circular(isUser ? 0 : AppRadius.lg),
                    // Bottom-start: rounded if same-side-as-top is rounded (user), else sharp
                    bottomStart: Radius.circular(showTail ? AppRadius.lg : 0),
                    // Bottom-end: rounded if same-side-as-top is rounded (assistant), else sharp
                    bottomEnd: Radius.circular(
                        showTail ? (isUser ? 0 : AppRadius.lg) : 0),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (isUser ? AppColors.primary : Colors.black)
                          .withValues(alpha: 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.x4,
                  vertical: AppSpace.x3,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      msg.text,
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 15,
                        height: 1.6,
                        color: isUser ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _time,
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 10,
                        color: isUser
                            ? Colors.white.withValues(alpha: 0.7)
                            : AppColors.textDisabled,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
