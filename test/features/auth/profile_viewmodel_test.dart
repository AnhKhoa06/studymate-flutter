import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/core/services/preferences_service.dart';
import 'package:studymate/features/auth/data/auth_repository.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/auth/viewmodels/auth_viewmodel.dart';
import 'package:studymate/features/auth/viewmodels/profile_viewmodel.dart';
import 'package:studymate/features/auth/viewmodels/theme_viewmodel.dart';
import 'package:studymate/features/auth/views/profile_screen.dart';

class _StubAuthRepository implements AuthRepository {
  UserProfile? lastUpdated;

  @override
  Future<UserProfile?> getCurrentUser() async => null;

  @override
  Future<UserProfile> login({
    required String email,
    required String password,
  }) => throw UnimplementedError();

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
  }) => throw UnimplementedError();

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
  }) async {
    lastUpdated = UserProfile(
      id: userId,
      email: 'khoa@studymate.edu.vn',
      fullName: fullName,
      role: AppConstants.roleStudent,
      department: department,
      className: className,
      level: level,
      goal: goal,
      reputationScore: 100,
      subjects: subjects,
      availabilities: availabilities,
    );
    return lastUpdated!;
  }
}

void main() {
  sqfliteFfiInit();

  test('ProfileViewModel lưu hồ sơ, môn học và giờ rảnh vào SQLite', () async {
    final db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    addTearDown(() => db.close());

    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    final repo = AuthRepository(database: db, preferencesService: prefs);
    final authVm = AuthViewModel(authRepository: repo);

    await authVm.register(
      email: 'khoa@studymate.edu.vn',
      password: 'StudyMate@2026',
      confirmPassword: 'StudyMate@2026',
      fullName: 'Lê Anh Khoa',
    );

    final profileVm = ProfileViewModel(
      authRepository: repo,
      authViewModel: authVm,
    );

    final ok = await profileVm.saveProfile(
      fullName: 'Lê Anh Khoa (Đã sửa)',
      department: 'CNTT',
      className: 'CNTT-K20A',
      level: 'ADVANCED',
      goal: 'GROUP_PROJECT',
      subjects: const ['Lập trình Flutter', 'Cơ sở dữ liệu'],
      availabilities: const [
        AvailabilitySlot(dayOfWeek: 2, slot: '07:00-09:00'),
        AvailabilitySlot(dayOfWeek: 4, slot: '13:00-15:00'),
      ],
    );

    expect(ok, isTrue);
    expect(authVm.currentUser?.fullName, 'Lê Anh Khoa (Đã sửa)');
    expect(authVm.currentUser?.subjects, [
      'Cơ sở dữ liệu',
      'Lập trình Flutter',
    ]);
    expect(authVm.currentUser?.availabilities.length, 2);

    final reloaded = await repo.getCurrentUser();
    expect(reloaded?.fullName, 'Lê Anh Khoa (Đã sửa)');
    expect(reloaded?.availabilities.length, 2);
  });

  testWidgets('ProfileScreen đổi công tắc sáng/tối, thêm môn và lưu hồ sơ', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    final stubRepo = _StubAuthRepository();
    final authVm = AuthViewModel(authRepository: stubRepo);
    final themeVm = ThemeViewModel(prefs);

    authVm.setCurrentUser(
      const UserProfile(
        id: 'u_khoa',
        email: 'khoa@studymate.edu.vn',
        fullName: 'Lê Anh Khoa',
        role: AppConstants.roleStudent,
        department: 'CNTT',
        className: 'CNTT-K20A',
        level: 'MEDIUM',
        goal: 'EXAM_PREP',
        reputationScore: 100,
        subjects: ['Flutter'],
        availabilities: [],
      ),
    );

    final profileVm = ProfileViewModel(
      authRepository: stubRepo,
      authViewModel: authVm,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeViewModel>.value(value: themeVm),
          ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
        ],
        child: MaterialApp(
          home: Scaffold(body: ProfileScreen(viewModel: profileVm)),
        ),
      ),
    );

    expect(find.text('Lê Anh Khoa'), findsWidgets);
    expect(find.text('Flutter'), findsOneWidget);

    await tester.ensureVisible(find.byType(SwitchListTile));
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    expect(themeVm.isDarkMode, isTrue);

    await tester.ensureVisible(find.widgetWithText(TextField, 'Thêm môn học'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Thêm môn học'),
      'Cơ sở dữ liệu',
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Thêm'));
    await tester.tap(find.widgetWithText(FilledButton, 'Thêm'));
    await tester.pump();
    expect(find.text('Cơ sở dữ liệu'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Lưu hồ sơ'));
    await tester.tap(find.widgetWithText(FilledButton, 'Lưu hồ sơ'));
    await tester.pumpAndSettle();

    expect(stubRepo.lastUpdated?.subjects, ['Flutter', 'Cơ sở dữ liệu']);
    expect(find.text('Đã lưu hồ sơ học tập.'), findsOneWidget);
  });
}
