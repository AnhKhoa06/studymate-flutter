import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/features/room/data/booking_repository.dart';
import 'package:studymate/features/room/data/booking_state.dart';
import 'package:studymate/features/room/data/models/room.dart';
import 'package:studymate/features/room/data/models/room_booking.dart';
import 'package:studymate/features/room/data/room_repository.dart';
import 'package:studymate/features/room/viewmodels/room_viewmodel.dart';
import 'package:studymate/features/room/views/room_list_screen.dart';

class _FakeRoomRepository extends RoomRepository {
  @override
  Future<List<Room>> getRooms({
    bool activeOnly = true,
    String? query,
    String? building,
    int? minCapacity,
  }) async {
    return const [
      Room(
        id: 'r1',
        name: 'B101',
        building: 'Tòa B',
        capacity: 6,
        equipment: ['Máy chiếu', 'Bảng trắng'],
      ),
      Room(
        id: 'r2',
        name: 'C201',
        building: 'Tòa C',
        capacity: 10,
        equipment: ['TV', 'Điều hòa'],
      ),
    ];
  }
}

class _FakeBookingRepository extends BookingRepository {
  @override
  Future<List<RoomBooking>> processExpiredNoShows({DateTime? now}) async {
    return const [];
  }

  @override
  Future<List<RoomBooking>> getBookingsByDateAndSlot({
    required String bookingDate,
    String? slot,
    String? roomId,
  }) async {
    if (slot == '07:00-09:00') {
      return [
        RoomBooking(
          id: 'bk1',
          roomId: 'r1',
          groupId: 'g1',
          bookedBy: 'u1',
          bookingDate: bookingDate,
          slot: '07:00-09:00',
          state: const ApprovedBookingState(),
          createdAt: DateTime(2026, 12, 15),
          groupName: 'Nhóm Flutter',
        ),
      ];
    }
    return const [];
  }
}

void main() {
  testWidgets(
    'hiển thị danh sách phòng, lọc tìm kiếm và đổi ca cập nhật trạng thái trống',
    (tester) async {
      final viewModel = RoomViewModel(
        roomRepository: _FakeRoomRepository(),
        bookingRepository: _FakeBookingRepository(),
      );
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RoomListScreen(viewModel: viewModel)),
        ),
      );
      await tester.pumpAndSettle();

      // Ở ca mặc định 07:00-09:00: B101 Đã đặt, C201 Trống.
      expect(find.text('B101 • Tòa B'), findsOneWidget);
      expect(find.text('C201 • Tòa C'), findsOneWidget);
      expect(find.text('Đã đặt'), findsOneWidget);
      expect(find.text('Trống'), findsOneWidget);

      // Chuyển sang ca 09:00-11:00: cả 2 phòng đều Trống.
      await tester.tap(find.text('09:00-11:00'));
      await tester.pumpAndSettle();
      expect(find.text('Trống'), findsNWidgets(2));
      expect(find.text('Đã đặt'), findsNothing);

      // Tìm kiếm theo thiết bị "Máy chiếu": chỉ còn B101.
      await tester.enterText(find.byType(TextField), 'Máy chiếu');
      await tester.pumpAndSettle();
      expect(find.text('B101 • Tòa B'), findsOneWidget);
      expect(find.text('C201 • Tòa C'), findsNothing);
    },
  );
}
