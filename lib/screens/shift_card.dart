import 'package:flutter/material.dart';
import '../design/app_theme.dart';
import '../design/format.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../services/app_state.dart';
import '../services/day_start_prefs.dart';
import '../services/shift_card_state.dart';
import '../services/storage_service.dart';
import 'shifts_screen.dart';

/// كارت الشيفت على الشاشة الأولى. بيفتح نماذج الشيفت الموجودة (فتح / إقفال)،
/// و«اقفل اليوم» بيروح لشاشة الشيفتات اللي فيها التجميع.
class ShiftStatusCard extends StatelessWidget {
  const ShiftStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final dayStart = DayStartPrefs.read();
        final st = ShiftCardState.of(
          StorageService.shifts(),
          StorageService.dailyClosings(),
          now: DateTime.now(),
          startHour: dayStart.hour,
          startMinute: dayStart.minute,
          employees: StorageService.employees(),
        );
        switch (st.kind) {
          case ShiftCardKind.open:
            final s = st.open!;
            return _card(
              context,
              icon: Icons.lock_open_outlined,
              title: 'شيفت مفتوح: ${s.name}',
              subtitle: 'بدأ ${friendlyDateTime(s.openedAt)}',
              primaryLabel: 'اقفل الشيفت',
              primary: () => openCloseShiftForm(context),
              secondaryLabel: 'تفاصيل الشيفت',
              secondary: () => _openShifts(context),
            );
          case ShiftCardKind.start:
            return _card(
              context,
              icon: Icons.play_circle_outline,
              title: 'مفيش شيفت مفتوح',
              subtitle: 'افتح الشيفت وسجّل مبلغ الدرج',
              primaryLabel: 'افتح شيفت',
              primary: () => openStartShiftForm(context),
            );
          case ShiftCardKind.closeDay:
            return _card(
              context,
              icon: Icons.event_available_outlined,
              title: 'الشيفتات اتقفلت',
              subtitle: 'اليوم لسه ما اتقفلش',
              primaryLabel: 'افتح شيفت',
              primary: () => openStartShiftForm(context),
              secondaryLabel: 'اقفل اليوم',
              secondary: () => _openShifts(context),
            );
        }
      },
    );
  }

  void _openShifts(BuildContext context) => Navigator.push(
      context, MaterialPageRoute<void>(builder: (_) => const ShiftsScreen()));

  Widget _card(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String primaryLabel,
    required VoidCallback primary,
    String? secondaryLabel,
    VoidCallback? secondary,
  }) {
    return AppCard(
      elevated: true,
      padding: const EdgeInsets.all(AppSpace.x3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: AppIconSize.lg, color: AppColors.primary),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: AppText.titleMedium
                            .copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(subtitle, style: AppText.caption),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x3),
          Wrap(
            spacing: AppSpace.x2,
            runSpacing: AppSpace.x2,
            children: [
              FilledButton(onPressed: primary, child: Text(primaryLabel)),
              if (secondaryLabel != null && secondary != null)
                OutlinedButton(onPressed: secondary, child: Text(secondaryLabel)),
            ],
          ),
        ],
      ),
    );
  }
}
