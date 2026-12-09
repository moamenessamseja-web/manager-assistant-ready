import 'package:flutter/material.dart';
import 'chat_screen.dart';
import 'today_screen.dart';
import 'memory_screen.dart';
import 'staff_screen.dart';
import 'rules_screen.dart';
import 'brief_screen.dart';
import 'accounts_screen.dart';
import 'settings_screen.dart';
import 'notification_debug_screen.dart';
import '../design/tokens.dart';
import '../design/app_theme.dart';
import '../services/app_nav.dart';
import '../services/app_state.dart';
import '../services/storage_service.dart';
import '../design/brand.dart';
import '../design/strings.dart';
import 'instructions_screen.dart';
import 'shortages_screen.dart';
import 'shifts_screen.dart';
import 'backup_screen.dart';
import 'audit_log_screen.dart';
import 'cafe_logo_image.dart';
import '../services/cafe_profile_service.dart';

/// Premium Main Shell — 5-tab bottom navigation (الموردين دخلوا في «الحسابات»)
/// يستمع لـ AppState عشان يبني كل الشاشات من جديد بأحدث بيانات
/// عند أي تعديل — بدون ما المستخدم يقفل التطبيق.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  int _seenNavSerial = AppNav.instance.tabSerial;

  @override
  void initState() {
    super.initState();
    AppState.instance.addListener(_onAppStateChanged);
    AppNav.instance.addListener(_onNav);
  }

  @override
  void dispose() {
    AppNav.instance.removeListener(_onNav);
    AppState.instance.removeListener(_onAppStateChanged);
    super.dispose();
  }

  /// deep link من أي شاشة (مثل كروت «لك برّه» / «عليك» في Today).
  void _onNav() {
    final nav = AppNav.instance;
    if (nav.tabSerial == _seenNavSerial) return;
    _seenNavSerial = nav.tabSerial;
    if (mounted) setState(() => _index = nav.tab.index);
  }

  void _onAppStateChanged() {
    if (mounted) setState(() {});
  }

  // Tab destinations — 5 screens بنفس ترتيب MainTab (تُترجم حسب اللغة §6)
  List<(String, IconData, IconData, IconData)> get _destinations => [
        (L.t('nav_today'), Icons.today_outlined, Icons.today, Icons.today),
        (
          L.t('nav_chat'),
          Icons.chat_bubble_outline,
          Icons.chat_bubble,
          Icons.chat_bubble
        ),
        (
          L.t('nav_memory'),
          Icons.psychology_outlined,
          Icons.psychology,
          Icons.psychology
        ),
        (
          L.t('nav_receivables'),
          Icons.request_quote_outlined,
          Icons.request_quote,
          Icons.request_quote
        ),
        (L.t('nav_staff'), Icons.people_outline, Icons.people, Icons.people),
      ];

  // Secondary screens (from drawer)
  List<String> get _secondaryTitles => [
        L.t('sec_rules'),
        L.t('sec_brief'),
        L.t('sec_shortages'),
        L.t('sec_shifts'),
        L.t('sec_backup'),
        L.t('sec_audit'),
        L.t('sec_settings'),
        L.t('sec_help'),
      ];
  static const _secondaryIcons = [
    Icons.rule,
    Icons.insights,
    Icons.shopping_basket_outlined,
    Icons.point_of_sale,
    Icons.backup_outlined,
    Icons.history,
    Icons.settings,
    Icons.help_outline
  ];

  @override
  Widget build(BuildContext context) {
    final screens = [
      TodayScreen(key: const ValueKey('tab-today')),
      ChatScreen(key: const ValueKey('tab-chat')),
      MemoryScreen(key: const ValueKey('tab-memory')),
      AccountsScreen(key: const ValueKey('tab-accounts')),
      StaffScreen(key: const ValueKey('tab-staff')),
    ];

    return Scaffold(
      appBar: _buildAppBar(),
      drawer: _buildDrawer(),
      body: IndexedStack(
        index: _index,
        children: screens,
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    String title;
    switch (_index) {
      case 0:
        title = 'القائمة';
        break;
      case 1:
        title = 'كلم المساعد';
        break;
      case 2:
        title = 'الدفتر';
        break;
      case 3:
        title = 'الحسابات';
        break;
      case 4:
        title = 'الموظفين';
        break;
      default:
        title = CafeProfileService.displayName;
    }

    return AppBar(
      title: Text(title),
      leading: Builder(
        builder: (context) => IconButton(
          icon: const Icon(Icons.menu, size: AppIconSize.lg),
          onPressed: () => Scaffold.of(context).openDrawer(),
          tooltip: 'القائمة',
        ),
      ),
      actions: [
        // Notification bell
        _HeaderNotificationBell(),
        const SizedBox(width: AppSpace.x1),
      ],
    );
  }

  Widget _buildDrawer() {
    final secondary = [
      RulesScreen(key: const ValueKey('sec-rules')),
      BriefScreen(key: const ValueKey('sec-brief')),
      ShortagesScreen(key: const ValueKey('sec-shortages')),
      ShiftsScreen(key: const ValueKey('sec-shifts')),
      BackupScreen(key: const ValueKey('sec-backup')),
      AuditLogScreen(key: const ValueKey('sec-audit')),
      SettingsScreen(key: const ValueKey('sec-settings')),
      InstructionsScreen(key: const ValueKey('sec-help')),
    ];

    return Drawer(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.horizontal(right: Radius.circular(AppRadius.xl)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.x6,
                AppSpace.x6,
                AppSpace.x6,
                AppSpace.x4,
              ),
              decoration: const BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.horizontal(
                  right: Radius.circular(AppRadius.xl),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: const CafeLogoImage(
                      fallback: Icons.business_center,
                      color: Colors.white,
                      size: AppIconSize.lg,
                    ),
                  ),
                  const SizedBox(height: AppSpace.x3),
                  CafeNameText(
                    maxLines: 2,
                    style:
                        AppText.h1.copyWith(color: Colors.white, fontSize: 20),
                  ),
                  const SizedBox(height: AppSpace.x1),
                  Text(
                    'لوحة تحكم الأعمال',
                    style: AppText.body.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpace.x2),
            // Primary nav is shown in bottom bar — drawer is for secondary
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.x4,
                AppSpace.x3,
                AppSpace.x4,
                AppSpace.x2,
              ),
              child: Text(
                'أدوات',
                style: AppText.caption.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),

            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  for (var i = 0; i < secondary.length; i++)
                    _DrawerItem(
                      icon: _secondaryIcons[i],
                      label: _secondaryTitles[i],
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => secondary[i]),
                        );
                      },
                    ),
                ],
              ),
            ),

            // Footer
            Container(
              padding: const EdgeInsets.all(AppSpace.x4),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppColors.border, width: 0.5),
                ),
              ),
              child: Text(
                AppBrand.signature,
                style: AppText.caption,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < _destinations.length; i++)
                Expanded(
                  child: _NavItem(
                    label: _destinations[i].$1,
                    icon: _destinations[i].$2,
                    selectedIcon: _destinations[i].$3,
                    isSelected: _index == i,
                    onTap: () => setState(() => _index = i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Premium navigation item
class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.symmetric(
                  horizontal: isSelected ? AppSpace.x3 : 0,
                  vertical: AppSpace.x1,
                ),
                decoration: BoxDecoration(
                  color:
                      isSelected ? AppColors.primaryTint : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Icon(
                  isSelected ? selectedIcon : icon,
                  size: AppIconSize.lg,
                  color:
                      isSelected ? AppColors.primary : AppColors.textDisabled,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color:
                      isSelected ? AppColors.primary : AppColors.textHint,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Notification bell in app bar header
class _HeaderNotificationBell extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final broken = StorageService.reminders()
            .where((r) => r.status != 'scheduled' && r.status != 'cancelled')
            .length;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const NotificationDebugScreen(),
              ),
            ),
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.x2),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(
                    Icons.notifications_outlined,
                    size: AppIconSize.lg,
                  ),
                  if (broken > 0)
                    PositionedDirectional(
                      top: -2,
                      end: -2,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.surface,
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '$broken',
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Drawer menu item
class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, size: AppIconSize.md, color: AppColors.textSecondary),
      title: Text(label, style: AppText.body),
      trailing: const Icon(Icons.arrow_forward,
          size: 16, color: AppColors.textDisabled),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x4,
        vertical: AppSpace.x1,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    );
  }
}
