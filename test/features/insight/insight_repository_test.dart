import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/insight/data/insight_repository.dart';
import 'package:studymate/features/insight/data/room_scorer.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late InsightRepository repository;
  final firstDay = DateTime(2026, 12, 15);
  final lastDay = DateTime(2026, 12, 16);
  const slots = AppConstants.studySlots;

  Future<void> seedBooking(
    String id,
    String roomId,
    String date,
    String slot,
    String status,
  ) async {
    await db.insert('bookings', {
      'id': id,
      'room_id': roomId,
      'group_id': 'g1',
      'booked_by': 'student',
      'booking_date': date,
      'slot': slot,
      'status': status,
      'created_at': firstDay.toIso8601String(),
    });
  }

  Future<DashboardStats> loadStats({
    String managerId = 'manager',
    DateTime? startDate,
    DateTime? endDate,
  }) => repository.getDashboardStats(
    managerId: managerId,
    startDate: startDate ?? firstDay,
    endDate: endDate ?? lastDay,
  );

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    repository = InsightRepository(database: db);
    for (final role in {
      'student': AppConstants.roleStudent,
      'manager': AppConstants.roleManager,
      'unknown-role': 'ADMIN',
    }.entries) {
      await db.insert('users', {
        'id': role.key,
        'email': '${role.key}@example.test',
        'password_hash': 'test-hash',
        'password_salt': 'test-salt',
        'full_name': role.key,
        'role': role.value,
        'created_at': firstDay.toIso8601String(),
      });
    }
    await db.insert('study_groups', {
      'id': 'g1',
      'name': 'Nhóm Flutter',
      'leader_id': 'student',
      'created_at': firstDay.toIso8601String(),
    });
    await db.insert('group_members', {
      'group_id': 'g1',
      'user_id': 'student',
      'role': AppConstants.groupRoleLeader,
      'status': 'ACCEPTED',
      'joined_at': firstDay.toIso8601String(),
    });
    for (final id in ['r1', 'r2', 'r3', 'inactive', 'zero-capacity']) {
      await db.insert('rooms', {
        'id': id,
        'name': id,
        'building': 'A',
        'capacity': id == 'zero-capacity' ? 0 : 6,
        'is_active': id == 'inactive' ? 0 : 1,
      });
    }
    for (final equipment in ['Máy chiếu', 'Bảng']) {
      await db.insert('room_equipment', {
        'room_id': 'r1',
        'equipment_name': equipment,
      });
    }
    await db.insert('room_equipment', {
      'room_id': 'r2',
      'equipment_name': 'Bảng',
    });

    await seedBooking('approved-1', 'r1', '2026-12-15', slots[0], 'APPROVED');
    await seedBooking('checked-1', 'r1', '2026-12-15', slots[1], 'CHECKED_IN');
    await seedBooking('pending-1', 'r1', '2026-12-15', slots[2], 'PENDING');
    await seedBooking('cancelled', 'r1', '2026-12-15', slots[3], 'CANCELLED');
    await seedBooking('no-show', 'r1', '2026-12-15', slots[4], 'NO_SHOW');
    // Bản ghi bị từ chối cùng ca không làm tăng số ca lấp đầy.
    await seedBooking('rejected', 'r1', '2026-12-15', slots[0], 'REJECTED');
    await seedBooking('approved-2', 'r2', '2026-12-15', slots[0], 'APPROVED');
    await seedBooking('checked-2', 'r2', '2026-12-16', slots[2], 'CHECKED_IN');
    await seedBooking('pending-2', 'r2', '2026-12-16', slots[3], 'PENDING');
    await seedBooking(
      'inactive-a',
      'inactive',
      '2026-12-15',
      slots[0],
      'APPROVED',
    );
    await seedBooking(
      'inactive-p',
      'inactive',
      '2026-12-15',
      slots[1],
      'PENDING',
    );
    await seedBooking(
      'zero-a',
      'zero-capacity',
      '2026-12-15',
      slots[0],
      'APPROVED',
    );
    await seedBooking(
      'zero-p',
      'zero-capacity',
      '2026-12-15',
      slots[1],
      'PENDING',
    );
    await seedBooking('before', 'r1', '2026-12-14', slots[0], 'APPROVED');
    await seedBooking('after', 'r1', '2026-12-17', slots[0], 'PENDING');
    await seedBooking(
      'invalid-slot',
      'r1',
      '2026-12-15',
      '12:00-13:00',
      'APPROVED',
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Phòng trống', () {
    test(
      'PENDING, APPROVED, CHECKED_IN đều giữ chỗ theo đúng ngày và ca',
      () async {
        final requested = [
          for (final slot in slots) RoomSlot(date: firstDay, slot: slot),
          RoomSlot(date: lastDay, slot: slots[0]),
        ];
        final result = await repository.getRoomCandidates(
          userId: 'student',
          slots: requested,
        );

        expect(result.map((candidate) => candidate.room.id), [
          'r1',
          'r2',
          'r3',
        ]);
        expect(result[0].availableSlots, [
          requested[3],
          requested[4],
          requested[5],
        ]);
        expect(result[1].availableSlots, requested.skip(1).toList());
        expect(result[2].availableSlots, requested);
      },
    );

    test('CANCELLED, REJECTED, NO_SHOW không giữ chỗ', () async {
      await db.delete('bookings', where: 'id = ?', whereArgs: ['approved-1']);
      final requested = [
        for (final index in [0, 3, 4])
          RoomSlot(date: firstDay, slot: slots[index]),
      ];
      final result = await repository.getRoomCandidates(
        userId: 'student',
        slots: requested,
      );
      expect(result.first.room.id, 'r1');
      expect(result.first.availableSlots, requested);
    });

    test(
      'phòng không còn ca trống bị loại, không nhân bản do nhiều thiết bị',
      () async {
        final result = await repository.getRoomCandidates(
          userId: 'student',
          slots: [RoomSlot(date: firstDay, slot: slots[0])],
        );
        expect(result, hasLength(1));
        expect(result.single.room.id, 'r3');
        expect(result.single.room.equipment, isEmpty);
      },
    );

    test('trả đủ thiết bị và loại ca đầu vào trùng lặp', () async {
      final slot = RoomSlot(date: firstDay, slot: slots[3]);
      final result = await repository.getRoomCandidates(
        userId: 'student',
        slots: [slot, slot],
      );
      expect(
        result.first.room.equipment,
        unorderedEquals(['Máy chiếu', 'Bảng']),
      );
      expect(result.first.availableSlots, [slot]);
      expect(result[1].room.equipment, ['Bảng']);
      expect(() => result.clear(), throwsUnsupportedError);
    });

    test('đầu vào rỗng trả danh sách rỗng cho tài khoản hợp lệ', () async {
      expect(
        await repository.getRoomCandidates(userId: 'student', slots: []),
        isEmpty,
      );
    });

    test(
      'chia nhiều ca thành các truy vấn nhỏ và vẫn ghép đúng kết quả',
      () async {
        final requested = [
          for (var day = 1; day <= 205; day++)
            RoomSlot(date: DateTime(2027, 1, day), slot: slots[0]),
        ];
        final result = await repository.getRoomCandidates(
          userId: 'student',
          slots: requested.reversed,
        );
        expect(result, hasLength(3));
        for (final candidate in result) {
          expect(candidate.availableSlots, requested);
        }
      },
    );

    test('dữ liệu truy vấn dùng trực tiếp với RoomScorer', () async {
      final requested = [RoomSlot(date: firstDay, slot: slots[3])];
      final candidates = await repository.getRoomCandidates(
        userId: 'student',
        slots: requested,
      );
      final ranked = const RoomScorer().rank(
        candidates: candidates,
        groupSize: 6,
        commonSlots: requested,
        requiredEquipment: ['Máy chiếu'],
      );
      expect(ranked.first.room.id, 'r1');
      expect(ranked.first.totalScore, 100);
    });
  });

  group('Thống kê GROUP BY', () {
    test('đếm đúng ca sử dụng và tỷ lệ, gồm phòng chưa có booking', () async {
      final stats = await loadStats();
      expect(stats.roomOccupancies.map((room) => room.roomId), [
        'r1',
        'r2',
        'r3',
      ]);
      expect(stats.roomOccupancies.map((room) => room.occupiedSlots), [
        2,
        2,
        0,
      ]);
      expect(stats.roomOccupancies.map((room) => room.totalSlots), [
        10,
        10,
        10,
      ]);
      expect(stats.roomOccupancies.map((room) => room.occupancyPercent), [
        20,
        20,
        0,
      ]);
      expect(stats.startDate, firstDay);
      expect(stats.endDate, lastDay);
    });

    test('ca cao điểm giảm dần, đủ cả ca chưa có lượt sử dụng', () async {
      final stats = await loadStats();
      expect(stats.slotDemands.map((demand) => demand.slot), slots);
      expect(stats.slotDemands.map((demand) => demand.bookingCount), [
        2,
        1,
        1,
        0,
        0,
      ]);
      // Hai phòng có tổng bốn ca sử dụng; thiết bị không làm nhân đôi booking.
      expect(
        stats.slotDemands.fold<int>(0, (sum, item) => sum + item.bookingCount),
        4,
      );
    });

    test(
      'PENDING đếm riêng, loại ngoài khoảng và phòng ngừng hoạt động',
      () async {
        final stats = await loadStats();
        expect(stats.pendingCount, 2);
      },
    );

    test('ca buổi tối lên đầu khi có nhiều lượt sử dụng nhất', () async {
      await seedBooking('evening-1', 'r3', '2026-12-15', slots[4], 'APPROVED');
      await seedBooking(
        'evening-2',
        'r3',
        '2026-12-16',
        slots[4],
        'CHECKED_IN',
      );
      await seedBooking('evening-3', 'r2', '2026-12-15', slots[4], 'APPROVED');
      final stats = await loadStats();
      expect(stats.slotDemands.first.slot, slots[4]);
      expect(stats.slotDemands.first.bookingCount, 3);
      expect(stats.slotDemands[1].slot, slots[0]);
      expect(stats.slotDemands[1].bookingCount, 2);
    });

    test('phòng dùng đủ năm ca trong một ngày đạt 100 phần trăm', () async {
      for (var index = 0; index < slots.length; index++) {
        await seedBooking(
          'full-$index',
          'r3',
          '2026-12-15',
          slots[index],
          'APPROVED',
        );
      }
      final stats = await loadStats(endDate: firstDay);
      final room = stats.roomOccupancies.singleWhere(
        (room) => room.roomId == 'r3',
      );
      expect(room.occupiedSlots, 5);
      expect(room.totalSlots, 5);
      expect(room.occupancyPercent, 100);
    });

    test('khoảng một ngày có 5 ca và bao gồm cả hai thời điểm biên', () async {
      final stats = await loadStats(
        startDate: DateTime(2026, 12, 15, 23),
        endDate: DateTime(2026, 12, 15, 1),
      );
      expect(stats.roomOccupancies.first.totalSlots, 5);
      expect(stats.roomOccupancies.first.occupancyPercent, 40);
      expect(stats.roomOccupancies[1].occupiedSlots, 1);
      expect(stats.pendingCount, 1);
    });

    test('ngày không có booking trả tỷ lệ và số chờ bằng 0', () async {
      final stats = await loadStats(
        startDate: DateTime(2027, 1, 1),
        endDate: DateTime(2027, 1, 1),
      );
      expect(stats.roomOccupancies, hasLength(3));
      expect(
        stats.roomOccupancies.every((room) => room.occupancyPercent == 0),
        isTrue,
      );
      expect(
        stats.slotDemands.every((demand) => demand.bookingCount == 0),
        isTrue,
      );
      expect(stats.pendingCount, 0);
    });

    test('không có phòng hoạt động vẫn trả đủ năm ca với số đếm 0', () async {
      await db.update('rooms', {'is_active': 0});
      final stats = await loadStats();
      expect(stats.roomOccupancies, isEmpty);
      expect(stats.slotDemands, hasLength(5));
      expect(
        stats.slotDemands.every((demand) => demand.bookingCount == 0),
        isTrue,
      );
      expect(stats.pendingCount, 0);
      expect(
        await repository.getRoomCandidates(
          userId: 'student',
          slots: [RoomSlot(date: firstDay, slot: slots[3])],
        ),
        isEmpty,
      );
    });

    test(
      'làm mới phản ánh booking đổi trạng thái, không cache thống kê',
      () async {
        expect((await loadStats()).pendingCount, 2);
        await db.update(
          'bookings',
          {'status': 'APPROVED'},
          where: 'id = ?',
          whereArgs: ['pending-1'],
        );
        final stats = await loadStats();
        expect(stats.pendingCount, 1);
        expect(stats.roomOccupancies.first.occupiedSlots, 3);
        expect(stats.roomOccupancies.first.occupancyPercent, 30);
        final candidates = await repository.getRoomCandidates(
          userId: 'student',
          slots: [RoomSlot(date: firstDay, slot: slots[2])],
        );
        expect(
          candidates.any((candidate) => candidate.room.id == 'r1'),
          isFalse,
        );

        await db.update(
          'bookings',
          {'status': 'CANCELLED'},
          where: 'id = ?',
          whereArgs: ['pending-1'],
        );
        final afterCancel = await repository.getRoomCandidates(
          userId: 'student',
          slots: [RoomSlot(date: firstDay, slot: slots[2])],
        );
        expect(
          afterCancel.any((candidate) => candidate.room.id == 'r1'),
          isTrue,
        );
        expect((await loadStats()).roomOccupancies.first.occupiedSlots, 2);
      },
    );

    test('từ chối khoảng ngày đảo ngược', () async {
      await expectLater(
        loadStats(startDate: lastDay, endDate: firstDay),
        throwsA(isA<InsightException>()),
      );
    });

    test('danh sách thống kê không thể bị thay đổi', () async {
      final stats = await loadStats();
      expect(() => stats.roomOccupancies.clear(), throwsUnsupportedError);
      expect(() => stats.slotDemands.clear(), throwsUnsupportedError);
    });
  });

  group('Phân quyền và lỗi an toàn', () {
    test('chỉ MANAGER thật trong SQLite được xem thống kê', () async {
      for (final id in [
        'student',
        'missing',
        '',
        'unknown-role',
        "' OR 1=1 --",
      ]) {
        await expectLater(
          loadStats(managerId: id),
          throwsA(isA<InsightException>()),
        );
      }
    });

    test(
      'chỉ STUDENT thật được lấy gợi ý, kể cả với danh sách ca rỗng',
      () async {
        for (final id in [
          'manager',
          'missing',
          '',
          'unknown-role',
          "' OR 1=1 --",
        ]) {
          for (final requested in <List<RoomSlot>>[
            [],
            [RoomSlot(date: firstDay, slot: slots[0])],
          ]) {
            await expectLater(
              repository.getRoomCandidates(userId: id, slots: requested),
              throwsA(isA<InsightException>()),
            );
          }
        }
      },
    );

    test('quyền được kiểm tra lại khi tài khoản bị đổi vai trò', () async {
      await loadStats();
      await db.update(
        'users',
        {'role': AppConstants.roleStudent},
        where: 'id = ?',
        whereArgs: ['manager'],
      );
      await expectLater(loadStats(), throwsA(isA<InsightException>()));
    });

    test('lỗi SQLite được thay bằng thông báo không lộ SQL', () async {
      await db.execute('DROP TABLE bookings');
      await expectLater(
        loadStats(),
        throwsA(
          isA<InsightException>().having(
            (error) => error.message,
            'message',
            'Không thể tải thống kê. Vui lòng thử lại.',
          ),
        ),
      );
      await expectLater(
        repository.getRoomCandidates(
          userId: 'student',
          slots: [RoomSlot(date: firstDay, slot: slots[0])],
        ),
        throwsA(
          isA<InsightException>().having(
            (error) => error.message,
            'message',
            'Không thể tải phòng trống. Vui lòng thử lại.',
          ),
        ),
      );
    });
  });
}
