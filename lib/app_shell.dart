import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'design/app_theme.dart';
import 'design/strings.dart';

/// إعداد MaterialApp في مكان واحد (وبيتختبر بـ widget test).
///
/// ليه `locale` + الـdelegates + `builder`؟ الـDirectionality اللي كان ملفوف
/// حوالين `home` بس مابيوصلش للشاشات اللي بتتفتح بـpush ولا للحوارات ولا
/// الـbottom sheets ولا الـpickers (الـNavigator فوق `home`)، فكانت بتاخد
/// الاتجاه من لغة الجهاز. هنا الاتجاه بيتحدد مرة واحدة فوق الـNavigator.
MaterialApp buildManagerMaterialApp({
  required Widget home,
  ThemeMode themeMode = ThemeMode.system,
}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      title: L.t('app_title'),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: L.locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: L.direction,
        child: child ?? const SizedBox.shrink(),
      ),
      home: home,
    );
