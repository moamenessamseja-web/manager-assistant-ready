/// الحالة الفاضية للشات.
library;

import 'package:flutter/material.dart';
import '../../design/app_theme.dart';
import '../../design/tokens.dart';

/// Empty state
class ChatEmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.x8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              child: const Icon(
                Icons.smart_toy_outlined,
                size: 40,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: AppSpace.x5),
            Text(
              'مساعدك الذكي',
              style: AppText.titleMedium,
            ),
            const SizedBox(height: AppSpace.x2),
            Text(
              'اتكلم أو اكتب بالأسلوب العادي\nمثال: "أحمد عليه 3500 هيدفع الخميس"',
              style: AppText.bodyMuted,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
