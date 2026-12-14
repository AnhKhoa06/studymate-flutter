import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/group/data/group_repository.dart';
import 'package:studymate/features/group/data/models/study_group.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late GroupRepository groupRepo;

  Future<void> seedUser({
    required String id,
    required String email,
    required String fullName,
    String role = AppConstants.roleStudent,
  }) async {
    await db.insert('users', {
      'id': id,
      'email': email,
      'password_hash': 'hash',
      'password_salt': 'salt',
      'full_name': fullName,
      'role': role,
      'created_at': DateTime(2026, 12, 14).toIso8601String(),
    });
  }

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    groupRepo = GroupRepository(database: db);

    await seedUser(
      id: 'u_leader',
      email: 'leader@studymate.edu.vn',
      fullName: 'Trần Ngọc Huy',
    );
    await seedUser(
      id: 'u_member1',
      email: 'member1@studymate.edu.vn',
      fullName: 'Nguyễn Văn A',
    );
    await seedUser(
      id: 'u_member2',
      email: 'member2@studymate.edu.vn',
      fullName: 'Lê Thị B',
    );
    await seedUser(
      id: 'u_manager',
      email: 'manager@studymate.edu.vn',
      fullName: 'Quản Lý Phòng',
      role: AppConstants.roleManager,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('tạo nhóm học thành công và tự thêm người tạo làm LEADER', () async {
    final group = await groupRepo.createGroup(
      name: 'Nhóm Flutter Tối T3',
      subject: 'Lập trình di động',
      leaderId: 'u_leader',
    );

    expect(group.name, 'Nhóm Flutter Tối T3');
    expect(group.leaderId, 'u_leader');
    expect(group.members.length, 1);
    expect(group.members.first.isLeader, isTrue);
    expect(group.members.first.isAccepted, isTrue);
    expect(group.members.first.email, 'leader@studymate.edu.vn');

    final myGroups = await groupRepo.getGroupsForUser('u_leader');
    expect(myGroups.length, 1);
    expect(myGroups.first.id, group.id);
  });

  test(
    'chặn tạo nhóm khi tên rỗng hoặc tài khoản không phải STUDENT',
    () async {
      await expectLater(
        groupRepo.createGroup(name: '   ', leaderId: 'u_leader'),
        throwsA(isA<GroupException>()),
      );

      await expectLater(
        groupRepo.createGroup(name: 'Nhóm Manager', leaderId: 'u_manager'),
        throwsA(isA<GroupException>()),
      );
    },
  );

  test('luồng mời và chấp nhận lời mời: ẩn email trước khi nhận, hiện email sau khi nhận', () async {
    final group = await groupRepo.createGroup(
      name: 'Nhóm CTDL',
      leaderId: 'u_leader',
    );

    await groupRepo.inviteMember(
      groupId: group.id,
      actorUserId: 'u_leader',
      targetUserId: 'u_member1',
    );

    // Khi đang PENDING, người được mời chưa thấy email thành viên trong nhóm.
    final pendingInvites = await groupRepo.getPendingInvitationsForUser(
      'u_member1',
    );
    expect(pendingInvites.length, 1);
    expect(pendingInvites.first.members.first.email, isNull);

    // Chấp nhận lời mời.
    await groupRepo.acceptInvitation(groupId: group.id, userId: 'u_member1');

    final memberGroups = await groupRepo.getGroupsForUser('u_member1');
    expect(memberGroups.length, 1);
    expect(memberGroups.first.acceptedMembers.length, 2);
    expect(
      memberGroups.first.acceptedMembers.map((m) => m.email),
      containsAll(['leader@studymate.edu.vn', 'member1@studymate.edu.vn']),
    );
    expect(await groupRepo.getPendingInvitationsForUser('u_member1'), isEmpty);
  });

  test('từ chối lời mời và trưởng nhóm có thể mời lại sau đó', () async {
    final group = await groupRepo.createGroup(
      name: 'Nhóm CSDL',
      leaderId: 'u_leader',
    );

    await groupRepo.inviteMember(
      groupId: group.id,
      actorUserId: 'u_leader',
      targetUserId: 'u_member1',
    );
    await groupRepo.declineInvitation(groupId: group.id, userId: 'u_member1');

    expect(await groupRepo.getPendingInvitationsForUser('u_member1'), isEmpty);
    expect(await groupRepo.getGroupsForUser('u_member1'), isEmpty);

    // Mời lại thành công sau khi đã từ chối.
    await groupRepo.inviteMember(
      groupId: group.id,
      actorUserId: 'u_leader',
      targetUserId: 'u_member1',
    );
    final updated = await groupRepo.getGroupById(
      group.id,
      requesterId: 'u_leader',
    );
    expect(updated?.findMember('u_member1')?.status, GroupMemberStatus.pending);
  });

  test(
    'thành viên thường rời nhóm thành công; trưởng nhóm không được tự rời',
    () async {
      final group = await groupRepo.createGroup(
        name: 'Nhóm Java',
        leaderId: 'u_leader',
      );
      await groupRepo.inviteMember(
        groupId: group.id,
        actorUserId: 'u_leader',
        targetUserId: 'u_member1',
      );
      await groupRepo.acceptInvitation(groupId: group.id, userId: 'u_member1');

      await groupRepo.leaveGroup(groupId: group.id, userId: 'u_member1');
      expect(await groupRepo.getGroupsForUser('u_member1'), isEmpty);

      await expectLater(
        groupRepo.leaveGroup(groupId: group.id, userId: 'u_leader'),
        throwsA(isA<GroupException>()),
      );
    },
  );

  test('kiểm tra phân quyền mời và xóa thành viên ở Repository', () async {
    final group = await groupRepo.createGroup(
      name: 'Nhóm Mạng Máy Tính',
      leaderId: 'u_leader',
    );
    await groupRepo.inviteMember(
      groupId: group.id,
      actorUserId: 'u_leader',
      targetUserId: 'u_member1',
    );
    await groupRepo.acceptInvitation(groupId: group.id, userId: 'u_member1');

    // MEMBER không được phép mời hoặc xóa người khác.
    await expectLater(
      groupRepo.inviteMember(
        groupId: group.id,
        actorUserId: 'u_member1',
        targetUserId: 'u_member2',
      ),
      throwsA(isA<GroupException>()),
    );
    await expectLater(
      groupRepo.removeMember(
        groupId: group.id,
        actorUserId: 'u_member1',
        targetUserId: 'u_leader',
      ),
      throwsA(isA<GroupException>()),
    );

    // LEADER không tự xóa mình, nhưng xóa được u_member1.
    await expectLater(
      groupRepo.removeMember(
        groupId: group.id,
        actorUserId: 'u_leader',
        targetUserId: 'u_leader',
      ),
      throwsA(isA<GroupException>()),
    );

    await groupRepo.removeMember(
      groupId: group.id,
      actorUserId: 'u_leader',
      targetUserId: 'u_member1',
    );
    final updated = await groupRepo.getGroupById(
      group.id,
      requesterId: 'u_leader',
    );
    expect(updated?.members.length, 1);
    expect(updated?.findMember('u_member1'), isNull);
  });
}
