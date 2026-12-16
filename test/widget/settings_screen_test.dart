import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/constants/storage_keys.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';
import 'package:quizrena/views/screens/settings/settings_screen.dart';
import 'package:quizrena/views/widgets/profile_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpWithProviders(
    WidgetTester tester, {
      required Widget child,
      required SettingsViewModel settingsViewModel,
      ThemeViewModel? themeViewModel,
      ThemeData? theme,
    }) async {
  tester.view.physicalSize = const Size(420, 860);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsViewModel>.value(
          value: settingsViewModel,
        ),
        ChangeNotifierProvider<ThemeViewModel>.value(
          value: themeViewModel ?? ThemeViewModel(),
        ),
      ],
      child: MaterialApp(theme: theme ?? AppTheme.lightTheme, home: child),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('toggling Auto-read questions updates viewmodel and persists', (
      WidgetTester tester,
      ) async {
    final SettingsViewModel settings = SettingsViewModel();

    await _pumpWithProviders(
      tester,
      child: const SettingsScreen(),
      settingsViewModel: settings,
    );

    final Finder autoReadTile = find.widgetWithText(
      SwitchListTile,
      'Auto-read questions',
    );
    expect(tester.widget<SwitchListTile>(autoReadTile).value, isTrue);

    await tester.tap(autoReadTile);
    await tester.pump();

    expect(settings.autoReadQuestions, isFalse);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(StorageKeys.autoReadQuestions), isFalse);
  });

  testWidgets('builds cleanly in dark theme', (WidgetTester tester) async {
    final SettingsViewModel settings = SettingsViewModel();

    await _pumpWithProviders(
      tester,
      child: const SettingsScreen(),
      settingsViewModel: settings,
      theme: AppTheme.darkTheme,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Auto-read questions'), findsOneWidget);
  });

  testWidgets('HomeScreen settings icon opens SettingsScreen', (
      WidgetTester tester,
      ) async {
    final SettingsViewModel settings = SettingsViewModel();

    await _pumpWithProviders(
      tester,
      child: const HomeScreen(),
      settingsViewModel: settings,
    );

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('ProfileTab settings entry opens SettingsScreen', (
      WidgetTester tester,
      ) async {
    final SettingsViewModel settings = SettingsViewModel();

    await _pumpWithProviders(
      tester,
      child: const Scaffold(body: ProfileTab()),
      settingsViewModel: settings,
    );

    await tester.scrollUntilVisible(find.text('Settings'), 200);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
  });
}