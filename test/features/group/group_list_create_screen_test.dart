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
import 'package:studymate/features/group/views/group_list_screen.dart';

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
  final Map<String, String> _notes = {};

  @override
  Future<void> deleteNote(String groupId) async {
    _notes.remove(groupId);
  }

  @override
  Future<String> readNote(String groupId) async => _notes[groupId] ?? '';

  @override
  Future<void> writeNote(String groupId, String content) async {
    _notes[groupId] = content;
  }
}

class _FakeGroupRepository implements GroupRepository {
  bool shouldThrowOnLoad = false;
  final List<StudyGroup> acceptedGroups = [];
  final List<StudyGroup> pendingInvites = [
    StudyGroup(
      id: 'g_invite_1',
      name: 'Nhóm Giải Tích',
      subject: 'Toán cao cấp',
      leaderId: 'u_other',
      createdAt: DateTime(2026, 12, 27, 9, 0),
      members: [
        GroupMember(
          id: 1,
          groupId: 'g_invite_1',
          userId: 'u_other',
          role: AppConstants.groupRoleLeader,
          status: GroupMemberStatus.accepted,
          joinedAt: DateTime(2026, 12, 27, 9, 0),
          fullName: 'Lê Anh Khoa',
        ),
      ],
    ),
  ];

  @override
  Database? get database => null;

  @override
  Future<StudyGroup> createGroup({
    required String name,
    String subject = '',
    required String leaderId,
  }) async {
    final created = StudyGroup(
      id: 'g_${acceptedGroups.length + 1}',
      name: name.trim(),
      subject: subject.trim(),
      leaderId: leaderId,
      createdAt: DateTime(2026, 12, 27, 10, 0),
      members: [
        GroupMember(
          id: 10,
          groupId: 'g_${acceptedGroups.length + 1}',
          userId: leaderId,
          role: AppConstants.groupRoleLeader,
          status: GroupMemberStatus.accepted,
          joinedAt: DateTime(2026, 12, 27, 10, 0),
          fullName: 'Trần Ngọc Huy',
        ),
      ],
    );
    acceptedGroups.insert(0, created);
    return created;
  }

  @override
  Future<List<StudyGroup>> getGroupsForUser(String userId) async {
    if (shouldThrowOnLoad) {
      throw const GroupException('Lỗi tải danh sách nhóm giả lập');
    }
    return List<StudyGroup>.from(acceptedGroups);
  }

  @override
  Future<List<StudyGroup>> getPendingInvitationsForUser(String userId) async {
    if (shouldThrowOnLoad) {
      throw const GroupException('Lỗi tải danh sách nhóm giả lập');
    }
    return List<StudyGroup>.from(pendingInvites);
  }

  @override
  Future<void> acceptInvitation({
    required String groupId,
    required String userId,
  }) async {
    final index = pendingInvites.indexWhere((g) => g.id == groupId);
    if (index == -1) return;
    final invite = pendingInvites.removeAt(index);
    acceptedGroups.add(invite);
  }

  @override
  Future<void> declineInvitation({
    required String groupId,
    required String userId,
  }) async {
    pendingInvites.removeWhere((g) => g.id == groupId);
  }

  @override
  Future<StudyGroup?> getGroupById(
    String groupId, {
    String? requesterId,
  }) async => null;

  @override
  Future<Map<String, List<AvailabilitySlot>>> getGroupMemberAvailabilities({
    required String groupId,
    required String requesterId,
  }) async => {};

  @override
  Future<void> inviteMember({
    required String groupId,
    required String actorUserId,
    required String targetUserId,
  }) async {}

  @override
  Future<void> leaveGroup({
    required String groupId,
    required String userId,
  }) async {}

  @override
  Future<void> removeMember({
    required String groupId,
    required String actorUserId,
    required String targetUserId,
  }) async {}
}

void main() {
  late AuthViewModel authVm;
  late ThemeViewModel themeVm;
  late _FakeGroupRepository fakeGroupRepo;
  late GroupViewModel groupVm;

  const studentUser = UserProfile(
    id: 'u_huy',
    email: 'huy@studymate.edu.vn',
    fullName: 'Trần Ngọc Huy',
    role: AppConstants.roleStudent,
    department: 'CNTT',
    className: 'CNTT-K20A',
    level: 'MEDIUM',
    goal: 'EXAM_PREP',
    reputationScore: 100,
    subjects: [],
    availabilities: [],
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    authVm = AuthViewModel(authRepository: _FakeAuthRepository());
    authVm.setCurrentUser(studentUser);
    themeVm = ThemeViewModel(prefs);
    fakeGroupRepo = _FakeGroupRepository();
    groupVm = GroupViewModel(
      groupRepository: fakeGroupRepo,
      notesStorage: _FakeNotesStorage(),
    );
  });

  Widget buildApp() {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: _FakeAuthRepository()),
        ChangeNotifierProvider<ThemeViewModel>.value(value: themeVm),
        ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
        ChangeNotifierProvider<GroupViewModel>.value(value: groupVm),
      ],
      child: const MaterialApp(home: GroupListScreen()),
    );
  }

  testWidgets(
    'GroupListScreen hiển thị lời mời chờ và chấp nhận lời mời chuyển vào Nhóm của tôi',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.text('Lời mời đang chờ (1)'), findsOneWidget);
      expect(find.text('Nhóm Giải Tích'), findsOneWidget);

      await tester.tap(find.text('Chấp nhận'));
      await tester.pumpAndSettle();

      expect(find.text('Lời mời đang chờ (1)'), findsNothing);
      expect(find.text('Nhóm của tôi (1)'), findsOneWidget);
      expect(find.text('Nhóm Giải Tích'), findsOneWidget);
    },
  );

  testWidgets(
    'CreateGroupScreen validate tên nhóm rỗng và tạo nhóm mới hiện ngay trong danh sách',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tạo nhóm'));
      await tester.pumpAndSettle();

      // Bấm Tạo nhóm khi tên còn rỗng -> hiện lỗi validation.
      await tester.tap(find.text('Tạo nhóm'));
      await tester.pumpAndSettle();
      expect(find.text('Vui lòng nhập tên nhóm.'), findsOneWidget);

      // Nhập tên và môn học rồi tạo nhóm.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Tên nhóm học *'),
        'Nhóm Flutter Tối T3',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Môn học (tùy chọn)'),
        'Lập trình di động',
      );
      await tester.tap(find.text('Tạo nhóm'));
      await tester.pumpAndSettle();

      expect(find.text('Nhóm Flutter Tối T3'), findsOneWidget);
      expect(find.text('Nhóm của tôi (1)'), findsOneWidget);
    },
  );

  testWidgets(
    'GroupListScreen hiển thị trạng thái lỗi kèm nút Thử lại khi tải thất bại',
    (tester) async {
      fakeGroupRepo.acceptedGroups.clear();
      fakeGroupRepo.pendingInvites.clear();
      fakeGroupRepo.shouldThrowOnLoad = true;

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.text('Lỗi tải danh sách nhóm giả lập'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    },
  );
}
