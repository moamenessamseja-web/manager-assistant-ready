/// شريط الكتابة وزر المايك.
library;

import 'package:flutter/material.dart';
import '../../design/tokens.dart';

class ChatInputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool listening;
  final bool busy;
  final void Function(String) onSend;
  final VoidCallback onMic;

  const ChatInputBar({super.key, 
    required this.controller,
    required this.listening,
    required this.busy,
    required this.onSend,
    required this.onMic,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.x3,
        AppSpace.x2,
        AppSpace.x3,
        AppSpace.x3,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Mic button
            _MicButton(listening: listening, busy: busy, onTap: onMic),

            const SizedBox(width: AppSpace.x2),

            // Text field
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (listening)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.x4,
                        vertical: AppSpace.x3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          _PulsingDot(),
                          const SizedBox(width: AppSpace.x2),
                          const Expanded(
                            child: Text(
                              'جارٍ الاستماع...',
                              style: TextStyle(
                                fontFamily: 'Tajawal',
                                fontSize: 15,
                                color: AppColors.primary,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.mic,
                            size: 18,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  if (!listening)
                    TextField(
                      controller: controller,
                      enabled: !busy,
                      maxLines: 4,
                      minLines: 1,
                      textInputAction: TextInputAction.newline,
                      style:
                          const TextStyle(fontFamily: 'Tajawal', fontSize: 15),
                      decoration: InputDecoration(
                        hintText: busy ? 'جارٍ الرد...' : 'اكتب ما تريد...',
                        hintStyle: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 14,
                          color: AppColors.textDisabled,
                        ),
                        filled: true,
                        fillColor: AppColors.background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          borderSide: const BorderSide(
                            color: AppColors.border,
                            width: 1,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.x4,
                          vertical: AppSpace.x3,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(width: AppSpace.x2),

            // Send button
            _SendButton(
              enabled: !listening && !busy,
              onTap: () => onSend(controller.text),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mic button with visual state
class _MicButton extends StatelessWidget {
  final bool listening;
  final bool busy;
  final VoidCallback onTap;

  const _MicButton({
    required this.listening,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = !busy;
    final color = listening
        ? AppColors.danger
        : (enabled ? AppColors.primary : AppColors.textDisabled);

    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: color.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Icon(
            listening ? Icons.mic_off : Icons.mic,
            color: color,
            size: 20,
          ),
        ),
      ),
    );
  }
}

/// Send button
class _SendButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;

  const _SendButton({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: enabled ? AppColors.primary : AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Icon(
            Icons.send,
            color: enabled ? Colors.white : AppColors.textDisabled,
            size: 20,
          ),
        ),
      ),
    );
  }
}

/// Pulsing mic indicator in app bar
class ChatPulsingMic extends StatefulWidget {
  @override
  State<ChatPulsingMic> createState() => _PulsingMicState();
}

class _PulsingMicState extends State<ChatPulsingMic>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _a;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat(reverse: true);
    _a = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _c, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _a,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.mic, size: 14, color: AppColors.danger),
            SizedBox(width: 4),
            Text(
              'يتكلم',
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pulsing dot for listening state
class _PulsingDot extends StatefulWidget {
  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _a;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    )..repeat(reverse: true);
    _a = Tween<double>(begin: 0.3, end: 1.0).animate(_c);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _a,
      child: Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: AppColors.danger,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
