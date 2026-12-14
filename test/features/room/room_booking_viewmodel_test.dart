import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/notification/data/models/app_notification.dart';
import 'package:studymate/features/notification/data/notification_repository.dart';
import 'package:studymate/features/notification/viewmodels/notification_viewmodel.dart';
import 'package:studymate/features/room/data/booking_repository.dart';
import 'package:studymate/features/room/data/booking_state.dart';
import 'package:studymate/features/room/data/room_repository.dart';
import 'package:studymate/features/room/viewmodels/booking_viewmodel.dart';
import 'package:studymate/features/room/viewmodels/room_viewmodel.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late RoomRepository roomRepo;
  late BookingRepository bookingRepo;
  late NotificationRepository notificationRepo;
  late NotificationViewModel notificationVm;
  late RoomViewModel roomVm;
  late BookingViewModel bookingVm;

  Future<void> seedUser({
    required String id,
    required String email,
    required String fullName,
    String role = AppConstants.roleStudent,
    int reputationScore = 100,
  }) async {
    await db.insert('users', {
      'id': id,
      'email': email,
      'password_hash': 'hash',
      'password_salt': 'salt',
      'full_name': fullName,
      'role': role,
      'reputation_score': reputationScore,
      'created_at': DateTime(2026, 12, 15).toIso8601String(),
    });
  }

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    roomRepo = RoomRepository(database: db);
    bookingRepo = BookingRepository(database: db);
    notificationRepo = NotificationRepository(database: db);
    notificationVm = NotificationViewModel(
      notificationRepository: notificationRepo,
    );
    roomVm = RoomViewModel(
      roomRepository: roomRepo,
      bookingRepository: bookingRepo,
    );
    bookingVm = BookingViewModel(
      bookingRepository: bookingRepo,
      notificationViewModel: notificationVm,
    );

    await seedUser(
      id: 'u_manager',
      email: 'manager@studymate.edu.vn',
      fullName: 'Quản lý',
      role: AppConstants.roleManager,
    );
    await seedUser(
      id: 'u_leader',
      email: 'leader@studymate.edu.vn',
      fullName: 'Trưởng nhóm',
    );
    await seedUser(
      id: 'u_low_rep',
      email: 'low@studymate.edu.vn',
      fullName: 'Uy tín thấp',
      reputationScore: 45,
    );

    final nowIso = DateTime(2026, 12, 15).toIso8601String();
    await db.insert('study_groups', {
      'id': 'g1',
      'name': 'Nhóm Flutter',
      'subject': 'Flutter',
      'leader_id': 'u_leader',
      'created_at': nowIso,
    });
    await db.insert('group_members', {
      'group_id': 'g1',
      'user_id': 'u_leader',
      'role': AppConstants.groupRoleLeader,
      'status': 'ACCEPTED',
      'joined_at': nowIso,
    });
    await db.insert('group_members', {
      'group_id': 'g1',
      'user_id': 'u_low_rep',
      'role': AppConstants.groupRoleMember,
      'status': 'ACCEPTED',
      'joined_at': nowIso,
    });

    await roomRepo.createRoom(
      managerId: 'u_manager',
      name: 'B101',
      building: 'Tòa B',
      capacity: 6,
      equipment: ['Máy chiếu', 'Bảng trắng'],
    );
    await roomRepo.createRoom(
      managerId: 'u_manager',
      name: 'C201',
      building: 'Tòa C',
      capacity: 10,
      equipment: ['TV', 'Điều hòa'],
    );
  });

  tearDown(() async {
    roomVm.dispose();
    bookingVm.dispose();
    notificationVm.dispose();
    await db.close();
  });

  group('RoomViewModel', () {
    test(
      'tải phòng, lọc theo từ khóa và kiểm tra phòng trống theo ca',
      () async {
        await roomVm.loadRooms(
          date: '2026-12-15',
          slot: '09:00-11:00',
          now: DateTime(2026, 12, 15, 8, 0),
        );

        expect(roomVm.isLoading, isFalse);
        expect(roomVm.error, isNull);
        expect(roomVm.rooms.length, 2);

        final b101 = roomVm.rooms.firstWhere((r) => r.name == 'B101');
        final c201 = roomVm.rooms.firstWhere((r) => r.name == 'C201');
        expect(roomVm.isRoomAvailable(b101.id), isTrue);
        expect(roomVm.isRoomAvailable(c201.id), isTrue);

        await bookingVm.createBooking(
          roomId: b101.id,
          groupId: 'g1',
          bookedBy: 'u_leader',
          userReputation: 100,
          bookingDate: '2026-12-15',
          slot: '09:00-11:00',
        );

        await roomVm.selectDateAndSlot(
          date: '2026-12-15',
          slot: '09:00-11:00',
          now: DateTime(2026, 12, 15, 8, 0),
        );
        expect(roomVm.isRoomAvailable(b101.id), isFalse);
        expect(roomVm.isRoomAvailable(c201.id), isTrue);

        roomVm.setSearchQuery('máy chiếu');
        expect(roomVm.rooms.map((r) => r.name), ['B101']);
      },
    );

    test('chặn STUDENT tạo phòng và cho phép MANAGER tạo phòng', () async {
      await roomVm.loadRooms(date: '2026-12-15', slot: '07:00-09:00');

      final failed = await roomVm.createRoom(
        managerId: 'u_leader',
        name: 'A101',
        capacity: 8,
      );
      expect(failed, isNull);
      expect(roomVm.actionError, isNotNull);

      final created = await roomVm.createRoom(
        managerId: 'u_manager',
        name: 'A101',
        building: 'Tòa A',
        capacity: 8,
      );
      expect(created, isNotNull);
      expect(roomVm.actionError, isNull);
      expect(roomVm.rooms.any((r) => r.name == 'A101'), isTrue);
    });
  });

  group('BookingViewModel', () {
    test('chặn đặt phòng khi điểm uy tín dưới 50', () async {
      await roomVm.loadRooms(date: '2026-12-15', slot: '09:00-11:00');
      final b101 = roomVm.rooms.firstWhere((r) => r.name == 'B101');

      final blocked = await bookingVm.createBooking(
        roomId: b101.id,
        groupId: 'g1',
        bookedBy: 'u_low_rep',
        userReputation: 45,
        bookingDate: '2026-12-15',
        slot: '09:00-11:00',
      );

      expect(blocked, isNull);
      expect(bookingVm.actionError, contains('50'));
      expect(bookingVm.groupBookings, isEmpty);
    });

    test('khóa bấm đúp khi đang xử lý đặt phòng', () async {
      await roomVm.loadRooms(date: '2026-12-15', slot: '09:00-11:00');
      final b101 = roomVm.rooms.firstWhere((r) => r.name == 'B101');

      final firstFuture = bookingVm.createBooking(
        roomId: b101.id,
        groupId: 'g1',
        bookedBy: 'u_leader',
        userReputation: 100,
        bookingDate: '2026-12-15',
        slot: '09:00-11:00',
      );

      // Lần gọi thứ 2 khi isSubmitting đang true phải bị bỏ qua.
      expect(bookingVm.isSubmitting, isTrue);
      final secondResult = await bookingVm.createBooking(
        roomId: b101.id,
        groupId: 'g1',
        bookedBy: 'u_leader',
        userReputation: 100,
        bookingDate: '2026-12-15',
        slot: '09:00-11:00',
      );

      final firstResult = await firstFuture;
      expect(firstResult, isNotNull);
      expect(secondResult, isNull);
      expect(bookingVm.isSubmitting, isFalse);
    });

    test(
      'MANAGER duyệt hoặc từ chối cập nhật trạng thái và gửi thông báo kết quả',
      () async {
        await notificationVm.loadNotifications('u_leader');
        await roomVm.loadRooms(date: '2026-12-15', slot: '09:00-11:00');
        final b101 = roomVm.rooms.firstWhere((r) => r.name == 'B101');
        final c201 = roomVm.rooms.firstWhere((r) => r.name == 'C201');

        final bk1 = await bookingVm.createBooking(
          roomId: b101.id,
          groupId: 'g1',
          bookedBy: 'u_leader',
          userReputation: 100,
          bookingDate: '2026-12-15',
          slot: '09:00-11:00',
        );
        final bk2 = await bookingVm.createBooking(
          roomId: c201.id,
          groupId: 'g1',
          bookedBy: 'u_leader',
          userReputation: 100,
          bookingDate: '2026-12-15',
          slot: '13:00-15:00',
        );

        await bookingVm.loadPendingBookings(now: DateTime(2026, 12, 15, 8, 0));
        expect(bookingVm.pendingBookings.length, 2);

        final approved = await bookingVm.approveBooking(
          bookingId: bk1!.id,
          managerId: 'u_manager',
        );
        expect(approved?.state, const ApprovedBookingState());
        expect(bookingVm.pendingBookings.length, 1);

        final rejected = await bookingVm.rejectBooking(
          bookingId: bk2!.id,
          managerId: 'u_manager',
          reason: 'Phòng bảo trì',
        );
        expect(rejected?.state, const RejectedBookingState());
        expect(bookingVm.pendingBookings, isEmpty);

        expect(notificationVm.unreadCount, 2);
        expect(
          notificationVm.notifications.every(
            (n) => n.type == NotificationType.bookingResult,
          ),
          isTrue,
        );
      },
    );
  });
}
