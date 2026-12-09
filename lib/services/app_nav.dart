import 'package:flutter/foundation.dart';

/// تبويبات الشريط السفلي (5 بعد دمج الموردين في «الحسابات»).
enum MainTab { today, chat, memory, accounts, staff }

/// تبويبات شاشة «الحسابات»: «فلوس لينا» (العملاء) أولًا، و«فلوس علينا» (الموردين).
enum AccountsTab { owedToUs, weOwe }

/// طلبات تنقّل بين الشاشات الرئيسية (deep link) من غير push فوق الشيل.
/// كل مستمع بيفتكر آخر رقم طلب شافه (serial)، فنفس الطلب ما يتنفّذش مرتين،
/// والطلب المتكرر لنفس التبويب يشتغل حتى لو المستخدم اتنقل يدويًا.
class AppNav extends ChangeNotifier {
  AppNav._();
  static final AppNav instance = AppNav._();

  MainTab tab = MainTab.today;
  int tabSerial = 0;

  AccountsTab accountsTab = AccountsTab.owedToUs;
  int accountsSerial = 0;

  void openTab(MainTab t) {
    tab = t;
    tabSerial++;
    notifyListeners();
  }

  void openAccounts(AccountsTab t) {
    tab = MainTab.accounts;
    tabSerial++;
    accountsTab = t;
    accountsSerial++;
    notifyListeners();
  }
}
