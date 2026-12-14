import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/features/notification/data/models/app_notification.dart';
import 'package:studymate/features/notification/data/notification_repository.dart';
import 'package:studymate/features/notification/viewmodels/notification_viewmodel.dart';
import 'package:studymate/features/room/data/booking_repository.dart';
import 'package:studymate/features/room/data/booking_state.dart';
import 'package:studymate/features/room/data/models/room_booking.dart';
import 'package:studymate/features/room/viewmodels/booking_viewmodel.dart';
import 'package:studymate/features/room/views/booking_approval_screen.dart';

class _FakeBookingRepository extends BookingRepository {
  _FakeBookingRepository(this._items);

  final List<RoomBooking> _items;

  @override
  Future<List<RoomBooking>> processExpiredNoShows({DateTime? now}) async {
    return const [];
  }

  @override
  Future<List<RoomBooking>> getPendingBookings() async {
    return _items.where((b) => b.state == const PendingBookingState()).toList();
  }

  @override
  Future<RoomBooking> approveBooking({
    required String bookingId,
    required String managerId,
  }) async {
    final index = _items.indexWhere((b) => b.id == bookingId);
    final updated = _items[index].copyWith(state: const ApprovedBookingState());
    _items[index] = updated;
    return updated;
  }

  @override
  Future<RoomBooking> rejectBooking({
    required String bookingId,
    required String managerId,
  }) async {
    final index = _items.indexWhere((b) => b.id == bookingId);
    final updated = _items[index].copyWith(state: const RejectedBookingState());
    _items[index] = updated;
    return updated;
  }
}

class _FakeNotificationRepository extends NotificationRepository {
  final List<AppNotification> created = [];

  @override
  Future<AppNotification> createNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
  }) async {
    final item = AppNotification(
      id: 'n_${created.length + 1}',
      userId: userId,
      title: title,
      message: message,
      type: type,
      isRead: false,
      createdAt: DateTime(2026, 12, 15),
    );
    created.add(item);
    return item;
  }
}

void main() {
  testWidgets(
    'MANAGER duyệt và từ chối yêu cầu cập nhật danh sách và sinh thông báo',
    (tester) async {
      final bookingRepo = _FakeBookingRepository([
        RoomBooking(
          id: 'bk1',
          roomId: 'r1',
          groupId: 'g1',
          bookedBy: 'u_lich',
          bookingDate: '2026-12-15',
          slot: '09:00-11:00',
          state: const PendingBookingState(),
          createdAt: DateTime(2026, 12, 15),
          roomName: 'B101',
          roomBuilding: 'Tòa B',
          groupName: 'Nhóm Flutter',
          bookedByName: 'Bùi Hoàng Lịch',
        ),
        RoomBooking(
          id: 'bk2',
          roomId: 'r2',
          groupId: 'g2',
          bookedBy: 'u_huy',
          bookingDate: '2026-12-15',
          slot: '13:00-15:00',
          state: const PendingBookingState(),
          createdAt: DateTime(2026, 12, 15),
          roomName: 'C201',
          roomBuilding: 'Tòa C',
          groupName: 'Nhóm CTDL',
          bookedByName: 'Trần Ngọc Huy',
        ),
      ]);
      final notificationRepo = _FakeNotificationRepository();
      final notificationVm = NotificationViewModel(
        notificationRepository: notificationRepo,
      );
      final bookingVm = BookingViewModel(
        bookingRepository: bookingRepo,
        notificationViewModel: notificationVm,
      );
      addTearDown(bookingVm.dispose);
      addTearDown(notificationVm.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BookingApprovalScreen(
              bookingViewModel: bookingVm,
              currentUserId: 'u_manager',
              isManagerOverride: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('B101 • Tòa B'), findsOneWidget);
      expect(find.text('C201 • Tòa C'), findsOneWidget);

      // Duyệt yêu cầu đầu tiên (B101).
      await tester.tap(find.widgetWithText(FilledButton, 'Duyệt').first);
      await tester.pumpAndSettle();

      expect(find.text('B101 • Tòa B'), findsNothing);
      expect(find.text('C201 • Tòa C'), findsOneWidget);

      // Từ chối yêu cầu còn lại (C201).
      await tester.tap(find.widgetWithText(OutlinedButton, 'Từ chối').first);
      await tester.pumpAndSettle();

      expect(
        find.text('Không có yêu cầu đặt phòng nào đang chờ duyệt.'),
        findsOneWidget,
      );
      expect(notificationRepo.created.length, 2);
      expect(
        notificationRepo.created.every(
          (n) => n.type == NotificationType.bookingResult,
        ),
        isTrue,
      );
    },
  );

  testWidgets('chặn hiển thị danh sách duyệt nếu không phải MANAGER', (
    tester,
  ) async {
    final bookingRepo = _FakeBookingRepository(const []);
    final bookingVm = BookingViewModel(bookingRepository: bookingRepo);
    addTearDown(bookingVm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BookingApprovalScreen(
            bookingViewModel: bookingVm,
            currentUserId: 'u_student',
            isManagerOverride: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Chỉ quản lý (MANAGER) mới có quyền duyệt yêu cầu đặt phòng.'),
      findsOneWidget,
    );
  });
}
