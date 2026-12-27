import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/services/preferences_service.dart';
import 'package:studymate/features/auth/data/auth_repository.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/auth/viewmodels/auth_viewmodel.dart';
import 'package:studymate/features/auth/viewmodels/theme_viewmodel.dart';
import 'package:studymate/features/group/data/group_repository.dart';
import 'package:studymate/features/group/data/models/study_group.dart';
import 'package:studymate/features/group/data/notes_storage.dart';
import 'package:studymate/features/group/viewmodels/group_viewmodel.dart';
import 'package:studymate/features/group/views/group_detail_screen.dart';
import 'package:studymate/features/matching/data/models/student_match.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<UserProfile?> getCurrentUser() async => null;

  @override
  Future<UserProfile> login({required String email, required String password}) {
    throw UnimplementedError();
  }

  @override
  Future<void> logout() async {}

  @override
  Future<UserProfile> register({
    required String email,
    required String password,
    required String fullName,
    String department = '',
    String className = '',
    String role = AppConstants.roleStudent,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<UserProfile> updateProfile({
    required String userId,
    required String fullName,
    required String department,
    required String className,
    required String level,
    required String goal,
    required List<String> subjects,
    required List<AvailabilitySlot> availabilities,
  }) {
    throw UnimplementedError();
  }
}

class _FakeNotesStorage implements NotesStorage {
  @override
  Future<void> deleteNote(String groupId) async {}

  @override
  Future<String> readNote(String groupId) async => '';

  @override
  Future<void> writeNote(String groupId, String content) async {}
}

class _FakeGroupRepository implements GroupRepository {
  StudyGroup group = StudyGroup(
    id: 'grp_1',
    name: 'Nhóm Flutter',
    subject: 'Lập trình di động',
    leaderId: 'u_leader',
    createdAt: DateTime(2026, 12, 27, 9, 0),
    members: [
      GroupMember(
        id: 1,
        groupId: 'grp_1',
        userId: 'u_leader',
        role: AppConstants.groupRoleLeader,
        status: GroupMemberStatus.accepted,
        joinedAt: DateTime(2026, 12, 27, 9, 0),
        fullName: 'Trần Ngọc Huy',
        email: 'huy.tn@studymate.edu.vn',
      ),
      GroupMember(
        id: 2,
        groupId: 'grp_1',
        userId: 'u_member',
        role: AppConstants.groupRoleMember,
        status: GroupMemberStatus.accepted,
        joinedAt: DateTime(2026, 12, 27, 9, 5),
        fullName: 'Nguyễn Văn A',
        email: 'a.nv@studymate.edu.vn',
      ),
    ],
  );

  bool leftCalled = false;
  String? removedUserId;
  String? invitedUserId;

  @override
  Database? get database => null;

  @override
  Future<StudyGroup?> getGroupById(
    String groupId, {
    String? requesterId,
  }) async {
    return group;
  }

  @override
  Future<Map<String, List<AvailabilitySlot>>> getGroupMemberAvailabilities({
    required String groupId,
    required String requesterId,
  }) async {
    return const {
      'u_leader': [
        AvailabilitySlot(dayOfWeek: 2, slot: '09:00-11:00'),
        AvailabilitySlot(dayOfWeek: 4, slot: '13:00-15:00'),
      ],
      'u_member': [AvailabilitySlot(dayOfWeek: 2, slot: '09:00-11:00')],
    };
  }

  @override
  Future<void> inviteMember({
    required String groupId,
    required String actorUserId,
    required String targetUserId,
  }) async {
    invitedUserId = targetUserId;
    group = group.copyWith(
      members: [
        ...group.members,
        GroupMember(
          id: 3,
          groupId: groupId,
          userId: targetUserId,
          role: AppConstants.groupRoleMember,
          status: GroupMemberStatus.pending,
          joinedAt: DateTime(2026, 12, 27, 10, 0),
          fullName: 'Huỳnh Ngọc Khương',
        ),
      ],
    );
  }

  @override
  Future<void> removeMember({
    required String groupId,
    required String actorUserId,
    required String targetUserId,
  }) async {
    removedUserId = targetUserId;
    group = group.copyWith(
      members: group.members.where((m) => m.userId != targetUserId).toList(),
    );
  }

  @override
  Future<void> leaveGroup({
    required String groupId,
    required String userId,
  }) async {
    leftCalled = true;
  }

  @override
  Future<void> acceptInvitation({
    required String groupId,
    required String userId,
  }) async {}

  @override
  Future<StudyGroup> createGroup({
    required String name,
    String subject = '',
    required String leaderId,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> declineInvitation({
    required String groupId,
    required String userId,
  }) async {}

  @override
  Future<List<StudyGroup>> getGroupsForUser(String userId) async => [group];

  @override
  Future<List<StudyGroup>> getPendingInvitationsForUser(String userId) async =>
      const [];
}

void main() {
  late AuthViewModel authVm;
  late ThemeViewModel themeVm;
  late _FakeGroupRepository fakeGroupRepo;
  late GroupViewModel groupVm;

  UserProfile buildUser(String id, String name) {
    return UserProfile(
      id: id,
      email: '$id@studymate.edu.vn',
      fullName: name,
      role: AppConstants.roleStudent,
      department: 'CNTT',
      className: 'CNTT-K20B',
      level: 'MEDIUM',
      goal: 'EXAM_PREP',
      reputationScore: 100,
      subjects: const [],
      availabilities: const [],
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    authVm = AuthViewModel(authRepository: _FakeAuthRepository());
    themeVm = ThemeViewModel(prefs);
    fakeGroupRepo = _FakeGroupRepository();
    groupVm = GroupViewModel(
      groupRepository: fakeGroupRepo,
      notesStorage: _FakeNotesStorage(),
    );
  });

  Widget buildApp(Widget child) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: _FakeAuthRepository()),
        ChangeNotifierProvider<ThemeViewModel>.value(value: themeVm),
        ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
        ChangeNotifierProvider<GroupViewModel>.value(value: groupVm),
      ],
      child: MaterialApp(home: child),
    );
  }

  testWidgets(
    'LEADER thấy email thành viên, giờ rảnh chung, mời và xóa được thành viên',
    (tester) async {
      authVm.setCurrentUser(buildUser('u_leader', 'Trần Ngọc Huy'));
      const candidates = [
        StudentMatch(
          id: 'u_khuong',
          fullName: 'Huỳnh Ngọc Khương',
          level: 'MEDIUM',
          goal: 'GROUP_PROJECT',
          department: 'CNTT',
          className: 'CNTT-K20A',
          totalScore: 85,
        ),
      ];

      await tester.pumpWidget(
        buildApp(
          const GroupDetailScreen(
            groupId: 'grp_1',
            inviteCandidatesOverride: candidates,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Hiển thị email khi cùng nhóm và giờ rảnh chung.
      expect(find.textContaining('a.nv@studymate.edu.vn'), findsOneWidget);
      expect(find.text('Thứ 2'), findsOneWidget);
      expect(find.text('09:00-11:00'), findsOneWidget);
      expect(find.text('Mời thành viên'), findsOneWidget);
      expect(find.text('Rời nhóm'), findsNothing);

      // Mời thành viên qua SelectStudentScreen.
      await tester.tap(find.text('Mời thành viên'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Huỳnh Ngọc Khương'));
      await tester.pump();
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();

      expect(fakeGroupRepo.invitedUserId, 'u_khuong');
      expect(find.text('Huỳnh Ngọc Khương'), findsOneWidget);

      // Xóa thành viên thường.
      await tester.tap(find.byTooltip('Xóa thành viên').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();

      expect(fakeGroupRepo.removedUserId, 'u_member');
      expect(find.text('Nguyễn Văn A'), findsNothing);
    },
  );

  testWidgets(
    'MEMBER chỉ thấy nút Rời nhóm, không thấy nút mời hay xóa thành viên',
    (tester) async {
      authVm.setCurrentUser(buildUser('u_member', 'Nguyễn Văn A'));

      await tester.pumpWidget(
        buildApp(const GroupDetailScreen(groupId: 'grp_1')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rời nhóm'), findsOneWidget);
      expect(find.text('Mời thành viên'), findsNothing);
      expect(find.byTooltip('Xóa thành viên'), findsNothing);

      await tester.tap(find.text('Rời nhóm'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Rời nhóm'));
      await tester.pumpAndSettle();

      expect(fakeGroupRepo.leftCalled, isTrue);
    },
  );
}
