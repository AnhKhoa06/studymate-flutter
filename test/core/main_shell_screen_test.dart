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
import 'package:studymate/features/group/data/models/study_group.dart';
import 'package:studymate/features/group/views/group_list_screen.dart';
import 'package:studymate/features/insight/data/insight_repository.dart';
import 'package:studymate/features/insight/views/dashboard_screen.dart';
import 'package:studymate/features/insight/views/room_suggestion_screen.dart';
import 'package:studymate/features/room/views/booking_approval_screen.dart';

class _FakeInsightRepository extends InsightRepository {
  int loadCount = 0;
  int dashboardLoadCount = 0;

  @override
  Future<List<StudyGroup>> getSuggestionGroups({required String userId}) async {
    loadCount++;
    return const [];
  }

  @override
  Future<DashboardStats> getDashboardStats({
    required String managerId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    dashboardLoadCount++;
    return DashboardStats(
      startDate: startDate,
      endDate: endDate,
      roomOccupancies: const [
        RoomOccupancy(
          roomId: 'r1',
          roomName: 'A101',
          occupiedSlots: 3,
          totalSlots: 35,
        ),
      ],
      slotDemands: const [SlotDemand(slot: '09:00-11:00', bookingCount: 3)],
      pendingCount: 2,
    );
  }
}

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
  late _FakeInsightRepository insightRepository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    authVm = AuthViewModel(authRepository: _FakeAuthRepository());
    themeVm = ThemeViewModel(prefs);
    insightRepository = _FakeInsightRepository();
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
      child: MaterialApp(
        home: MainShellScreen(insightRepository: insightRepository),
      ),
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
    expect(find.byType(GroupListScreen), findsOneWidget);
  });

  testWidgets('MANAGER thấy đủ 4 tab', (tester) async {
    authVm.setCurrentUser(buildUser(AppConstants.roleManager));

    await tester.pumpWidget(buildApp());

    final navBar = tester.widget<BottomNavigationBar>(
      find.byType(BottomNavigationBar),
    );
    expect(navBar.items.length, 4);
    expect(find.byType(BookingApprovalScreen), findsOneWidget);
    expect(find.text('Yêu cầu đang chờ duyệt'), findsOneWidget);
  });

  testWidgets('STUDENT mở gợi ý từ tab Phòng và quay lại đúng tab', (
    tester,
  ) async {
    authVm.setCurrentUser(buildUser(AppConstants.roleStudent));
    await tester.pumpWidget(buildApp());
    expect(find.byTooltip('Gợi ý phòng'), findsNothing);

    await tester.tap(find.text('Phòng'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Gợi ý phòng'), findsOneWidget);
    await tester.tap(find.byTooltip('Gợi ý phòng'));
    await tester.pumpAndSettle();
    expect(find.byType(RoomSuggestionScreen), findsOneWidget);
    expect(insightRepository.loadCount, 1);
    expect(
      find.textContaining('Bạn chưa tham gia nhóm học nào.'),
      findsOneWidget,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(RoomSuggestionScreen), findsNothing);
    expect(
      tester
          .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
          .currentIndex,
      2,
    );

    // Mỗi lần mở tạo một ViewModel mới, không dùng lại instance đã dispose.
    await tester.tap(find.byTooltip('Gợi ý phòng'));
    await tester.pumpAndSettle();
    expect(insightRepository.loadCount, 2);
    expect(find.byType(RoomSuggestionScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
  });

  testWidgets('MANAGER không thấy nút gợi ý trong tab Phòng', (tester) async {
    authVm.setCurrentUser(buildUser(AppConstants.roleManager));
    await tester.pumpWidget(buildApp());
    await tester.tap(find.text('Phòng'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Gợi ý phòng'), findsNothing);
    expect(insightRepository.loadCount, 0);
  });

  testWidgets('MANAGER mở tab Thống kê thấy DashboardScreen và làm mới được', (
    tester,
  ) async {
    authVm.setCurrentUser(buildUser(AppConstants.roleManager));
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thống kê'));
    await tester.pumpAndSettle();

    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Yêu cầu chờ duyệt'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('A101'), findsOneWidget);

    final countBefore = insightRepository.dashboardLoadCount;
    await tester.tap(find.byTooltip('Làm mới thống kê'));
    await tester.pumpAndSettle();
    expect(insightRepository.dashboardLoadCount, countBefore + 1);
  });
}
