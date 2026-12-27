import 'package:sqflite/sqflite.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/database_helper.dart';
import '../../auth/data/models/user_profile.dart';
import 'models/study_group.dart';

/// Lỗi nghiệp vụ khi thao tác nhóm học và lời mời.
class GroupException implements Exception {
  const GroupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Repository thao tác bảng `study_groups` và `group_members` trong SQLite.
class GroupRepository {
  GroupRepository({this.database});

  final Database? database;
  static int _idSequence = 0;

  Future<Database> get _db async =>
      database ?? await DatabaseHelper.instance.database;

  String _nextGroupId() {
    _idSequence += 1;
    return 'grp_${DateTime.now().microsecondsSinceEpoch}_$_idSequence';
  }

  /// Tạo nhóm học mới và tự động thêm [leaderId] làm trưởng nhóm (`LEADER`).
  Future<StudyGroup> createGroup({
    required String name,
    String subject = '',
    required String leaderId,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const GroupException('Tên nhóm học không được để trống.');
    }

    final db = await _db;
    final leaderRows = await db.query(
      'users',
      columns: ['id', 'role'],
      where: 'id = ?',
      whereArgs: [leaderId],
      limit: 1,
    );
    if (leaderRows.isEmpty) {
      throw const GroupException('Không tìm thấy tài khoản trưởng nhóm.');
    }
    if (leaderRows.first['role'] != AppConstants.roleStudent) {
      throw const GroupException('Chỉ sinh viên mới có thể tạo nhóm học.');
    }

    final groupId = _nextGroupId();
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      await txn.insert('study_groups', {
        'id': groupId,
        'name': trimmedName,
        'subject': subject.trim(),
        'leader_id': leaderId,
        'created_at': nowIso,
      });

      await txn.insert('group_members', {
        'group_id': groupId,
        'user_id': leaderId,
        'role': AppConstants.groupRoleLeader,
        'status': GroupMemberStatus.accepted,
        'joined_at': nowIso,
      });
    });

    final created = await getGroupById(groupId, requesterId: leaderId);
    if (created == null) {
      throw const GroupException('Không thể tải thông tin nhóm vừa tạo.');
    }
    return created;
  }

  /// Lấy danh sách các nhóm mà [userId] đã tham gia (`ACCEPTED`).
  Future<List<StudyGroup>> getGroupsForUser(String userId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT sg.*
      FROM study_groups sg
      INNER JOIN group_members gm ON gm.group_id = sg.id
      WHERE gm.user_id = ? AND gm.status = ?
      ORDER BY sg.created_at DESC
      ''',
      [userId, GroupMemberStatus.accepted],
    );

    final groups = <StudyGroup>[];
    for (final row in rows) {
      final groupId = row['id'] as String;
      final members = await _loadMembersForGroup(
        db,
        groupId,
        includeAcceptedEmails: true,
      );
      groups.add(StudyGroup.fromMap(row, members: members));
    }
    return groups;
  }

  /// Lấy danh sách lời mời vào nhóm đang chờ (`PENDING`) của [userId].
  Future<List<StudyGroup>> getPendingInvitationsForUser(String userId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT sg.*
      FROM study_groups sg
      INNER JOIN group_members gm ON gm.group_id = sg.id
      WHERE gm.user_id = ? AND gm.status = ?
      ORDER BY gm.joined_at DESC
      ''',
      [userId, GroupMemberStatus.pending],
    );

    final groups = <StudyGroup>[];
    for (final row in rows) {
      final groupId = row['id'] as String;
      // Chưa chấp nhận lời mời nên không hiển thị email thành viên trong nhóm.
      final members = await _loadMembersForGroup(
        db,
        groupId,
        includeAcceptedEmails: false,
      );
      groups.add(StudyGroup.fromMap(row, members: members));
    }
    return groups;
  }

  /// Lấy chi tiết một nhóm theo [groupId]. Chỉ hiện email nếu [requesterId] đã vào nhóm.
  Future<StudyGroup?> getGroupById(
    String groupId, {
    String? requesterId,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'study_groups',
      where: 'id = ?',
      whereArgs: [groupId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }

    var canViewEmails = false;
    if (requesterId != null) {
      final membership = await db.query(
        'group_members',
        columns: ['status'],
        where: 'group_id = ? AND user_id = ?',
        whereArgs: [groupId, requesterId],
        limit: 1,
      );
      canViewEmails =
          membership.isNotEmpty &&
          membership.first['status'] == GroupMemberStatus.accepted;
    }

    final members = await _loadMembersForGroup(
      db,
      groupId,
      includeAcceptedEmails: canViewEmails,
    );
    return StudyGroup.fromMap(rows.first, members: members);
  }

  /// Trưởng nhóm mời sinh viên [targetUserId] vào nhóm [groupId].
  Future<void> inviteMember({
    required String groupId,
    required String actorUserId,
    required String targetUserId,
  }) async {
    final group = await getGroupById(groupId, requesterId: actorUserId);
    if (group == null) {
      throw const GroupException('Không tìm thấy nhóm học.');
    }
    if (!group.isLeader(actorUserId)) {
      throw const GroupException(
        'Chỉ trưởng nhóm mới có quyền mời thành viên.',
      );
    }
    if (actorUserId == targetUserId) {
      throw const GroupException('Không thể tự mời chính mình vào nhóm.');
    }

    final db = await _db;
    final targetUserRows = await db.query(
      'users',
      columns: ['id', 'role'],
      where: 'id = ?',
      whereArgs: [targetUserId],
      limit: 1,
    );
    if (targetUserRows.isEmpty ||
        targetUserRows.first['role'] != AppConstants.roleStudent) {
      throw const GroupException('Không tìm thấy sinh viên được mời.');
    }

    final existing = group.findMember(targetUserId);
    if (existing != null) {
      if (existing.isAccepted) {
        throw const GroupException('Sinh viên này đã là thành viên của nhóm.');
      }
      if (existing.isPending) {
        throw const GroupException(
          'Đã gửi lời mời cho sinh viên này trước đó.',
        );
      }
      // Nếu trước đó đã từ chối thì cập nhật lại trạng thái PENDING.
      await db.update(
        'group_members',
        {
          'status': GroupMemberStatus.pending,
          'joined_at': DateTime.now().toIso8601String(),
        },
        where: 'group_id = ? AND user_id = ?',
        whereArgs: [groupId, targetUserId],
      );
      return;
    }

    await db.insert('group_members', {
      'group_id': groupId,
      'user_id': targetUserId,
      'role': AppConstants.groupRoleMember,
      'status': GroupMemberStatus.pending,
      'joined_at': DateTime.now().toIso8601String(),
    });
  }

  /// Sinh viên [userId] chấp nhận lời mời tham gia nhóm [groupId].
  Future<void> acceptInvitation({
    required String groupId,
    required String userId,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'group_members',
      where: 'group_id = ? AND user_id = ?',
      whereArgs: [groupId, userId],
      limit: 1,
    );
    if (rows.isEmpty || rows.first['status'] != GroupMemberStatus.pending) {
      throw const GroupException('Không tìm thấy lời mời đang chờ xử lý.');
    }

    await db.update(
      'group_members',
      {
        'status': GroupMemberStatus.accepted,
        'joined_at': DateTime.now().toIso8601String(),
      },
      where: 'group_id = ? AND user_id = ?',
      whereArgs: [groupId, userId],
    );
  }

  /// Sinh viên [userId] từ chối lời mời tham gia nhóm [groupId].
  Future<void> declineInvitation({
    required String groupId,
    required String userId,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'group_members',
      where: 'group_id = ? AND user_id = ?',
      whereArgs: [groupId, userId],
      limit: 1,
    );
    if (rows.isEmpty || rows.first['status'] != GroupMemberStatus.pending) {
      throw const GroupException('Không tìm thấy lời mời đang chờ xử lý.');
    }

    await db.update(
      'group_members',
      {'status': GroupMemberStatus.rejected},
      where: 'group_id = ? AND user_id = ?',
      whereArgs: [groupId, userId],
    );
  }

  /// Thành viên thường [userId] rời khỏi nhóm [groupId].
  Future<void> leaveGroup({
    required String groupId,
    required String userId,
  }) async {
    final group = await getGroupById(groupId, requesterId: userId);
    if (group == null) {
      throw const GroupException('Không tìm thấy nhóm học.');
    }
    if (group.isLeader(userId)) {
      throw const GroupException('Trưởng nhóm không thể tự rời nhóm.');
    }
    if (!group.isAcceptedMember(userId)) {
      throw const GroupException('Bạn không phải thành viên của nhóm này.');
    }

    final db = await _db;
    await db.delete(
      'group_members',
      where: 'group_id = ? AND user_id = ?',
      whereArgs: [groupId, userId],
    );
  }

  /// Trưởng nhóm [actorUserId] xóa thành viên [targetUserId] khỏi nhóm [groupId].
  Future<void> removeMember({
    required String groupId,
    required String actorUserId,
    required String targetUserId,
  }) async {
    final group = await getGroupById(groupId, requesterId: actorUserId);
    if (group == null) {
      throw const GroupException('Không tìm thấy nhóm học.');
    }
    if (!group.isLeader(actorUserId)) {
      throw const GroupException(
        'Chỉ trưởng nhóm mới có quyền xóa thành viên.',
      );
    }
    if (targetUserId == group.leaderId) {
      throw const GroupException('Không thể xóa trưởng nhóm khỏi nhóm.');
    }

    final target = group.findMember(targetUserId);
    if (target == null || target.isRejected) {
      throw const GroupException('Thành viên không tồn tại trong nhóm.');
    }

    final db = await _db;
    await db.delete(
      'group_members',
      where: 'group_id = ? AND user_id = ?',
      whereArgs: [groupId, targetUserId],
    );
  }

  /// Lấy giờ rảnh theo tuần của các thành viên đã tham gia (`ACCEPTED`) trong nhóm.
  Future<Map<String, List<AvailabilitySlot>>> getGroupMemberAvailabilities({
    required String groupId,
    required String requesterId,
  }) async {
    final group = await getGroupById(groupId, requesterId: requesterId);
    if (group == null) {
      throw const GroupException('Không tìm thấy nhóm học.');
    }
    if (!group.isAcceptedMember(requesterId)) {
      throw const GroupException(
        'Bạn cần tham gia nhóm để xem giờ rảnh chung.',
      );
    }

    final acceptedIds = group.acceptedMembers.map((m) => m.userId).toList();
    final result = <String, List<AvailabilitySlot>>{
      for (final id in acceptedIds) id: <AvailabilitySlot>[],
    };
    if (acceptedIds.isEmpty) {
      return result;
    }

    final db = await _db;
    final placeholders = List.filled(acceptedIds.length, '?').join(', ');
    final rows = await db.query(
      'availabilities',
      columns: ['user_id', 'day_of_week', 'slot'],
      where: 'user_id IN ($placeholders)',
      whereArgs: acceptedIds,
      orderBy: 'day_of_week ASC, slot ASC',
    );

    for (final row in rows) {
      final userId = row['user_id'] as String;
      result[userId]?.add(
        AvailabilitySlot(
          dayOfWeek: row['day_of_week'] as int,
          slot: row['slot'] as String,
        ),
      );
    }
    return result;
  }

  Future<List<GroupMember>> _loadMembersForGroup(
    DatabaseExecutor executor,
    String groupId, {
    required bool includeAcceptedEmails,
  }) async {
    final rows = await executor.rawQuery(
      '''
      SELECT gm.id, gm.group_id, gm.user_id, gm.role, gm.status, gm.joined_at,
             u.full_name, u.email
      FROM group_members gm
      INNER JOIN users u ON u.id = gm.user_id
      WHERE gm.group_id = ?
      ORDER BY CASE WHEN gm.role = ? THEN 0 ELSE 1 END, gm.joined_at ASC
      ''',
      [groupId, AppConstants.groupRoleLeader],
    );

    return rows.map((row) {
      final status = row['status'] as String;
      // Chỉ hiển thị email khi người xem đã cùng nhóm và thành viên đã ACCEPTED.
      final visibleEmail =
          includeAcceptedEmails && status == GroupMemberStatus.accepted
          ? row['email'] as String?
          : null;
      return GroupMember.fromMap({...row, 'email': visibleEmail});
    }).toList();
  }
}
