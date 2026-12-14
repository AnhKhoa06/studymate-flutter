import 'notes_storage_web.dart' if (dart.library.io) 'notes_storage_io.dart';

/// Giao diện lưu trữ ghi chú buổi học của nhóm theo mã nhóm.
abstract class NotesStorage {
  /// Đọc nội dung ghi chú của nhóm [groupId]; trả về chuỗi rỗng nếu chưa có.
  Future<String> readNote(String groupId);

  /// Ghi đè nội dung ghi chú cho nhóm [groupId].
  Future<void> writeNote(String groupId, String content);

  /// Xóa ghi chú của nhóm [groupId] nếu tồn tại.
  Future<void> deleteNote(String groupId);
}

/// Tạo đối tượng [NotesStorage] phù hợp với nền tảng hiện tại (io hoặc web).
NotesStorage createNotesStorage() => createPlatformNotesStorage();

/// Kiểm tra mã nhóm hợp lệ, tránh ký tự điều hướng thư mục khi tạo tên file/khóa.
String validateNotesGroupId(String groupId) {
  final trimmed = groupId.trim();
  if (trimmed.isEmpty ||
      trimmed.contains('..') ||
      trimmed.contains('/') ||
      trimmed.contains('\\')) {
    throw ArgumentError.value(groupId, 'groupId', 'Mã nhóm không hợp lệ.');
  }
  return trimmed;
}
