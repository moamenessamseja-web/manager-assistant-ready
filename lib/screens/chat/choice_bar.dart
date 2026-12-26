/// أزرار الاختيارات السريعة.
library;

import 'package:flutter/material.dart';
import '../../services/choice_builder.dart';

/// Input bar with mic toggle and send
/// صف أزرار الاختيار — قصير وبيلف على أكتر من سطر في الشاشات الصغيرة.
class ChatChoiceBar extends StatelessWidget {
  final List<ChatChoice> choices;
  final void Function(ChatChoice) onTap;
  const ChatChoiceBar({super.key, required this.choices, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final c in choices)
              ActionChip(
                label: Text(c.label),
                avatar: c.kind == ChoiceKind.cancel
                    ? const Icon(Icons.close, size: 16)
                    : null,
                onPressed: () => onTap(c),
              ),
          ],
        ),
      ),
    );
  }
}
