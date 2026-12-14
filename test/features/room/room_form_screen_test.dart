import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/features/room/data/booking_repository.dart';
import 'package:studymate/features/room/data/models/room.dart';
import 'package:studymate/features/room/data/models/room_booking.dart';
import 'package:studymate/features/room/data/room_repository.dart';
import 'package:studymate/features/room/viewmodels/room_viewmodel.dart';
import 'package:studymate/features/room/views/room_form_screen.dart';

class _FakeRoomRepository extends RoomRepository {
  @override
  Future<Room> createRoom({
    required String managerId,
    required String name,
    String building = '',
    required int capacity,
    bool isActive = true,
    List<String> equipment = const [],
  }) async {
    return Room(
      id: 'r_new',
      name: name,
      building: building,
      capacity: capacity,
      isActive: isActive,
      equipment: equipment,
    );
  }

  @override
  Future<Room> updateRoom({
    required String managerId,
    required String roomId,
    required String name,
    String building = '',
    required int capacity,
    bool isActive = true,
    List<String> equipment = const [],
  }) async {
    return Room(
      id: roomId,
      name: name,
      building: building,
      capacity: capacity,
      isActive: isActive,
      equipment: equipment,
    );
  }
}

class _FakeBookingRepository extends BookingRepository {
  @override
  Future<List<RoomBooking>> processExpiredNoShows({DateTime? now}) async {
    return const [];
  }
}

void main() {
  testWidgets('kiểm tra validation và tạo phòng mới trả về Room', (
    tester,
  ) async {
    final vm = RoomViewModel(
      roomRepository: _FakeRoomRepository(),
      bookingRepository: _FakeBookingRepository(),
    );
    addTearDown(vm.dispose);

    Room? returnedRoom;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  returnedRoom = await Navigator.push<Room>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RoomFormScreen(
                        roomViewModel: vm,
                        managerId: 'u_manager',
                      ),
                    ),
                  );
                },
                child: const Text('Mở form'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Mở form'));
    await tester.pumpAndSettle();

    // Bấm Tạo phòng khi chưa nhập gì -> báo lỗi validation.
    await tester.tap(find.text('Tạo phòng'));
    await tester.pumpAndSettle();
    expect(find.text('Vui lòng nhập tên phòng.'), findsOneWidget);
    expect(find.text('Sức chứa phải là số nguyên lớn hơn 0.'), findsOneWidget);

    // Nhập dữ liệu hợp lệ.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tên phòng *'),
      'E401',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tòa nhà'),
      'Tòa E',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sức chứa (số người) *'),
      '12',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Thiết bị (phân tách bằng dấu phẩy)'),
      'Máy chiếu, Điều hòa',
    );

    await tester.tap(find.text('Tạo phòng'));
    await tester.pumpAndSettle();

    expect(returnedRoom, isNotNull);
    expect(returnedRoom?.name, 'E401');
    expect(returnedRoom?.building, 'Tòa E');
    expect(returnedRoom?.capacity, 12);
    expect(returnedRoom?.equipment, ['Máy chiếu', 'Điều hòa']);
  });

  testWidgets('chỉnh sửa phòng điền sẵn dữ liệu và trả về Room đã cập nhật', (
    tester,
  ) async {
    final vm = RoomViewModel(
      roomRepository: _FakeRoomRepository(),
      bookingRepository: _FakeBookingRepository(),
    );
    addTearDown(vm.dispose);

    const existing = Room(
      id: 'r1',
      name: 'B101',
      building: 'Tòa B',
      capacity: 6,
      equipment: ['Máy chiếu', 'Bảng trắng'],
    );
    Room? updatedRoom;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  updatedRoom = await Navigator.push<Room>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RoomFormScreen(
                        room: existing,
                        roomViewModel: vm,
                        managerId: 'u_manager',
                      ),
                    ),
                  );
                },
                child: const Text('Sửa phòng'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Sửa phòng'));
    await tester.pumpAndSettle();

    expect(find.text('B101'), findsOneWidget);
    expect(find.text('Tòa B'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('Máy chiếu, Bảng trắng'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sức chứa (số người) *'),
      '10',
    );
    await tester.tap(find.text('Cập nhật phòng'));
    await tester.pumpAndSettle();

    expect(updatedRoom, isNotNull);
    expect(updatedRoom?.id, 'r1');
    expect(updatedRoom?.capacity, 10);
  });
}
