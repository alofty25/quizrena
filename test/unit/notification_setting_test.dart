import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/constants/storage_keys.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('notifications are on by default', () {
    expect(SettingsViewModel().notificationsEnabled, isTrue);
  });

  test('turning notifications off is saved and notifies listeners', () async {
    final SettingsViewModel viewModel = SettingsViewModel();
    int calls = 0;
    viewModel.addListener(() => calls++);

    await viewModel.setNotificationsEnabled(false);

    expect(viewModel.notificationsEnabled, isFalse);
    expect(calls, 1);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(StorageKeys.notificationsEnabled), isFalse);
  });

  test('a saved choice is loaded', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      StorageKeys.notificationsEnabled: false,
    });
    final SettingsViewModel viewModel = SettingsViewModel();

    await viewModel.loadSettings();

    expect(viewModel.notificationsEnabled, isFalse);
  });
}
