import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/room/data/booking_repository.dart';
import 'package:studymate/features/room/data/booking_state.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late BookingRepository bookingRepo;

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

  Future<void> seedRoom({
    required String id,
    required String name,
    bool isActive = true,
  }) async {
    await db.insert('rooms', {
      'id': id,
      'name': name,
      'building': 'Tòa B',
      'capacity': 6,
      'is_active': isActive ? 1 : 0,
    });
  }

  Future<void> seedGroup({
    required String id,
    required String name,
    required String leaderId,
    List<String> memberIds = const [],
  }) async {
    final nowIso = DateTime(2026, 12, 15).toIso8601String();
    await db.insert('study_groups', {
      'id': id,
      'name': name,
      'subject': 'Flutter',
      'leader_id': leaderId,
      'created_at': nowIso,
    });
    await db.insert('group_members', {
      'group_id': id,
      'user_id': leaderId,
      'role': AppConstants.groupRoleLeader,
      'status': 'ACCEPTED',
      'joined_at': nowIso,
    });
    for (final memberId in memberIds) {
      await db.insert('group_members', {
        'group_id': id,
        'user_id': memberId,
        'role': AppConstants.groupRoleMember,
        'status': 'ACCEPTED',
        'joined_at': nowIso,
      });
    }
  }

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    bookingRepo = BookingRepository(database: db);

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
      id: 'u_member',
      email: 'member@studymate.edu.vn',
      fullName: 'Thành viên',
    );
    await seedUser(
      id: 'u_low_rep',
      email: 'lowrep@studymate.edu.vn',
      fullName: 'Uy tín thấp',
      reputationScore: 40,
    );

    await seedRoom(id: 'r1', name: 'B101');
    await seedGroup(
      id: 'g1',
      name: 'Nhóm 1',
      leaderId: 'u_leader',
      memberIds: ['u_member', 'u_low_rep'],
    );
    await seedGroup(id: 'g2', name: 'Nhóm 2', leaderId: 'u_member');
  });

  tearDown(() async {
    await db.close();
  });

  group('BookingRepository - đặt phòng và chống đặt trùng', () {
    test('đặt phòng thành công và chặn đặt trùng ca đang giữ chỗ', () async {
      final created = await bookingRepo.createBooking(
        roomId: 'r1',
        groupId: 'g1',
        bookedBy: 'u_leader',
        bookingDate: '2026-12-15',
        slot: '09:00-11:00',
      );

      expect(created.state, const PendingBookingState());
      expect(created.roomName, 'B101');
      expect(created.groupName, 'Nhóm 1');

      // Đặt trùng khi đang PENDING bị chặn.
      await expectLater(
        () => bookingRepo.createBooking(
          roomId: 'r1',
          groupId: 'g2',
          bookedBy: 'u_member',
          bookingDate: '2026-12-15',
          slot: '09:00-11:00',
        ),
        throwsA(isA<BookingException>()),
      );

      // Duyệt sang APPROVED vẫn bị chặn đặt trùng.
      await bookingRepo.approveBooking(
        bookingId: created.id,
        managerId: 'u_manager',
      );
      await expectLater(
        () => bookingRepo.createBooking(
          roomId: 'r1',
          groupId: 'g2',
          bookedBy: 'u_member',
          bookingDate: '2026-12-15',
          slot: '09:00-11:00',
        ),
        throwsA(isA<BookingException>()),
      );

      // Unique index một phần trong SQLite cũng chặn chèn trực tiếp bản ghi trùng.
      await expectLater(
        () => db.insert('bookings', {
          'id': 'bk_direct_dup',
          'room_id': 'r1',
          'group_id': 'g2',
          'booked_by': 'u_member',
          'booking_date': '2026-12-15',
          'slot': '09:00-11:00',
          'status': 'PENDING',
          'created_at': DateTime(2026, 12, 15).toIso8601String(),
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('cho phép đặt lại ca đó sau khi lượt cũ bị hủy', () async {
      final first = await bookingRepo.createBooking(
        roomId: 'r1',
        groupId: 'g1',
        bookedBy: 'u_leader',
        bookingDate: '2026-12-15',
        slot: '09:00-11:00',
      );

      final cancelled = await bookingRepo.cancelBooking(
        bookingId: first.id,
        requesterId: 'u_leader',
      );
      expect(cancelled.state, const CancelledBookingState());

      final rebooked = await bookingRepo.createBooking(
        roomId: 'r1',
        groupId: 'g2',
        bookedBy: 'u_member',
        bookingDate: '2026-12-15',
        slot: '09:00-11:00',
      );
      expect(rebooked.state, const PendingBookingState());
    });

    test('chặn sinh viên có điểm uy tín dưới 50 đặt phòng', () async {
      await expectLater(
        () => bookingRepo.createBooking(
          roomId: 'r1',
          groupId: 'g1',
          bookedBy: 'u_low_rep',
          bookingDate: '2026-12-15',
          slot: '13:00-15:00',
        ),
        throwsA(isA<BookingException>()),
      );
    });
  });

  group('BookingRepository - duyệt, từ chối, check-in và NO_SHOW', () {
    test('MANAGER duyệt/từ chối được; STUDENT không được duyệt', () async {
      final pending1 = await bookingRepo.createBooking(
        roomId: 'r1',
        groupId: 'g1',
        bookedBy: 'u_leader',
        bookingDate: '2026-12-15',
        slot: '07:00-09:00',
      );

      await expectLater(
        () => bookingRepo.approveBooking(
          bookingId: pending1.id,
          managerId: 'u_leader',
        ),
        throwsA(isA<BookingException>()),
      );

      final approved = await bookingRepo.approveBooking(
        bookingId: pending1.id,
        managerId: 'u_manager',
      );
      expect(approved.state, const ApprovedBookingState());

      final pending2 = await bookingRepo.createBooking(
        roomId: 'r1',
        groupId: 'g1',
        bookedBy: 'u_leader',
        bookingDate: '2026-12-15',
        slot: '15:00-17:00',
      );
      final rejected = await bookingRepo.rejectBooking(
        bookingId: pending2.id,
        managerId: 'u_manager',
      );
      expect(rejected.state, const RejectedBookingState());
    });

    test(
      'check-in trong khung ±15 phút thành công, ngoài khung bị chặn',
      () async {
        final booking = await bookingRepo.createBooking(
          roomId: 'r1',
          groupId: 'g1',
          bookedBy: 'u_leader',
          bookingDate: '2026-12-15',
          slot: '09:00-11:00',
        );
        await bookingRepo.approveBooking(
          bookingId: booking.id,
          managerId: 'u_manager',
        );

        // Quá sớm (-20 phút) bị chặn.
        await expectLater(
          () => bookingRepo.checkIn(
            bookingId: booking.id,
            requesterId: 'u_member',
            now: DateTime(2026, 12, 15, 8, 40),
          ),
          throwsA(isA<BookingException>()),
        );

        // Đúng khung (+10 phút) check-in thành công.
        final checkedIn = await bookingRepo.checkIn(
          bookingId: booking.id,
          requesterId: 'u_member',
          now: DateTime(2026, 12, 15, 9, 10),
        );
        expect(checkedIn.state, const CheckedInBookingState());
      },
    );

    test(
      'processExpiredNoShows chuyển NO_SHOW và trừ 10 điểm uy tín',
      () async {
        final overdue = await bookingRepo.createBooking(
          roomId: 'r1',
          groupId: 'g1',
          bookedBy: 'u_leader',
          bookingDate: '2026-12-15',
          slot: '07:00-09:00',
        );
        await bookingRepo.approveBooking(
          bookingId: overdue.id,
          managerId: 'u_manager',
        );

        final stillValid = await bookingRepo.createBooking(
          roomId: 'r1',
          groupId: 'g1',
          bookedBy: 'u_member',
          bookingDate: '2026-12-15',
          slot: '13:00-15:00',
        );
        await bookingRepo.approveBooking(
          bookingId: stillValid.id,
          managerId: 'u_manager',
        );

        // Thời điểm 07:16: ca 07:00 đã quá hạn 15 phút, ca 13:00 chưa quá hạn.
        final marked = await bookingRepo.processExpiredNoShows(
          now: DateTime(2026, 12, 15, 7, 16),
        );

        expect(marked.length, 1);
        expect(marked.first.id, overdue.id);
        expect(marked.first.state, const NoShowBookingState());

        final leaderRow = (await db.query(
          'users',
          columns: ['reputation_score'],
          where: 'id = ?',
          whereArgs: ['u_leader'],
        )).first;
        expect(leaderRow['reputation_score'], 90);

        final memberRow = (await db.query(
          'users',
          columns: ['reputation_score'],
          where: 'id = ?',
          whereArgs: ['u_member'],
        )).first;
        expect(memberRow['reputation_score'], 100);

        final stillApproved = await bookingRepo.getBookingById(stillValid.id);
        expect(stillApproved?.state, const ApprovedBookingState());
      },
    );
  });
}
