import 'package:flutter/material.dart';
import '../design/semantic.dart';
import '../design/tokens.dart';
import '../services/app_nav.dart';
import 'receivables_screen.dart';
import 'suppliers_screen.dart';

/// «الحسابات»: تبويبين في شاشة واحدة بتنقّل حر.
///  - «فلوس لينا» (العملاء) أولًا (على اليمين في RTL).
///  - «فلوس علينا» (الموردين).
/// بتعيد استخدام شاشتي المستحقات والموردين زي ما هم (ولسه شغالين لوحدهم).
class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  int _seenSerial = AppNav.instance.accountsSerial;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 2,
      vsync: this,
      initialIndex: AppNav.instance.accountsTab.index,
    );
    AppNav.instance.addListener(_onNav);
  }

  void _onNav() {
    final nav = AppNav.instance;
    if (nav.accountsSerial == _seenSerial) return;
    _seenSerial = nav.accountsSerial;
    if (mounted) _tabs.animateTo(nav.accountsTab.index);
  }

  @override
  void dispose() {
    AppNav.instance.removeListener(_onNav);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final owed = AppSemantic.of(AppMeaning.owedToUs);
    final we = AppSemantic.of(AppMeaning.weOwe);
    return Column(
      children: [
        Material(
          color: AppColors.surface,
          child: TabBar(
            controller: _tabs,
            tabs: [
              Tab(
                key: const ValueKey('accounts-tab-owed'),
                icon: Icon(owed.icon, size: AppIconSize.md),
                text: 'فلوس لينا',
              ),
              Tab(
                key: const ValueKey('accounts-tab-we-owe'),
                icon: Icon(we.icon, size: AppIconSize.md),
                text: 'فلوس علينا',
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: const [
              ReceivablesScreen(key: ValueKey('accounts-receivables')),
              SuppliersScreen(key: ValueKey('accounts-suppliers')),
            ],
          ),
        ),
      ],
    );
  }
}
