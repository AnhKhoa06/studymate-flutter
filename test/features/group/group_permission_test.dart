import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/features/group/data/models/study_group.dart';
import 'package:studymate/features/notification/data/models/app_notification.dart';

void main() {
  final now = DateTime(2026, 12, 14, 9, 0);

  StudyGroup buildSampleGroup() {
    return StudyGroup(
      id: 'group-1',
      name: 'Nhóm Flutter Nâng Cao',
      subject: 'Lập trình di động',
      leaderId: 'user-leader',
      createdAt: now,
      members: [
        GroupMember(
          id: 1,
          groupId: 'group-1',
          userId: 'user-leader',
          role: AppConstants.groupRoleLeader,
          status: GroupMemberStatus.accepted,
          joinedAt: now,
          fullName: 'Trần Ngọc Huy',
          email: 'huy@example.com',
        ),
        GroupMember(
          id: 2,
          groupId: 'group-1',
          userId: 'user-member',
          role: AppConstants.groupRoleMember,
          status: GroupMemberStatus.accepted,
          joinedAt: now,
          fullName: 'Nguyễn Văn A',
          email: 'a@example.com',
        ),
        GroupMember(
          id: 3,
          groupId: 'group-1',
          userId: 'user-pending',
          role: AppConstants.groupRoleMember,
          status: GroupMemberStatus.pending,
          joinedAt: now,
        ),
        GroupMember(
          id: 4,
          groupId: 'group-1',
          userId: 'user-rejected',
          role: AppConstants.groupRoleMember,
          status: GroupMemberStatus.rejected,
          joinedAt: now,
        ),
      ],
    );
  }

  group('StudyGroup & GroupMember permissions', () {
    test('LEADER được phép mời người ngoài hoặc người đã từ chối', () {
      final group = buildSampleGroup();

      expect(group.canInvite('user-leader', 'user-outsider'), isTrue);
      expect(group.canInvite('user-leader', 'user-rejected'), isTrue);
    });

    test('LEADER không thể tự mời mình, người đã vào hoặc đang chờ', () {
      final group = buildSampleGroup();

      expect(group.canInvite('user-leader', 'user-leader'), isFalse);
      expect(group.canInvite('user-leader', 'user-member'), isFalse);
      expect(group.canInvite('user-leader', 'user-pending'), isFalse);
    });

    test('MEMBER không có quyền mời người khác vào nhóm', () {
      final group = buildSampleGroup();

      expect(group.canInvite('user-member', 'user-outsider'), isFalse);
      expect(group.canInvite('user-pending', 'user-outsider'), isFalse);
    });

    test('LEADER xóa được thành viên thường nhưng không tự xóa chính mình', () {
      final group = buildSampleGroup();

      expect(group.canRemoveMember('user-leader', 'user-member'), isTrue);
      expect(group.canRemoveMember('user-leader', 'user-pending'), isTrue);
      expect(group.canRemoveMember('user-leader', 'user-leader'), isFalse);
      expect(group.canRemoveMember('user-leader', 'user-rejected'), isFalse);
      expect(group.canRemoveMember('user-leader', 'user-outsider'), isFalse);
    });

    test('MEMBER không có quyền xóa thành viên khác', () {
      final group = buildSampleGroup();

      expect(group.canRemoveMember('user-member', 'user-pending'), isFalse);
      expect(group.canRemoveMember('user-member', 'user-leader'), isFalse);
    });

    test(
      'MEMBER đã tham gia được rời nhóm; LEADER và người chờ không được rời',
      () {
        final group = buildSampleGroup();

        expect(group.canLeaveGroup('user-member'), isTrue);
        expect(group.canLeaveGroup('user-leader'), isFalse);
        expect(group.canLeaveGroup('user-pending'), isFalse);
        expect(group.canLeaveGroup('user-outsider'), isFalse);
      },
    );

    test('Chỉ LEADER được đặt phòng cho nhóm', () {
      final group = buildSampleGroup();

      expect(group.canBookRoom('user-leader'), isTrue);
      expect(group.canBookRoom('user-member'), isFalse);
    });

    test(
      'acceptedMembers chỉ trả về các thành viên có trạng thái ACCEPTED',
      () {
        final group = buildSampleGroup();

        expect(group.acceptedMembers.length, 2);
        expect(
          group.acceptedMembers.map((m) => m.userId),
          containsAll(['user-leader', 'user-member']),
        );
      },
    );
  });

  group('Model serialization (toMap / fromMap)', () {
    test('StudyGroup và GroupMember chuyển đổi qua lại với Map chính xác', () {
      final group = buildSampleGroup();
      final groupMap = group.toMap();
      final memberMap = group.members.first.toMap();

      final restoredMember = GroupMember.fromMap(memberMap);
      final restoredGroup = StudyGroup.fromMap(
        groupMap,
        members: [restoredMember],
      );

      expect(restoredGroup, group);
      expect(restoredGroup.members.first, group.members.first);
    });

    test('AppNotification chuyển đổi is_read giữa int và bool chính xác', () {
      final notification = AppNotification(
        id: 'noti-1',
        userId: 'user-member',
        title: 'Lời mời vào nhóm',
        message: 'Bạn được mời vào Nhóm Flutter Nâng Cao',
        type: NotificationType.groupInvite,
        isRead: false,
        createdAt: now,
      );

      final map = notification.toMap();
      expect(map['is_read'], 0);

      final restored = AppNotification.fromMap(map);
      expect(restored, notification);
      expect(restored.isRead, isFalse);

      final readNotification = restored.copyWith(isRead: true);
      expect(readNotification.toMap()['is_read'], 1);
    });
  });
}
