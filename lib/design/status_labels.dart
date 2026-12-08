/// نصوص الحالات بالعربي في مكان واحد. ممنوع تظهر قيمة حالة خام بالإنجليزي
/// (مثل `scheduled`) في أي شاشة: كل شاشة بتعدّي الحالة من هنا.
String reminderStatusAr(String status, bool enabled) {
  if (!enabled || status == 'cancelled') return 'متوقف';
  switch (status) {
    case 'created':
      return 'جديد';
    case 'scheduled':
      return 'مجدول';
    case 'delivered':
      return 'وصل';
    case 'permission_required':
      return 'محتاج صلاحية';
    case 'channel_disabled':
      return 'القناة متوقفة';
    case 'schedule_failed':
      return 'فشلت الجدولة';
    default:
      return 'غير معروف';
  }
}

String commitmentStatusAr(String status) {
  switch (status) {
    case 'pending':
      return 'قائم';
    case 'done':
      return 'تم';
    default:
      return 'غير معروف';
  }
}
