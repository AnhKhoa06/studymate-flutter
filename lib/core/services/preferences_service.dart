import 'package:shared_preferences/shared_preferences.dart';

/// Dịch vụ lưu trữ dữ liệu key-value cục bộ bằng shared_preferences.
class PreferencesService {
  PreferencesService(this._prefs);

  static const String _keyCurrentUserId = 'current_user_id';
  static const String _keyIsDarkMode = 'is_dark_mode';
  static const String _keyLastSyncAt = 'last_sync_at';

  final SharedPreferences _prefs;

  /// Khởi tạo instance PreferencesService từ SharedPreferences mặc định.
  static Future<PreferencesService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesService(prefs);
  }

  /// Lấy id người dùng đang đăng nhập (null nếu chưa đăng nhập).
  String? getCurrentUserId() {
    final userId = _prefs.getString(_keyCurrentUserId);
    if (userId == null || userId.isEmpty) {
      return null;
    }
    return userId;
  }

  /// Lưu id người dùng đang đăng nhập.
  Future<bool> setCurrentUserId(String userId) {
    return _prefs.setString(_keyCurrentUserId, userId);
  }

  /// Xóa phiên đăng nhập hiện tại khi đăng xuất.
  Future<bool> clearCurrentUserId() {
    return _prefs.remove(_keyCurrentUserId);
  }

  /// Đọc trạng thái giao diện tối (mặc định false - giao diện sáng).
  bool isDarkMode() {
    return _prefs.getBool(_keyIsDarkMode) ?? false;
  }

  /// Lưu lựa chọn giao diện sáng/tối.
  Future<bool> setDarkMode(bool isDark) {
    return _prefs.setBool(_keyIsDarkMode, isDark);
  }

  /// Lấy thời điểm đồng bộ danh mục mẫu gần nhất.
  DateTime? getLastSyncAt() {
    final raw = _prefs.getString(_keyLastSyncAt);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw);
  }

  /// Lưu thời điểm đồng bộ danh mục mẫu gần nhất (chuẩn ISO-8601).
  Future<bool> setLastSyncAt(DateTime timestamp) {
    return _prefs.setString(_keyLastSyncAt, timestamp.toIso8601String());
  }

  /// Xóa dấu thời gian đồng bộ gần nhất.
  Future<bool> clearLastSyncAt() {
    return _prefs.remove(_keyLastSyncAt);
  }
}
