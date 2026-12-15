import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/auth/viewmodels/auth_viewmodel.dart';
import 'package:studymate/features/insight/data/insight_repository.dart';
import 'package:studymate/features/insight/viewmodels/dashboard_viewmodel.dart';
import 'package:studymate/features/insight/views/dashboard_screen.dart';

UserProfile _profile({String role = AppConstants.roleManager}) => UserProfile(
  id: 'm1',
  email: 'm1@example.test',
  fullName: 'Quản lý',
  role: role,
  department: '',
  className: '',
  level: 'MEDIUM',
  goal: 'EXAM_PREP',
  reputationScore: 100,
  subjects: const [],
  availabilities: const [],
);

class _FakeAuthViewModel extends ChangeNotifier implements AuthViewModel {
  @override
  UserProfile? currentUser = _profile();

  void updateUser(UserProfile? user) {
    currentUser = user;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDashboardRepository extends InsightRepository {
  Completer<void>? gate;
  bool fail = false;
  bool emptyData = false;
  int loadCount = 0;
  int pendingCount = 3;
  String firstRoomName = 'B101';
  DateTime? lastStartDate;
  DateTime? lastEndDate;

  @override
  Future<DashboardStats> getDashboardStats({
    required String managerId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    loadCount++;
    lastStartDate = startDate;
    lastEndDate = endDate;
    await gate?.future;
    if (fail) {
      throw const InsightException('Không thể tải thống kê. Vui lòng thử lại.');
    }
    if (emptyData) {
      return DashboardStats(
        startDate: startDate,
        endDate: endDate,
        roomOccupancies: const [],
        slotDemands: [
          for (final slot in AppConstants.studySlots)
            SlotDemand(slot: slot, bookingCount: 0),
        ],
        pendingCount: 0,
      );
    }
    return DashboardStats(
      startDate: startDate,
      endDate: endDate,
      roomOccupancies: [
        RoomOccupancy(
          roomId: 'r1',
          roomName: firstRoomName,
          occupiedSlots: 4,
          totalSlots: 10,
        ),
        const RoomOccupancy(
          roomId: 'r2',
          roomName: 'C201',
          occupiedSlots: 2,
          totalSlots: 10,
        ),
      ],
      slotDemands: const [
        SlotDemand(slot: '09:00-11:00', bookingCount: 4),
        SlotDemand(slot: '13:00-15:00', bookingCount: 2),
        SlotDemand(slot: '07:00-09:00', bookingCount: 0),
        SlotDemand(slot: '15:00-17:00', bookingCount: 0),
        SlotDemand(slot: '18:00-20:00', bookingCount: 0),
      ],
      pendingCount: pendingCount,
    );
  }
}

void main() {
  late _FakeAuthViewModel auth;
  late _FakeDashboardRepository repository;
  late DashboardViewModel vm;

  setUp(() {
    auth = _FakeAuthViewModel();
    repository = _FakeDashboardRepository();
    vm = DashboardViewModel(insightRepository: repository);
  });

  tearDown(() {
    vm.dispose();
    auth.dispose();
  });

  Future<void> pumpScreen(WidgetTester tester) => tester.pumpWidget(
    ChangeNotifierProvider<AuthViewModel>.value(
      value: auth,
      child: MaterialApp(
        home: Scaffold(
          body: DashboardScreen(
            viewModel: vm,
            initialStartDate: DateTime(2026, 12, 15),
          ),
        ),
      ),
    ),
  );

  testWidgets('đang tải hiện vòng xoay, xong hiển thị đủ thẻ số liệu', (
    tester,
  ) async {
    repository.gate = Completer<void>();
    await pumpScreen(tester);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    repository.gate!.complete();
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Yêu cầu chờ duyệt'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Tỷ lệ lấp đầy'), findsOneWidget);
    expect(find.text('30.0%'), findsOneWidget);
    expect(find.text('6/20 ca'), findsOneWidget);
    expect(find.text('Phòng hoạt động'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Ca cao điểm'), findsWidgets);
    expect(find.text('09:00-11:00'), findsWidgets);
    expect(find.text('B101'), findsOneWidget);
    expect(find.text('40.0%'), findsOneWidget);
    expect(find.text('C201'), findsOneWidget);
    expect(find.text('20.0%'), findsOneWidget);
  });

  testWidgets('trạng thái lỗi có nút Thử lại và tải lại thành công', (
    tester,
  ) async {
    repository.fail = true;
    await pumpScreen(tester);
    await tester.pumpAndSettle();

    expect(
      find.text('Không thể tải thống kê. Vui lòng thử lại.'),
      findsOneWidget,
    );
    expect(find.text('Thử lại'), findsOneWidget);

    repository.fail = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();

    expect(find.text('B101'), findsOneWidget);
    expect(repository.loadCount, 2);
  });

  testWidgets('bấm nút làm mới cập nhật số liệu mới nhất', (tester) async {
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);

    repository.pendingCount = 5;
    await tester.tap(find.byTooltip('Làm mới thống kê'));
    await tester.pumpAndSettle();

    expect(find.text('5'), findsOneWidget);
    expect(repository.loadCount, 2);
  });

  testWidgets('chọn chip Hôm nay và 30 ngày tải lại đúng khoảng ngày', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Hôm nay'));
    await tester.pumpAndSettle();
    expect(repository.lastStartDate, DateTime(2026, 12, 15));
    expect(repository.lastEndDate, DateTime(2026, 12, 15));

    await tester.tap(find.widgetWithText(ChoiceChip, '30 ngày'));
    await tester.pumpAndSettle();
    expect(repository.lastStartDate, DateTime(2026, 12, 15));
    expect(repository.lastEndDate, DateTime(2027, 1, 13));
  });

  testWidgets('không có phòng hoạt động hoặc chưa có lượt đặt hiển thị rõ', (
    tester,
  ) async {
    repository.emptyData = true;
    await pumpScreen(tester);
    await tester.pumpAndSettle();

    expect(find.text('Chưa có'), findsOneWidget);
    expect(find.text('0 lượt đặt'), findsOneWidget);
    expect(find.text('Không có yêu cầu tồn đọng'), findsOneWidget);
    expect(
      find.text('Chưa có phòng đang hoạt động để thống kê.'),
      findsOneWidget,
    );
  });

  testWidgets('STUDENT không được tải dữ liệu thống kê', (tester) async {
    auth.currentUser = _profile(role: AppConstants.roleStudent);
    await pumpScreen(tester);
    await tester.pumpAndSettle();

    expect(find.text('Cần đăng nhập bằng tài khoản quản lý.'), findsOneWidget);
    expect(repository.loadCount, 0);
  });

  testWidgets('đăng xuất ẩn ngay dữ liệu thống kê và xóa state ViewModel', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    final count = repository.loadCount;

    auth.updateUser(null);
    await tester.pumpAndSettle();

    expect(find.text('Cần đăng nhập bằng tài khoản quản lý.'), findsOneWidget);
    expect(find.text('B101'), findsNothing);
    expect(vm.stats, isNull);
    expect(repository.loadCount, count);
  });

  testWidgets('màn hình hẹp 320px và tên phòng dài không gây overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    repository.firstRoomName =
        'Phòng hội thảo nhóm có tên rất dài để kiểm tra không tràn màn hình';

    await pumpScreen(tester);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(repository.firstRoomName),
      200,
      scrollable: find.byType(Scrollable),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Phân bố lượt đặt theo ca'),
      200,
      scrollable: find.byType(Scrollable),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
