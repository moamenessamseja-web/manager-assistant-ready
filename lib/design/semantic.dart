import 'package:flutter/material.dart';
import 'tokens.dart';

/// معنى واحد = لون + أيقونة + كلمة، في كل الشاشات. الرقم لازم يتفهم من غير
/// اللون (كلمة + أيقونة)، واللون للتأكيد بس.
///
/// ملحوظة: `weOwe` (ذهبي) و`attention` (كهرماني) قريبين في اللون؛ بيتفرقوا
/// بالأيقونة والكلمة. المالك يراجعهم بعد ما يشوفهم على الجهاز.
enum AppMeaning { owedToUs, weOwe, overdue, settled, attention }

class AppSemantic {
  final Color color;
  final Color tint;
  final IconData icon;
  final String word;
  const AppSemantic._(this.color, this.tint, this.icon, this.word);

  /// معنى رصيد: [positive] لما الرصيد موجب، [negative] لما سالب، و«مسدّد» عند الصفر.
  static AppSemantic ofBalance(double balance,
      {required AppMeaning positive, required AppMeaning negative}) {
    if (balance.abs() <= 0.005) return of(AppMeaning.settled);
    return of(balance > 0 ? positive : negative);
  }

  static AppSemantic of(AppMeaning m) {
    switch (m) {
      case AppMeaning.owedToUs:
        return const AppSemantic._(
            AppColors.primary, AppColors.primaryTint, Icons.call_received, 'لك برّه');
      case AppMeaning.weOwe:
        return const AppSemantic._(
            AppColors.accentStrong, AppColors.accentTint, Icons.call_made, 'عليك');
      case AppMeaning.overdue:
        return const AppSemantic._(
            AppColors.danger, AppColors.dangerTint, Icons.error_outline, 'متأخر');
      case AppMeaning.settled:
        return const AppSemantic._(AppColors.success, AppColors.successTint,
            Icons.check_circle_outline, 'مسدّد');
      case AppMeaning.attention:
        return const AppSemantic._(AppColors.warning, AppColors.warningTint,
            Icons.warning_amber_rounded, 'ناقص / تنبيه');
    }
  }
}
