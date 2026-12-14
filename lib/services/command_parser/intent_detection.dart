part of '../local_command_parser.dart';

// اكتشاف النية والاستعلام والاتجاه والفترة وتكرار القاعدة.
// نقل حرفي من local_command_parser.dart (المرحلة 9) — بدون أي تغيير في المنطق.

String? _detectQuery(String n, List<String> w) {
  bool c(String s) => n.contains(s);
  bool t0(String s) => w.contains(s);
  if (c('محضرش') ||
      c('مش حاضر') ||
      c('مش حضر') ||
      c('غايب') ||
      c('ما سجلوش') ||
      c('ما سجلش') ||
      c('لسه ما سجل')) {
    return 'absent_today';
  }
  if (c('عليه فلوس') ||
      c('عليهم فلوس') ||
      c('مديون') ||
      c('مين عليه') ||
      c('مين عليهم') ||
      c('العملاء المدينين') ||
      t0('المستحقات')) {
    return 'debtors';
  }
  bool t(String x) => w.contains(x);
  // عملاء: «مين دفع؟» / «جمال دفع كام الأسبوع ده؟»
  final payVerb = t('دفع') || t('سدد') || t('دفعوا') || t('سددوا');
  if (payVerb && (t('كام') || t('مين')) && !t('سلف') && !t('سلفه')) {
    return 'customer_payments_period';
  }
  // مورد صريح → حساب المورد (السلوك القديم كما هو).
  if (c('كام للمورد') || (c('مورد') && (c('رصيد') || c('حساب')))) {
    return 'supplier_balance';
  }
  // «حساب جمال كام؟» / «وريني حساب حموده» / «رصيد جمال» — من غير كلمة مورد:
  // العميل أو المورد بيتحدد بالاسم عند التنفيذ (من غير تخمين).
  final cue = t('كام') || t('وريني') || t('ورني') || t('عرض') || t('شوف');
  if (t('كشف') || t('رصيد') || (t('حساب') && cue)) {
    return 'account_lookup';
  }
  if (w.contains('سلف') &&
      (c('الاسبوع') ||
          c('الشهر') ||
          c('الفتره') ||
          c('الفترة') ||
          c('الاسبوع ده'))) {
    return 'advances_this_week';
  }
  return null;
}

String _detectIntent(String n, List<String> w) {
  bool t(String s) => w.contains(s);
  bool c(String s) => n.contains(s);

  // ── عملاء (المستحقات) — بصيغة الغائب/الإضافة «على فلان»؛ «دفعت» بصيغة
  // المتكلم تفضل دفع لمورد زي ما هي. الوعد بالدفع ≠ دفعة فعلية.
  final empWord = t('سلفه') || t('سلف') || t('مكافاه') || t('مكافات');
  if (t('هيدفع') ||
      t('هتدفع') ||
      t('هيسدد') ||
      t('هتسدد') ||
      ((t('وعدني') || t('وعد')) && (t('يدفع') || t('يسدد')))) {
    return 'customer_promise';
  }
  final custWord = t('عميل') || t('زبون') || t('عملاء');
  if (custWord &&
      (t('جديد') || t('سجل') || t('اضف') || t('ضيف') || t('اضافه'))) {
    return 'add_customer';
  }
  var addOn = false;
  for (var i = 0; i + 1 < w.length; i++) {
    if ((w[i] == 'ضيف' || w[i] == 'زود' || w[i] == 'اضف' || w[i] == 'حط') &&
        w[i + 1] == 'علي') {
      addOn = true;
    }
  }
  if (!empWord &&
      (addOn ||
          (t('سجل') && t('طلبات') && t('علي')) ||
          ((t('بعت') || t('بيع')) && (t('اجل') || t('بالاجل'))) ||
          t('اخذ') || t('اخد'))) {
    return 'customer_charge';
  }
  if (!empWord &&
      (t('دفع') ||
          t('سدد') ||
          t('سداد') ||
          t('دفعوا') ||
          t('سددوا') ||
          t('حصلت') ||
          t('قبضت') ||
          c('خصم من دين') ||
          c('خصم من حساب') ||
          c('خصم من مديونيه'))) {
    return 'customer_payment';
  }

  // دفع لمورد
  if (t('دفعت') ||
      t('دفعه') ||
      t('سددت') ||
      t('سدتت') ||
      c('دفعت ل') ||
      c('دفعه لمورد')) {
    return 'add_supplier_payment';
  }
  // استلام توريد
  if (t('استلمت') || t('استلم') || (c('وصل') && (c('توريد') || c('بضاعه')))) {
    return 'mark_delivery_received';
  }
  // توريد متوقع
  if (c('متوقع') ||
      c('هيجي') ||
      c('هتجي') ||
      c('هيوصل') ||
      c('هتوصل') ||
      c('هيسلم') ||
      c('هتسلم') ||
      c('هيورد') ||
      c('هتورد')) {
    return 'supplier_delivery';
  }
  // قاعدة متابعة
  if (c('كل ') &&
      (c('شهر') ||
          c('جمعه') ||
          c('اسبوع') ||
          c('سبت') ||
          c('يوم') ||
          c('احد') ||
          c('اثنين'))) {
    return 'add_rule';
  }
  // إضافة موظف (الأخص أولاً)
  if ((t('موظف') || t('موظفين') || t('عامل') || t('عمال')) &&
      (c('جديد') || t('عين') || t('وظف') || t('وظفت') || c('اضف موظف'))) {
    return 'add_employee';
  }
  if (t('عين') || t('وظف') || t('وظفت') || c('موظف جديد')) {
    return 'add_employee';
  }
  // مورد جديد
  if (t('مورد') && (c('جديد') || t('سجل') || t('اضف'))) {
    return 'add_supplier';
  }
  // حضور
  if (t('حضور') ||
      t('حضر') ||
      t('حاضر') ||
      t('حضوره') ||
      (t('اعتبر') && (t('حاضر') || t('حضور')))) {
    return 'mark_attendance';
  }
  // سلفة
  if (t('سلفه') || t('سلف') || c('سلفه ل')) return 'add_advance';
  // مكافأة
  if (t('مكافاه') || t('مكافات') || t('مكافأه')) return 'add_bonus';
  // خصم
  if (t('خصم') || t('اخصم') || c('خصم من')) return 'add_deduction';
  // توريد/مشتريات بقيمة
  if (c('بضاعه') || c('مشتريات') || c('توريد') || t('جاب') || t('سلم')) {
    return 'record_purchase';
  }
  // التزام/دين/مهمة/تذكير
  if (t('التزام') ||
      t('التزامات') ||
      t('دين') ||
      t('مهمه') ||
      t('فكرني') ||
      t('ذكرني') ||
      t('افتكر')) {
    return 'create_commitment';
  }
  return 'other';
}

/// اتجاه الرصيد السابق: 'owes' (العميل مدين لنا) / 'credit' (ليه فلوس عندنا)
/// / null لو مش مذكور أو متعارض (يبقى لازم نسأل — مفيش تخمين).
String? _balanceDirection(String n, List<String> w) {
  final owes = w.contains('عليه') || w.contains('عليها') || n.contains('مديون');
  final credit = w.contains('له') || w.contains('ليه') || n.contains('دايم');
  if (owes == credit) return null;
  return owes ? 'owes' : 'credit';
}

/// فترة الاستعلام: 'today' / 'week' / 'month' / 'all'.
String _periodOf(String n, List<String> w) {
  if (n.contains('اسبوع')) return 'week';
  if (n.contains('شهر')) return 'month';
  if (w.contains('النهارده') || w.contains('اليوم')) return 'today';
  return 'all';
}

String _ruleFrequency(String n) {
  if (n.contains('يوم')) return 'daily';
  if (n.contains('اسبوع') ||
      n.contains('جمعه') ||
      n.contains('سبت') ||
      n.contains('احد')) {
    return 'weekly';
  }
  return 'monthly';
}

int? _ruleAnchor(String n) {
  final m = RegExp(r'(\d+)').firstMatch(n);
  if (m != null) {
    final v = int.tryParse(m.group(1)!);
    if (v != null && v > 0) return v;
  }
  const days = {
    'اثنين': 1,
    'تلاتاء': 2,
    'اربعاء': 3,
    'خميس': 4,
    'جمعه': 5,
    'سبت': 6,
    'احد': 7
  };
  for (final e in days.entries) {
    if (n.contains(e.key)) return e.value;
  }
  return null;
}
