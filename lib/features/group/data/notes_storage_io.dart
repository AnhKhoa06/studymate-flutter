import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'notes_storage.dart';

/// Hàm cung cấp thư mục gốc để lưu file ghi chú (cho phép override khi test).
typedef NotesDirectoryProvider = Future<Directory> Function();

/// Cài đặt [NotesStorage] cho nền tảng hỗ trợ `dart:io`, lưu tại `notes/group_<id>.txt`.
class NotesStorageIo implements NotesStorage {
  NotesStorageIo({NotesDirectoryProvider? directoryProvider})
    : _directoryProvider =
          directoryProvider ?? getApplicationDocumentsDirectory;

  final NotesDirectoryProvider _directoryProvider;

  Future<File> _resolveNoteFile(String groupId) async {
    final safeId = validateNotesGroupId(groupId);
    final baseDir = await _directoryProvider();
    final notesDir = Directory(p.join(baseDir.path, 'notes'));
    return File(p.join(notesDir.path, 'group_$safeId.txt'));
  }

  @override
  Future<String> readNote(String groupId) async {
    final file = await _resolveNoteFile(groupId);
    if (!await file.exists()) {
      return '';
    }
    return file.readAsString();
  }

  @override
  Future<void> writeNote(String groupId, String content) async {
    final file = await _resolveNoteFile(groupId);
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  @override
  Future<void> deleteNote(String groupId) async {
    final file = await _resolveNoteFile(groupId);
    if (await file.exists()) {
      await file.delete();
    }
  }
}

/// Tạo [NotesStorageIo] cho nền tảng hỗ trợ `dart:io`.
NotesStorage createPlatformNotesStorage() => NotesStorageIo();
