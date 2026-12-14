import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/services/preferences_service.dart';
import 'package:studymate/core/views/main_shell_screen.dart';
import 'package:studymate/features/auth/data/auth_repository.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/auth/viewmodels/auth_viewmodel.dart';
import 'package:studymate/features/auth/viewmodels/theme_viewmodel.dart';
import 'package:studymate/features/notification/data/models/app_notification.dart';
import 'package:studymate/features/notification/data/notification_repository.dart';
import 'package:studymate/features/notification/viewmodels/notification_viewmodel.dart';
import 'package:studymate/features/notification/views/notification_screen.dart';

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

class _FakeNotificationRepository implements NotificationRepository {
  bool shouldThrow = false;
  final List<AppNotification> items = [
    AppNotification(
      id: 'n1',
      userId: 'u_test',
      title: 'Lời mời vào nhóm',
      message: 'Bạn được mời vào Nhóm Flutter',
      type: NotificationType.groupInvite,
      isRead: false,
      createdAt: DateTime(2026, 12, 14, 10, 0),
    ),
    AppNotification(
      id: 'n2',
      userId: 'u_test',
      title: 'Kết quả đặt phòng',
      message: 'Phòng B201 đã được duyệt',
      type: NotificationType.bookingResult,
      isRead: true,
      createdAt: DateTime(2026, 12, 14, 9, 0),
    ),
  ];

  @override
  Database? get database => null;

  @override
  Future<AppNotification> createNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<List<AppNotification>> getNotificationsForUser(String userId) async {
    if (shouldThrow) {
      throw const NotificationException('Lỗi tải thông báo giả lập');
    }
    return List<AppNotification>.from(items);
  }

  @override
  Future<int> getUnreadCount(String userId) async {
    return items.where((item) => !item.isRead).length;
  }

  @override
  Future<void> markAllAsRead(String userId) async {
    for (var i = 0; i < items.length; i++) {
      items[i] = items[i].copyWith(isRead: true);
    }
  }

  @override
  Future<void> markAsRead({
    required String notificationId,
    required String userId,
  }) async {
    for (var i = 0; i < items.length; i++) {
      if (items[i].id == notificationId) {
        items[i] = items[i].copyWith(isRead: true);
      }
    }
  }
}

void main() {
  late AuthViewModel authVm;
  late ThemeViewModel themeVm;
  late _FakeNotificationRepository fakeNotiRepo;
  late NotificationViewModel notificationVm;

  const studentUser = UserProfile(
    id: 'u_test',
    email: 'test@studymate.edu.vn',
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
    fakeNotiRepo = _FakeNotificationRepository();
    notificationVm = NotificationViewModel(
      notificationRepository: fakeNotiRepo,
    );
  });

  Widget buildApp(Widget home) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: _FakeAuthRepository()),
        ChangeNotifierProvider<ThemeViewModel>.value(value: themeVm),
        ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
        ChangeNotifierProvider<NotificationViewModel>.value(
          value: notificationVm,
        ),
      ],
      child: MaterialApp(home: home),
    );
  }

  testWidgets(
    'NotificationScreen hiển thị thông báo và bấm đọc làm giảm số chưa đọc',
    (tester) async {
      await tester.pumpWidget(
        buildApp(const Scaffold(body: NotificationScreen())),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 thông báo chưa đọc'), findsOneWidget);
      expect(find.text('Lời mời vào nhóm'), findsOneWidget);
      expect(find.text('Kết quả đặt phòng'), findsOneWidget);

      await tester.tap(find.text('Lời mời vào nhóm'));
      await tester.pumpAndSettle();

      expect(notificationVm.unreadCount, 0);
      expect(find.text('1 thông báo chưa đọc'), findsNothing);
    },
  );

  testWidgets(
    'NotificationScreen hiển thị lỗi và nút thử lại khi tải thất bại',
    (tester) async {
      fakeNotiRepo.shouldThrow = true;

      await tester.pumpWidget(
        buildApp(const Scaffold(body: NotificationScreen())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lỗi tải thông báo giả lập'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    },
  );

  testWidgets(
    'MainShellScreen gắn badge số chưa đọc lên icon tab Thông báo và cập nhật khi đọc',
    (tester) async {
      await tester.pumpWidget(buildApp(const MainShellScreen()));
      await tester.pumpAndSettle();

      // Badge hiển thị số 1 trên BottomNavigationBar.
      expect(find.text('1'), findsOneWidget);

      // Chuyển sang tab Thông báo và bấm đọc thông báo chưa đọc.
      await tester.tap(find.text('Thông báo'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lời mời vào nhóm'));
      await tester.pumpAndSettle();

      expect(notificationVm.unreadCount, 0);
      expect(find.text('1'), findsNothing);
    },
  );
}
