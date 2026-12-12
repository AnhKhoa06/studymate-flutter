import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studymate/core/services/preferences_service.dart';
import 'package:studymate/features/auth/viewmodels/theme_viewmodel.dart';

void main() {
  test('ThemeViewModel đọc trạng thái ban đầu, đổi theme và lưu lại', () async {
    SharedPreferences.setMockInitialValues({'is_dark_mode': true});
    final prefs = await PreferencesService.create();
    final vm = ThemeViewModel(prefs);

    expect(vm.isDarkMode, isTrue);

    var notifiedCount = 0;
    vm.addListener(() => notifiedCount++);

    await vm.toggleTheme();
    expect(vm.isDarkMode, isFalse);
    expect(prefs.isDarkMode(), isFalse);
    expect(notifiedCount, 1);

    await vm.setDarkMode(true);
    expect(vm.isDarkMode, isTrue);
    expect(prefs.isDarkMode(), isTrue);
    expect(notifiedCount, 2);
  });
}
