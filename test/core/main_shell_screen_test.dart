import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/services/preferences_service.dart';
import 'package:studymate/core/views/main_shell_screen.dart';
import 'package:studymate/features/auth/data/auth_repository.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/auth/viewmodels/auth_viewmodel.dart';
import 'package:studymate/features/auth/viewmodels/theme_viewmodel.dart';
import 'package:studymate/features/auth/views/login_screen.dart';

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

void main() {
  late AuthViewModel authVm;
  late ThemeViewModel themeVm;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    authVm = AuthViewModel(authRepository: _FakeAuthRepository());
    themeVm = ThemeViewModel(prefs);
  });

  UserProfile buildUser(String role) {
    return UserProfile(
      id: 'u_test',
      email: 'test@studymate.edu.vn',
      fullName: 'Người dùng Test',
      role: role,
      department: 'CNTT',
      className: 'CNTT-K20A',
      level: 'MEDIUM',
      goal: 'EXAM_PREP',
      reputationScore: 100,
      subjects: const [],
      availabilities: const [],
    );
  }

  Widget buildApp() {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: _FakeAuthRepository()),
        ChangeNotifierProvider<ThemeViewModel>.value(value: themeVm),
        ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
      ],
      child: const MaterialApp(home: MainShellScreen()),
    );
  }

  testWidgets('chưa đăng nhập sẽ chuyển về LoginScreen', (tester) async {
    await tester.pumpWidget(buildApp());
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('STUDENT thấy đủ 5 tab và chuyển tab hoạt động', (tester) async {
    authVm.setCurrentUser(buildUser(AppConstants.roleStudent));

    await tester.pumpWidget(buildApp());

    final navBar = tester.widget<BottomNavigationBar>(
      find.byType(BottomNavigationBar),
    );
    expect(navBar.items.length, 5);
    expect(find.text('Tìm bạn học phù hợp'), findsOneWidget);

    await tester.tap(find.text('Nhóm'));
    await tester.pump();
    expect(find.text('Nhóm học tập'), findsOneWidget);
  });

  testWidgets('MANAGER thấy đủ 4 tab', (tester) async {
    authVm.setCurrentUser(buildUser(AppConstants.roleManager));

    await tester.pumpWidget(buildApp());

    final navBar = tester.widget<BottomNavigationBar>(
      find.byType(BottomNavigationBar),
    );
    expect(navBar.items.length, 4);
    expect(find.text('Duyệt yêu cầu đặt phòng'), findsOneWidget);
  });
}
