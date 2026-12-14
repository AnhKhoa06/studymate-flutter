import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studymate/features/group/data/notes_storage.dart';
import 'package:studymate/features/group/data/notes_storage_io.dart';
import 'package:studymate/features/group/data/notes_storage_web.dart';

void main() {
  group('NotesStorage conditional import', () {
    test('createNotesStorage() trả về NotesStorageIo trên môi trường VM', () {
      final storage = createNotesStorage();
      expect(storage, isA<NotesStorageIo>());
    });
  });

  group('NotesStorageIo', () {
    late Directory tempDir;
    late NotesStorageIo storage;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('studymate_notes_test_');
      storage = NotesStorageIo(directoryProvider: () async => tempDir);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('đọc ghi chú chưa tồn tại trả về chuỗi rỗng', () async {
      final content = await storage.readNote('group-1');
      expect(content, isEmpty);
    });

    test('ghi và đọc lại đúng file notes/group_<id>.txt', () async {
      const expected = 'Ôn tập chương 3: State & Provider';
      await storage.writeNote('group-1', expected);

      final expectedFile = File(
        p.join(tempDir.path, 'notes', 'group_group-1.txt'),
      );
      expect(await expectedFile.exists(), isTrue);
      expect(await storage.readNote('group-1'), expected);
    });

    test('xóa ghi chú xóa file và đọc lại trả về rỗng', () async {
      await storage.writeNote('group-2', 'Nội dung tạm');
      await storage.deleteNote('group-2');

      expect(await storage.readNote('group-2'), isEmpty);
    });

    test('từ chối mã nhóm chứa ký tự điều hướng thư mục', () async {
      expect(() => storage.writeNote('../secret', 'hack'), throwsArgumentError);
      expect(() => storage.readNote(''), throwsArgumentError);
    });
  });

  group('NotesStorageWeb', () {
    late NotesStorageWeb storage;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      storage = NotesStorageWeb();
    });

    test('đọc, ghi và xóa ghi chú qua shared_preferences với khóa notes_group_<id>', () async {
      expect(await storage.readNote('group-1'), isEmpty);

      await storage.writeNote('group-1', 'Ghi chú trên Chrome');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('notes_group_group-1'), 'Ghi chú trên Chrome');
      expect(await storage.readNote('group-1'), 'Ghi chú trên Chrome');

      await storage.deleteNote('group-1');
      expect(await storage.readNote('group-1'), isEmpty);
    });
  });
}
