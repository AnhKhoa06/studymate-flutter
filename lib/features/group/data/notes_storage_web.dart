import 'package:shared_preferences/shared_preferences.dart';

import 'notes_storage.dart';

/// Hàm cung cấp [SharedPreferences] (cho phép override khi test).
typedef SharedPreferencesProvider = Future<SharedPreferences> Function();

/// Cài đặt [NotesStorage] cho nền tảng Web, lưu vào `shared_preferences` với khóa `notes_group_<id>`.
class NotesStorageWeb implements NotesStorage {
  NotesStorageWeb({SharedPreferencesProvider? preferencesProvider})
    : _preferencesProvider =
          preferencesProvider ?? SharedPreferences.getInstance;

  final SharedPreferencesProvider _preferencesProvider;

  String _buildKey(String groupId) {
    final safeId = validateNotesGroupId(groupId);
    return 'notes_group_$safeId';
  }

  @override
  Future<String> readNote(String groupId) async {
    final prefs = await _preferencesProvider();
    return prefs.getString(_buildKey(groupId)) ?? '';
  }

  @override
  Future<void> writeNote(String groupId, String content) async {
    final prefs = await _preferencesProvider();
    await prefs.setString(_buildKey(groupId), content);
  }

  @override
  Future<void> deleteNote(String groupId) async {
    final prefs = await _preferencesProvider();
    await prefs.remove(_buildKey(groupId));
  }
}

/// Tạo [NotesStorageWeb] cho nền tảng Web.
NotesStorage createPlatformNotesStorage() => NotesStorageWeb();
