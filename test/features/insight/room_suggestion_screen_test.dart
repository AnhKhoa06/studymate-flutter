import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/auth/viewmodels/auth_viewmodel.dart';
import 'package:studymate/features/group/data/models/study_group.dart';
import 'package:studymate/features/insight/data/insight_repository.dart';
import 'package:studymate/features/insight/data/room_scorer.dart';
import 'package:studymate/features/insight/viewmodels/room_suggestion_viewmodel.dart';
import 'package:studymate/features/insight/views/room_suggestion_screen.dart';
import 'package:studymate/features/room/data/booking_repository.dart';
import 'package:studymate/features/room/data/booking_state.dart';
import 'package:studymate/features/room/data/models/room.dart';
import 'package:studymate/features/room/data/models/room_booking.dart';
import 'package:studymate/features/room/viewmodels/booking_viewmodel.dart';
import 'package:studymate/features/room/views/room_detail_screen.dart';

UserProfile _profile({String role = 'STUDENT'}) => UserProfile(
  id: 'u1',
  email: 'u1@example.test',
  fullName: 'Sinh viên',
  role: role,
  department: '',
  className: '',
  level: 'MEDIUM',
  goal: 'EXAM_PREP',
  reputationScore: 100,
  subjects: const [],
  availabilities: const [],
);

class _Auth extends ChangeNotifier implements AuthViewModel {
  @override
  UserProfile? currentUser = _profile();

  void updateUser(UserProfile? user) {
    currentUser = user;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Repository extends InsightRepository {
  Completer<void>? gate;
  bool fail = false;
  bool noGroups = false;
  bool noCommonSlots = false;
  bool extraSlot = false;
  int loadCount = 0;
  String roomName = 'B101';

  @override
  Future<List<StudyGroup>> getSuggestionGroups({required String userId}) async {
    loadCount++;
    await gate?.future;
    if (fail) {
      throw const InsightException('Không thể tải nhóm học. Vui lòng thử lại.');
    }
    if (noGroups) return [];
    return [
      for (final id in ['g1', 'g2'])
        StudyGroup(
          id: id,
          name: id == 'g1' ? 'Nhóm 1' : 'Nhóm 2',
          subject: 'Flutter',
          leaderId: userId,
          createdAt: DateTime(2026, 12, 15),
          members: [
            for (final memberId in [userId, if (id == 'g1') 'u2'])
              GroupMember(
                groupId: id,
                userId: memberId,
                role: memberId == userId ? 'LEADER' : 'MEMBER',
                status: 'ACCEPTED',
                joinedAt: DateTime(2026, 12, 15),
              ),
          ],
        ),
    ];
  }

  @override
  Future<Map<String, List<AvailabilitySlot>>> getGroupAvailabilities({
    required String userId,
    required String groupId,
  }) async {
    final slots = [
      const AvailabilitySlot(dayOfWeek: 3, slot: '09:00-11:00'),
      if (extraSlot) const AvailabilitySlot(dayOfWeek: 4, slot: '13:00-15:00'),
    ];
    return {
      userId: slots,
      if (groupId == 'g1') 'u2': noCommonSlots ? const [] : slots,
    };
  }

  @override
  Future<List<RoomCandidate>> getRoomCandidates({
    required String userId,
    required Iterable<RoomSlot> slots,
  }) async => [
    RoomCandidate(
      room: Room(
        id: 'r1',
        name: roomName,
        building: 'Tòa B',
        capacity: 2,
        equipment: const ['Máy chiếu'],
      ),
      availableSlots: slots,
    ),
    RoomCandidate(
      room: const Room(
        id: 'r2',
        name: 'C201',
        capacity: 4,
        equipment: ['Bảng'],
      ),
      availableSlots: slots,
    ),
  ];
}

class _FakeBookingRepository extends BookingRepository {
  String? lastRoomId;
  String? lastGroupId;
  String? lastBookingDate;
  String? lastSlot;

  @override
  Future<RoomBooking> createBooking({
    required String roomId,
    required String groupId,
    required String bookedBy,
    required String bookingDate,
    required String slot,
  }) async {
    lastRoomId = roomId;
    lastGroupId = groupId;
    lastBookingDate = bookingDate;
    lastSlot = slot;
    return RoomBooking(
      id: 'bk_1',
      roomId: roomId,
      groupId: groupId,
      bookedBy: bookedBy,
      bookingDate: bookingDate,
      slot: slot,
      state: const PendingBookingState(),
      createdAt: DateTime(2026, 12, 15),
    );
  }
}

void main() {
  late _Auth auth;
  late _Repository repository;
  late RoomSuggestionViewModel vm;

  setUp(() {
    auth = _Auth();
    repository = _Repository();
    vm = RoomSuggestionViewModel(insightRepository: repository);
  });

  tearDown(() {
    vm.dispose();
    auth.dispose();
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    BookingViewModel? bookingViewModel,
  }) => tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthViewModel>.value(value: auth),
        if (bookingViewModel != null)
          ChangeNotifierProvider<BookingViewModel>.value(
            value: bookingViewModel,
          ),
      ],
      child: MaterialApp(
        home: RoomSuggestionScreen(
          viewModel: vm,
          initialDate: DateTime(2026, 12, 15),
        ),
      ),
    ),
  );

  testWidgets('đang tải hiện vòng xoay, xong hiển thị điểm và lý do', (
    tester,
  ) async {
    repository.gate = Completer<void>();
    await pumpScreen(tester);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repository.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('B101'), findsOneWidget);
    expect(find.text('100.0/100'), findsOneWidget);
    expect(find.text('Lý do gợi ý'), findsWidgets);
    expect(find.text('15/12/2026 • 09:00-11:00'), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('lỗi có nút thử lại và tải lại thành công', (tester) async {
    repository.fail = true;
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    expect(
      find.text('Không thể tải nhóm học. Vui lòng thử lại.'),
      findsOneWidget,
    );
    repository.fail = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('B101'), findsOneWidget);
    expect(repository.loadCount, 2);
  });

  testWidgets('chip thiết bị lọc phòng, xóa lọc khôi phục danh sách', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'máy chiếu'));
    await tester.pumpAndSettle();
    expect(vm.suggestions.map((score) => score.room.id), ['r1']);
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'máy chiếu'))
          .selected,
      isTrue,
    );
    await tester.tap(find.text('Xóa bộ lọc thiết bị'));
    await tester.pumpAndSettle();
    expect(vm.suggestions, hasLength(2));
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'máy chiếu'))
          .selected,
      isFalse,
    );
  });

  testWidgets('đổi nhóm qua dropdown cập nhật sĩ số và điểm', (tester) async {
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nhóm 2').last);
    await tester.pumpAndSettle();
    expect(vm.selectedGroupId, 'g2');
    expect(vm.groupSize, 1);
    expect(
      find.text('1 thành viên • 1 ca rảnh chung trong khoảng chọn'),
      findsOneWidget,
    );
    expect(vm.suggestions.first.totalScore, 85);
    expect(find.text('85.0/100'), findsOneWidget);
  });

  testWidgets('chưa có nhóm hiển thị hướng dẫn tham gia nhóm', (tester) async {
    repository.noGroups = true;
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Bạn chưa tham gia nhóm học nào.'),
      findsOneWidget,
    );
    expect(find.byType(DropdownButton<String>), findsNothing);
  });

  testWidgets('không có giờ chung hiển thị thông báo phù hợp', (tester) async {
    repository.noCommonSlots = true;
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('Nhóm chưa có ca rảnh chung'), findsOneWidget);
    expect(find.text('B101'), findsNothing);
  });

  testWidgets('chọn hai thiết bị không phòng đáp ứng vẫn có thể bỏ lọc', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'máy chiếu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'bảng'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Không có phòng đủ chỗ'), findsOneWidget);
    expect(find.text('Xóa bộ lọc thiết bị'), findsOneWidget);
  });

  testWidgets('đăng xuất ẩn ngay dữ liệu gợi ý và chặn tải tiếp', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    final count = repository.loadCount;
    auth.updateUser(null);
    await tester.pumpAndSettle();
    expect(
      find.text('Cần đăng nhập bằng tài khoản sinh viên.'),
      findsOneWidget,
    );
    expect(find.text('B101'), findsNothing);
    expect(repository.loadCount, count);
  });

  testWidgets('MANAGER không tải dữ liệu gợi ý sinh viên', (tester) async {
    auth.currentUser = _profile(role: 'MANAGER');
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    expect(
      find.text('Cần đăng nhập bằng tài khoản sinh viên.'),
      findsOneWidget,
    );
    expect(repository.loadCount, 0);
  });

  testWidgets('màn hình hẹp và tên phòng dài không gây overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    repository.roomName = 'Phòng học nhóm có tên dài để kiểm tra xuống dòng';
    await pumpScreen(tester);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(repository.roomName));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'bấm thẻ phòng gợi ý mở RoomDetailScreen điền sẵn phòng, ca và quay lại',
    (tester) async {
      await pumpScreen(tester);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('B101'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('B101'));
      await tester.pumpAndSettle();

      expect(find.byType(RoomDetailScreen), findsOneWidget);
      expect(find.text('Phòng B101'), findsOneWidget);
      expect(find.text('B101 • Tòa B'), findsOneWidget);
      expect(find.text('15/12/2026 • 09:00-11:00'), findsOneWidget);
      expect(find.text('Nhóm 1'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(RoomDetailScreen), findsNothing);
      expect(find.text('Gợi ý phòng'), findsOneWidget);
      expect(find.text('B101'), findsOneWidget);
    },
  );

  testWidgets('bấm một ca cụ thể truyền đúng ngày và ca sang màn đặt phòng', (
    tester,
  ) async {
    repository.extraSlot = true;
    await pumpScreen(tester);
    await tester.pumpAndSettle();

    final secondSlotChip = find
        .widgetWithText(ActionChip, '16/12/2026 • 13:00-15:00')
        .first;
    await tester.ensureVisible(secondSlotChip);
    await tester.pumpAndSettle();
    await tester.tap(secondSlotChip);
    await tester.pumpAndSettle();

    expect(find.byType(RoomDetailScreen), findsOneWidget);
    expect(find.text('Phòng B101'), findsOneWidget);
    expect(find.text('16/12/2026 • 13:00-15:00'), findsOneWidget);
    expect(find.text('15/12/2026 • 09:00-11:00'), findsNothing);
  });

  testWidgets('đổi nhóm rồi bấm đặt phòng chọn sẵn đúng nhóm đang xem gợi ý', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nhóm 2').last);
    await tester.pumpAndSettle();

    final bookButton = find.text('Đặt phòng').first;
    await tester.ensureVisible(bookButton);
    await tester.pumpAndSettle();
    await tester.tap(bookButton);
    await tester.pumpAndSettle();

    expect(find.byType(RoomDetailScreen), findsOneWidget);
    final dropdown = tester.widget<DropdownButtonFormField<String>>(
      find.byType(DropdownButtonFormField<String>),
    );
    expect(dropdown.initialValue, 'g2');
    expect(find.text('Nhóm 2'), findsOneWidget);
  });

  testWidgets('đặt phòng thành công quay về tự làm mới danh sách gợi ý', (
    tester,
  ) async {
    final fakeBookingRepo = _FakeBookingRepository();
    final bookingVm = BookingViewModel(bookingRepository: fakeBookingRepo);
    addTearDown(bookingVm.dispose);

    await pumpScreen(tester, bookingViewModel: bookingVm);
    await tester.pumpAndSettle();
    final countBefore = repository.loadCount;

    await tester.ensureVisible(find.text('B101'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B101'));
    await tester.pumpAndSettle();

    final submitButton = find.text('Đặt phòng cho nhóm');
    await tester.ensureVisible(submitButton);
    await tester.pumpAndSettle();
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(fakeBookingRepo.lastRoomId, 'r1');
    expect(fakeBookingRepo.lastGroupId, 'g1');
    expect(fakeBookingRepo.lastBookingDate, '2026-12-15');
    expect(fakeBookingRepo.lastSlot, '09:00-11:00');
    expect(find.byType(RoomDetailScreen), findsNothing);
    expect(find.text('Gợi ý phòng'), findsOneWidget);
    expect(repository.loadCount, countBefore + 1);
  });
}
