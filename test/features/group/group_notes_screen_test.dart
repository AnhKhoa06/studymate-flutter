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
import 'package:studymate/features/group/views/group_notes_screen.dart';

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
  final StudyGroup group = StudyGroup(
    id: 'grp_1',
    name: 'Nhóm Flutter',
    subject: 'Lập trình di động',
    leaderId: 'u_huy',
    createdAt: DateTime(2026, 12, 27, 9, 0),
    members: [
      GroupMember(
        id: 1,
        groupId: 'grp_1',
        userId: 'u_huy',
        role: AppConstants.groupRoleLeader,
        status: GroupMemberStatus.accepted,
        joinedAt: DateTime(2026, 12, 27, 9, 0),
        fullName: 'Trần Ngọc Huy',
      ),
    ],
  );

  @override
  Database? get database => null;

  @override
  Future<StudyGroup?> getGroupById(
    String groupId, {
    String? requesterId,
  }) async => group;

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
  Future<Map<String, List<AvailabilitySlot>>> getGroupMemberAvailabilities({
    required String groupId,
    required String requesterId,
  }) async => {};

  @override
  Future<List<StudyGroup>> getGroupsForUser(String userId) async => [group];

  @override
  Future<List<StudyGroup>> getPendingInvitationsForUser(String userId) async =>
      const [];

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
  late _FakeNotesStorage fakeNotesStorage;
  late GroupViewModel groupVm;

  const studentUser = UserProfile(
    id: 'u_huy',
    email: 'huy.tn@studymate.edu.vn',
    fullName: 'Trần Ngọc Huy',
    role: AppConstants.roleStudent,
    department: 'CNTT',
    className: 'CNTT-K20B',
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
    fakeNotesStorage = _FakeNotesStorage();
    groupVm = GroupViewModel(
      groupRepository: _FakeGroupRepository(),
      notesStorage: fakeNotesStorage,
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
      child: const MaterialApp(
        home: GroupNotesScreen(groupId: 'grp_1', groupName: 'Nhóm Flutter'),
      ),
    );
  }

  testWidgets(
    'GroupNotesScreen validate rỗng, tạo/sửa, lưu giữ nguyên nội dung và xóa ghi chú',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // Lưu khi rỗng -> báo lỗi validation.
      await tester.tap(find.text('Lưu ghi chú'));
      await tester.pumpAndSettle();
      expect(find.text('Vui lòng nhập nội dung ghi chú.'), findsOneWidget);

      // Tạo ghi chú mới và lưu.
      await tester.enterText(
        find.byType(TextFormField),
        'Buổi 1: Ôn tập MVVM và ChangeNotifier',
      );
      await tester.tap(find.text('Lưu ghi chú'));
      await tester.pumpAndSettle();

      expect(
        await fakeNotesStorage.readNote('grp_1'),
        'Buổi 1: Ôn tập MVVM và ChangeNotifier',
      );

      // Sửa ghi chú và lưu lại.
      await tester.enterText(
        find.byType(TextFormField),
        'Buổi 2: Hoàn thiện SQLite và NotesStorage',
      );
      await tester.tap(find.text('Lưu ghi chú'));
      await tester.pumpAndSettle();

      expect(
        await fakeNotesStorage.readNote('grp_1'),
        'Buổi 2: Hoàn thiện SQLite và NotesStorage',
      );

      // Xóa ghi chú qua hộp thoại xác nhận.
      await tester.tap(find.widgetWithText(OutlinedButton, 'Xóa'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
      await tester.pumpAndSettle();

      expect(await fakeNotesStorage.readNote('grp_1'), isEmpty);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller
            ?.text,
        isEmpty,
      );
    },
  );
}
