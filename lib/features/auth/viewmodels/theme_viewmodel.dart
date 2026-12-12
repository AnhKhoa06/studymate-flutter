import 'package:flutter/foundation.dart';

import '../../../core/services/preferences_service.dart';

/// ViewModel quản lý chế độ sáng/tối dùng chung toàn ứng dụng.
class ThemeViewModel extends ChangeNotifier {
  ThemeViewModel(this._prefs) : _isDarkMode = _prefs.isDarkMode();

  final PreferencesService _prefs;
  bool _isDarkMode;

  bool get isDarkMode => _isDarkMode;

  /// Đảo ngược chế độ sáng/tối hiện tại và lưu vào shared_preferences.
  Future<void> toggleTheme() {
    return setDarkMode(!_isDarkMode);
  }

  /// Cập nhật chế độ sáng/tối và thông báo cho các widget đang lắng nghe.
  Future<void> setDarkMode(bool value) async {
    if (_isDarkMode == value) return;
    _isDarkMode = value;
    notifyListeners();
    await _prefs.setDarkMode(value);
  }
}
