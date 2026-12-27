import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/group/data/group_repository.dart';
import 'package:studymate/features/group/data/notes_storage_io.dart';
import 'package:studymate/features/group/viewmodels/group_viewmodel.dart';
import 'package:studymate/features/notification/data/notification_repository.dart';
import 'package:studymate/features/notification/viewmodels/notification_viewmodel.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late Directory tempDir;
  late GroupRepository groupRepo;
  late NotificationRepository notificationRepo;
  late NotificationViewModel notificationVm;
  late GroupViewModel groupVm;

  Future<void> seedUser({
    required String id,
    required String email,
    required String fullName,
    List<AvailabilitySlot> slots = const [],
  }) async {
    await db.insert('users', {
      'id': id,
      'email': email,
      'password_hash': 'hash',
      'password_salt': 'salt',
      'full_name': fullName,
      'role': AppConstants.roleStudent,
      'created_at': DateTime(2026, 12, 27).toIso8601String(),
    });
    for (final slot in slots) {
      await db.insert('availabilities', {
        'user_id': id,
        'day_of_week': slot.dayOfWeek,
        'slot': slot.slot,
      });
    }
  }

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    tempDir = await Directory.systemTemp.createTemp('studymate_group_vm_test_');
    groupRepo = GroupRepository(database: db);
    notificationRepo = NotificationRepository(database: db);
    notificationVm = NotificationViewModel(
      notificationRepository: notificationRepo,
    );
    groupVm = GroupViewModel(
      groupRepository: groupRepo,
      notesStorage: NotesStorageIo(directoryProvider: () async => tempDir),
      notificationViewModel: notificationVm,
    );

    await seedUser(
      id: 'u_huy',
      email: 'huy@studymate.edu.vn',
      fullName: 'Trần Ngọc Huy',
      slots: const [
        AvailabilitySlot(dayOfWeek: 2, slot: '07:00-09:00'),
        AvailabilitySlot(dayOfWeek: 4, slot: '13:00-15:00'),
      ],
    );
    await seedUser(
      id: 'u_ban',
      email: 'ban@studymate.edu.vn',
      fullName: 'Nguyễn Văn Bạn',
      slots: const [
        AvailabilitySlot(dayOfWeek: 2, slot: '07:00-09:00'),
        AvailabilitySlot(dayOfWeek: 6, slot: '15:00-17:00'),
      ],
    );
  });

  tearDown(() async {
    groupVm.dispose();
    notificationVm.dispose();
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('tạo nhóm, mời thành viên (tạo thông báo) và chấp nhận lời mời cập nhật qua notifyListeners', () async {
    var notifyCount = 0;
    groupVm.addListener(() => notifyCount += 1);

    final created = await groupVm.createGroup(
      name: 'Nhóm Ôn Flutter',
      subject: 'Lập trình di động',
      leaderId: 'u_huy',
    );

    expect(created, isNotNull);
    expect(groupVm.groups.length, 1);
    expect(notifyCount, greaterThan(0));

    final invited = await groupVm.inviteMember(
      groupId: created!.id,
      actorUserId: 'u_huy',
      targetUserId: 'u_ban',
    );
    expect(invited, isTrue);

    // Kiểm tra thông báo mời nhóm đã được tạo cho người được mời.
    final notifications = await notificationRepo.getNotificationsForUser(
      'u_ban',
    );
    expect(notifications.length, 1);
    expect(notifications.first.title, 'Lời mời tham gia nhóm');

    // Người được mời tải danh sách và chấp nhận lời mời.
    await groupVm.loadGroups('u_ban');
    expect(groupVm.pendingInvitations.length, 1);
    expect(groupVm.groups, isEmpty);

    final accepted = await groupVm.acceptInvitation(
      groupId: created.id,
      userId: 'u_ban',
    );
    expect(accepted, isTrue);
    expect(groupVm.pendingInvitations, isEmpty);
    expect(groupVm.groups.length, 1);
  });

  test(
    'tải chi tiết nhóm tính đúng giờ rảnh chung và lưu/xóa ghi chú buổi học',
    () async {
      final created = await groupVm.createGroup(
        name: 'Nhóm CSDL',
        leaderId: 'u_huy',
      );
      await groupVm.inviteMember(
        groupId: created!.id,
        actorUserId: 'u_huy',
        targetUserId: 'u_ban',
      );
      await groupVm.acceptInvitation(groupId: created.id, userId: 'u_ban');

      await groupVm.loadGroupDetail(created.id, requesterId: 'u_huy');
      expect(groupVm.commonAvailabilities, [
        const AvailabilitySlot(dayOfWeek: 2, slot: '07:00-09:00'),
      ]);
      expect(groupVm.commonAvailabilitiesByDay[2], ['07:00-09:00']);

      final saved = await groupVm.saveNote(created.id, 'Tuần sau ôn SQLite');
      expect(saved, isTrue);
      expect(groupVm.currentNote, 'Tuần sau ôn SQLite');

      await groupVm.loadGroupDetail(created.id, requesterId: 'u_huy');
      expect(groupVm.currentNote, 'Tuần sau ôn SQLite');

      final deleted = await groupVm.deleteNote(created.id);
      expect(deleted, isTrue);
      expect(groupVm.currentNote, isEmpty);
    },
  );

  test('tạo nhóm với tên rỗng báo lỗi và không tạo nhóm', () async {
    final created = await groupVm.createGroup(name: '   ', leaderId: 'u_huy');

    expect(created, isNull);
    expect(groupVm.error, 'Tên nhóm học không được để trống.');
    expect(groupVm.groups, isEmpty);
  });
}
