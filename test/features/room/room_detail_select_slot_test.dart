import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/features/group/data/models/study_group.dart';
import 'package:studymate/features/room/data/booking_repository.dart';
import 'package:studymate/features/room/data/booking_state.dart';
import 'package:studymate/features/room/data/models/room.dart';
import 'package:studymate/features/room/data/models/room_booking.dart';
import 'package:studymate/features/room/viewmodels/booking_viewmodel.dart';
import 'package:studymate/features/room/views/room_detail_screen.dart';

class _FakeBookingRepository extends BookingRepository {
  int createCount = 0;

  @override
  Future<List<RoomBooking>> getBookingsByDateAndSlot({
    required String bookingDate,
    String? slot,
    String? roomId,
  }) async {
    return [
      RoomBooking(
        id: 'bk_busy',
        roomId: roomId ?? 'r1',
        groupId: 'g_other',
        bookedBy: 'u_other',
        bookingDate: bookingDate,
        slot: '07:00-09:00',
        state: const ApprovedBookingState(),
        createdAt: DateTime(2026, 12, 15),
        groupName: 'Nhóm khác',
      ),
    ];
  }

  @override
  Future<RoomBooking> createBooking({
    required String roomId,
    required String groupId,
    required String bookedBy,
    required String bookingDate,
    required String slot,
  }) async {
    createCount += 1;
    return RoomBooking(
      id: 'bk_new_$createCount',
      roomId: roomId,
      groupId: groupId,
      bookedBy: bookedBy,
      bookingDate: bookingDate,
      slot: slot,
      state: const PendingBookingState(),
      createdAt: DateTime(2026, 12, 15),
      roomName: 'B101',
      groupName: 'Nhóm Flutter',
    );
  }
}

void main() {
  const sampleRoom = Room(
    id: 'r1',
    name: 'B101',
    building: 'Tòa B',
    capacity: 6,
    equipment: ['Máy chiếu', 'Bảng trắng'],
  );

  final sampleGroups = [
    StudyGroup(
      id: 'g1',
      name: 'Nhóm Flutter',
      subject: 'Lập trình di động',
      leaderId: 'u_lich',
      createdAt: DateTime(2026, 12, 15),
    ),
  ];

  testWidgets('mở SelectSlotScreen trả về ca đã chọn và đặt phòng thành công', (
    tester,
  ) async {
    final fakeRepo = _FakeBookingRepository();
    final bookingVm = BookingViewModel(bookingRepository: fakeRepo);
    addTearDown(bookingVm.dispose);

    RoomBooking? poppedResult;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  poppedResult = await Navigator.push<RoomBooking>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RoomDetailScreen(
                        room: sampleRoom,
                        initialDate: DateTime(2026, 12, 15),
                        initialSlot: '07:00-09:00',
                        bookingViewModel: bookingVm,
                        bookingRepository: fakeRepo,
                        initialGroups: sampleGroups,
                        currentUserId: 'u_lich',
                        currentUserReputation: 100,
                      ),
                    ),
                  );
                },
                child: const Text('Mở chi tiết'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Mở chi tiết'));
    await tester.pumpAndSettle();

    expect(find.text('B101 • Tòa B'), findsOneWidget);
    expect(find.text('15/12/2026 • 07:00-09:00'), findsOneWidget);

    // Mở SelectSlotScreen và chọn ca trống 09:00-11:00.
    await tester.tap(find.text('Chọn ca'));
    await tester.pumpAndSettle();

    expect(find.text('Chọn ca — B101'), findsOneWidget);
    await tester.tap(find.text('09:00-11:00'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Xác nhận ca học'));
    await tester.pumpAndSettle();

    expect(find.text('15/12/2026 • 09:00-11:00'), findsOneWidget);

    // Xác nhận đặt phòng.
    await tester.tap(find.text('Đặt phòng cho nhóm'));
    await tester.pumpAndSettle();

    expect(fakeRepo.createCount, 1);
    expect(poppedResult, isNotNull);
    expect(poppedResult?.slot, '09:00-11:00');
    expect(poppedResult?.bookingDate, '2026-12-15');
  });

  testWidgets('khóa nút đặt phòng khi điểm uy tín dưới 50', (tester) async {
    final fakeRepo = _FakeBookingRepository();
    final bookingVm = BookingViewModel(bookingRepository: fakeRepo);
    addTearDown(bookingVm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: RoomDetailScreen(
          room: sampleRoom,
          initialDate: DateTime(2026, 12, 15),
          initialSlot: '09:00-11:00',
          bookingViewModel: bookingVm,
          bookingRepository: fakeRepo,
          initialGroups: sampleGroups,
          currentUserId: 'u_lich',
          currentUserReputation: 40,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Điểm uy tín hiện tại (40) dưới 50'),
      findsOneWidget,
    );

    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Đặt phòng cho nhóm'),
    );
    expect(button.onPressed, isNull);
  });
}
