import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manager_assistant/app_shell.dart';
import 'package:manager_assistant/design/semantic.dart';
import 'package:manager_assistant/models/customer.dart';
import 'package:manager_assistant/models/supplier.dart';
import 'package:manager_assistant/screens/accounts_screen.dart';
import 'package:manager_assistant/screens/main_shell.dart';
import 'package:manager_assistant/screens/receivables_screen.dart';
import 'package:manager_assistant/screens/suppliers_screen.dart';
import 'package:manager_assistant/services/app_nav.dart';
import 'package:manager_assistant/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
  }
  await t.pumpAndSettle();
}

void screenSize(WidgetTester tester, {double width = 800}) {
  tester.view.physicalSize = Size(width, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget app(Widget home, {double textScale = 1.0}) => buildManagerMaterialApp(
      home: Builder(
        builder: (ctx) => MediaQuery(
          data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(textScale)),
          child: home,
        ),
      ),
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    AppNav.instance.openTab(MainTab.today);
    AppNav.instance.accountsTab = AccountsTab.owedToUs;
  });

  test('AppNav: كل طلب بيزوّد رقم الطلب (حتى لو نفس التبويب)', () {
    final before = AppNav.instance.accountsSerial;
    AppNav.instance.openAccounts(AccountsTab.weOwe);
    AppNav.instance.openAccounts(AccountsTab.weOwe);
    expect(AppNav.instance.accountsSerial, before + 2);
    expect(AppNav.instance.tab, MainTab.accounts);
    expect(AppNav.instance.accountsTab, AccountsTab.weOwe);
  });

  test('ofBalance: موجب/سالب/صفر', () {
    final s = AppSemantic.ofBalance(10, positive: AppMeaning.owedToUs, negative: AppMeaning.weOwe);
    expect(s.word, 'لك برّه');
    final n = AppSemantic.ofBalance(-10, positive: AppMeaning.owedToUs, negative: AppMeaning.weOwe);
    expect(n.word, 'عليك');
    final z = AppSemantic.ofBalance(0.001, positive: AppMeaning.owedToUs, negative: AppMeaning.weOwe);
    expect(z.word, 'مسدّد');
  });

  group('شاشة الحسابات (تبويبين)', () {
    Future<void> seed(WidgetTester tester) async {
      await tester.runAsync(() async {
        await StorageService.saveCustomer(Customer(id: 'c1', name: 'أبو أحمد', sales: [
          CreditSale(id: 's1', item: 'قهوة', total: 500, date: DateTime.now()),
        ]));
        await StorageService.saveSupplier(
            Supplier(id: 'm1', name: 'مورد البن', itemType: 'بن', totalOwed: 8800));
      });
    }

    testWidgets('«فلوس لينا» أول وعلى اليمين، وكل تبويب يبدأ بكارت الإجمالي', (tester) async {
      screenSize(tester);
      await seed(tester);
      await tester.pumpWidget(app(const Scaffold(body: AccountsScreen())));
      await settle(tester);

      final owed = tester.getCenter(find.text('فلوس لينا'));
      final weOwe = tester.getCenter(find.text('فلوس علينا'));
      expect(owed.dx, greaterThan(weOwe.dx)); // RTL: الأول على اليمين

      expect(find.text('إجمالي فلوس لينا عند العملاء'), findsOneWidget);
      expect(find.textContaining('مبيعات آجلة لم يتم تحصيلها بعد'), findsOneWidget);

      await tester.tap(find.text('فلوس علينا'));
      await settle(tester);
      expect(find.text('إجمالي فلوس علينا للموردين'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('deep link: openAccounts بيبدّل التبويب حتى بعد تنقّل يدوي', (tester) async {
      screenSize(tester);
      await seed(tester);
      await tester.pumpWidget(app(const Scaffold(body: AccountsScreen())));
      await settle(tester);

      AppNav.instance.openAccounts(AccountsTab.weOwe);
      await settle(tester);
      expect(find.text('إجمالي فلوس علينا للموردين'), findsOneWidget);

      await tester.tap(find.text('فلوس لينا')); // تنقّل يدوي
      await settle(tester);
      expect(find.text('إجمالي فلوس لينا عند العملاء'), findsOneWidget);

      AppNav.instance.openAccounts(AccountsTab.weOwe); // نفس الطلب تاني
      await settle(tester);
      expect(find.text('إجمالي فلوس علينا للموردين'), findsOneWidget);
    });

    testWidgets('الشاشتين المستقلتين لسه شغالين لوحدهم', (tester) async {
      screenSize(tester);
      await seed(tester);
      await tester.pumpWidget(app(const ReceivablesScreen()));
      await settle(tester);
      expect(find.text('إجمالي فلوس لينا عند العملاء'), findsOneWidget);
      await tester.pumpWidget(app(const SuppliersScreen()));
      await settle(tester);
      expect(find.text('إجمالي فلوس علينا للموردين'), findsOneWidget);
    });

    testWidgets('عرض ضيق 360dp وخط 1.3× من غير overflow', (tester) async {
      screenSize(tester, width: 360);
      await seed(tester);
      await tester.pumpWidget(app(const Scaffold(body: AccountsScreen()), textScale: 1.3));
      await settle(tester);
      await tester.tap(find.text('فلوس علينا'));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('الشيل (5 تبويبات)', () {
    testWidgets('مفيش تبويب «الموردين» تحت، وكارت «عليك» بيفتح تبويب فلوس علينا', (tester) async {
      screenSize(tester);
      // الشيل بيبني شاشة الشات كمان، وهي بتهيّئ plugin الصوت؛ في الاختبار مفيش
      // implementation فنرجّع «مش متاح» بدل MissingPluginException.
      const stt = MethodChannel('plugin.csdcorp.com/speech_to_text');
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(stt, (call) async => false);
      addTearDown(() => messenger.setMockMethodCallHandler(stt, null));
      await tester.runAsync(() => StorageService.saveSupplier(
          Supplier(id: 'm1', name: 'مورد البن', itemType: 'بن', totalOwed: 8800)));
      await tester.pumpWidget(app(const MainShell()));
      await settle(tester);

      expect(find.text('الحسابات'), findsOneWidget); // تبويب الشريط السفلي
      expect(find.text('الموردين'), findsNothing); // اتشال من الشريط

      await tester.tap(find.text('عليك').first);
      await settle(tester);
      expect(find.text('إجمالي فلوس علينا للموردين'), findsOneWidget);

      AppNav.instance.openTab(MainTab.today);
      await settle(tester);
      await tester.tap(find.text('لك برّه').first);
      await settle(tester);
      expect(find.text('إجمالي فلوس لينا عند العملاء'), findsOneWidget);
    });
  });
}
