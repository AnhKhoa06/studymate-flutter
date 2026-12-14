import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/features/group/data/models/study_group.dart';
import 'package:studymate/features/room/data/booking_repository.dart';
import 'package:studymate/features/room/data/booking_state.dart';
import 'package:studymate/features/room/data/models/room_booking.dart';
import 'package:studymate/features/room/viewmodels/booking_viewmodel.dart';
import 'package:studymate/features/room/views/weekly_schedule_screen.dart';

class _FakeBookingRepository extends BookingRepository {
  _FakeBookingRepository(this._items);

  final List<RoomBooking> _items;

  @override
  Future<List<RoomBooking>> processExpiredNoShows({DateTime? now}) async {
    final current = now ?? DateTime.now();
    final updated = <RoomBooking>[];
    for (var i = 0; i < _items.length; i++) {
      final b = _items[i];
      if (b.state.isNoShowAt(slotStart: b.slotStart, now: current)) {
        final next = b.copyWith(state: const NoShowBookingState());
        _items[i] = next;
        updated.add(next);
      }
    }
    return updated;
  }

  @override
  Future<List<RoomBooking>> getBookingsForGroup(String groupId) async {
    return _items.where((b) => b.groupId == groupId).toList();
  }

  @override
  Future<RoomBooking> checkIn({
    required String bookingId,
    required String requesterId,
    DateTime? now,
  }) async {
    final index = _items.indexWhere((b) => b.id == bookingId);
    final current = _items[index];
    final nextState = current.state.checkIn(
      slotStart: current.slotStart,
      now: now,
    );
    final updated = current.copyWith(state: nextState);
    _items[index] = updated;
    return updated;
  }

  @override
  Future<RoomBooking> cancelBooking({
    required String bookingId,
    required String requesterId,
  }) async {
    final index = _items.indexWhere((b) => b.id == bookingId);
    final current = _items[index];
    final nextState = current.state.cancel();
    final updated = current.copyWith(state: nextState);
    _items[index] = updated;
    return updated;
  }
}

void main() {
  final sampleGroups = [
    StudyGroup(
      id: 'g1',
      name: 'Nhóm Flutter',
      subject: 'Lập trình di động',
      leaderId: 'u_lich',
      createdAt: DateTime(2026, 12, 15),
    ),
  ];

  testWidgets(
    'check-in trong khung ±15 phút chuyển CHECKED_IN và hủy phòng chuyển CANCELLED',
    (tester) async {
      // Thời điểm hiện tại: 2026-12-15 09:05 (trong khung ±15p của ca 09:00-11:00).
      final now = DateTime(2026, 12, 15, 9, 5);
      final repo = _FakeBookingRepository([
        RoomBooking(
          id: 'bk1',
          roomId: 'r1',
          groupId: 'g1',
          bookedBy: 'u_lich',
          bookingDate: '2026-12-15',
          slot: '09:00-11:00',
          state: const ApprovedBookingState(),
          createdAt: DateTime(2026, 12, 14),
          roomName: 'B101',
          roomBuilding: 'Tòa B',
        ),
        RoomBooking(
          id: 'bk2',
          roomId: 'r2',
          groupId: 'g1',
          bookedBy: 'u_lich',
          bookingDate: '2026-12-16',
          slot: '13:00-15:00',
          state: const PendingBookingState(),
          createdAt: DateTime(2026, 12, 14),
          roomName: 'C201',
          roomBuilding: 'Tòa C',
        ),
      ]);
      final vm = BookingViewModel(bookingRepository: repo);
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: WeeklyScheduleScreen(
            bookingViewModel: vm,
            initialGroups: sampleGroups,
            currentUserId: 'u_lich',
            nowProvider: () => now,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('B101 • Tòa B'), findsOneWidget);
      expect(find.text('C201 • Tòa C'), findsOneWidget);
      expect(find.text('Đã duyệt'), findsOneWidget);
      expect(find.text('Chờ duyệt'), findsOneWidget);

      // Bấm Check-in cho B101.
      await tester.tap(find.widgetWithText(FilledButton, 'Check-in'));
      await tester.pumpAndSettle();
      expect(find.text('Đã check-in'), findsOneWidget);

      // Bấm Hủy phòng cho C201 (lúc này chỉ còn C201 có nút Hủy phòng).
      await tester.tap(find.widgetWithText(OutlinedButton, 'Hủy phòng'));
      await tester.pumpAndSettle();
      expect(find.text('Đã hủy'), findsOneWidget);
    },
  );

  testWidgets('quá hạn check-in tự động cập nhật sang NO_SHOW khi tải lịch', (
    tester,
  ) async {
    // 07:20 đã quá hạn 15 phút của ca 07:00-09:00.
    final now = DateTime(2026, 12, 15, 7, 20);
    final repo = _FakeBookingRepository([
      RoomBooking(
        id: 'bk_late',
        roomId: 'r1',
        groupId: 'g1',
        bookedBy: 'u_lich',
        bookingDate: '2026-12-15',
        slot: '07:00-09:00',
        state: const ApprovedBookingState(),
        createdAt: DateTime(2026, 12, 14),
        roomName: 'B101',
      ),
    ]);
    final vm = BookingViewModel(bookingRepository: repo);
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: WeeklyScheduleScreen(
          bookingViewModel: vm,
          initialGroups: sampleGroups,
          currentUserId: 'u_lich',
          nowProvider: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Vắng mặt'), findsOneWidget);
  });
}
