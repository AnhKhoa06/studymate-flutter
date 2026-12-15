import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/insight/data/insight_repository.dart';
import 'package:studymate/features/insight/viewmodels/dashboard_viewmodel.dart';

UserProfile _profile(String id, {String role = AppConstants.roleManager}) =>
    UserProfile(
      id: id,
      email: '$id@example.test',
      fullName: id,
      role: role,
      department: '',
      className: '',
      level: 'MEDIUM',
      goal: 'EXAM_PREP',
      reputationScore: 100,
      subjects: const [],
      availabilities: const [],
    );

class _DelayedDashboardRepository extends InsightRepository {
  final pending = <Completer<DashboardStats>>[];

  @override
  Future<DashboardStats> getDashboardStats({
    required String managerId,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final resultCompleter = Completer<DashboardStats>();
    pending.add(resultCompleter);
    return resultCompleter.future;
  }
}

void main() {
  sqfliteFfiInit();

  final firstDay = DateTime(2026, 12, 15);
  final secondDay = DateTime(2026, 12, 16);
  const slots = AppConstants.studySlots;

  late Database db;
  late InsightRepository repository;
  late DashboardViewModel viewModel;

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

  Future<void> load({
    UserProfile? user,
    DateTime? startDate,
    DateTime? endDate,
  }) => viewModel.loadDashboard(
    user: user ?? _profile('manager'),
    startDate: startDate ?? firstDay,
    endDate: endDate ?? secondDay,
  );

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    repository = InsightRepository(database: db);
    viewModel = DashboardViewModel(insightRepository: repository);

    for (final entry in {
      'manager': AppConstants.roleManager,
      'student': AppConstants.roleStudent,
    }.entries) {
      await db.insert('users', {
        'id': entry.key,
        'email': '${entry.key}@example.test',
        'full_name': entry.key,
        'role': entry.value,
        'password_hash': 'test-hash',
        'password_salt': 'test-salt',
        'created_at': firstDay.toIso8601String(),
      });
    }

    await db.insert('study_groups', {
      'id': 'g1',
      'name': 'Nhóm Flutter',
      'subject': 'Flutter',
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

    for (final id in ['r1', 'r2', 'r3', 'inactive']) {
      await db.insert('rooms', {
        'id': id,
        'name': id == 'inactive' ? 'Z999' : id.toUpperCase(),
        'building': 'Tòa A',
        'capacity': 6,
        'is_active': id == 'inactive' ? 0 : 1,
      });
    }

    // 2 ngày x 5 ca = 10 ca mỗi phòng; 3 phòng hoạt động => 30 ca tổng.
    // r1: 2 ca (APPROVED, CHECKED_IN) + 1 PENDING + 1 CANCELLED + 1 NO_SHOW + 1 REJECTED.
    await seedBooking('b1', 'r1', '2026-12-15', slots[0], 'APPROVED');
    await seedBooking('b2', 'r1', '2026-12-15', slots[1], 'CHECKED_IN');
    await seedBooking('b3', 'r1', '2026-12-15', slots[2], 'PENDING');
    await seedBooking('b4', 'r1', '2026-12-15', slots[3], 'CANCELLED');
    await seedBooking('b5', 'r1', '2026-12-15', slots[4], 'NO_SHOW');
    await seedBooking('b6', 'r1', '2026-12-15', slots[0], 'REJECTED');

    // r2: 2 ca (APPROVED ở slots[0], CHECKED_IN ở slots[2]) + 1 PENDING.
    await seedBooking('b7', 'r2', '2026-12-15', slots[0], 'APPROVED');
    await seedBooking('b8', 'r2', '2026-12-16', slots[2], 'CHECKED_IN');
    await seedBooking('b9', 'r2', '2026-12-16', slots[3], 'PENDING');

    // Phòng ngưng hoạt động và ngày ngoài khoảng không được tính.
    await seedBooking('b10', 'inactive', '2026-12-15', slots[0], 'APPROVED');
    await seedBooking('b11', 'inactive', '2026-12-15', slots[1], 'PENDING');
    await seedBooking('b12', 'r3', '2026-12-14', slots[0], 'APPROVED');
    await seedBooking('b13', 'r3', '2026-12-17', slots[0], 'PENDING');
  });

  tearDown(() async {
    viewModel.dispose();
    await db.close();
  });

  test('ban đầu chưa tải, không lỗi và số liệu mặc định bằng 0/rỗng', () {
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.error, isNull);
    expect(viewModel.stats, isNull);
    expect(viewModel.roomOccupancies, isEmpty);
    expect(viewModel.slotDemands, isEmpty);
    expect(viewModel.pendingCount, 0);
    expect(viewModel.activeRoomCount, 0);
    expect(viewModel.totalOccupiedSlots, 0);
    expect(viewModel.totalCapacitySlots, 0);
    expect(viewModel.overallOccupancyPercent, 0);
    expect(viewModel.peakSlot, isNull);
    expect(viewModel.peakSlots, isEmpty);
  });

  test('tải thống kê tổng quan khớp dữ liệu SQLite (lấp đầy, ca cao điểm, PENDING)', () async {
    await load();

    expect(viewModel.isLoading, isFalse);
    expect(viewModel.error, isNull);
    expect(viewModel.stats, isNotNull);
    expect(viewModel.startDate, firstDay);
    expect(viewModel.endDate, secondDay);

    expect(viewModel.activeRoomCount, 3);
    expect(viewModel.roomOccupancies.map((r) => (r.roomId, r.occupiedSlots)), [
      ('r1', 2),
      ('r2', 2),
      ('r3', 0),
    ]);
    expect(viewModel.roomOccupancies.first.totalSlots, 10);
    expect(viewModel.roomOccupancies.first.occupancyPercent, closeTo(20, 1e-9));

    expect(viewModel.totalOccupiedSlots, 4);
    expect(viewModel.totalCapacitySlots, 30);
    expect(viewModel.overallOccupancyPercent, closeTo(400 / 30, 1e-9));

    expect(viewModel.pendingCount, 2);
    expect(viewModel.slotDemands, hasLength(slots.length));
    expect(viewModel.peakSlot?.slot, slots[0]);
    expect(viewModel.peakSlot?.bookingCount, 2);
    expect(viewModel.peakSlots.map((s) => s.slot), [slots[0]]);
  });

  test('notifyListeners báo bắt đầu tải rồi kết thúc tải', () async {
    final states = <bool>[];
    viewModel.addListener(() => states.add(viewModel.isLoading));
    await load();
    expect(states, [true, false]);
  });

  test('refresh cập nhật lại số liệu chính xác khi SQLite thay đổi', () async {
    await load();
    expect(viewModel.pendingCount, 2);
    expect(viewModel.totalOccupiedSlots, 4);

    await db.update(
      'bookings',
      {'status': 'APPROVED'},
      where: 'id = ?',
      whereArgs: ['b3'],
    );
    await viewModel.refresh();

    expect(viewModel.error, isNull);
    expect(viewModel.pendingCount, 1);
    expect(viewModel.totalOccupiedSlots, 5);
    expect(viewModel.roomOccupancies.first.occupiedSlots, 3);
    expect(viewModel.roomOccupancies.first.occupancyPercent, closeTo(30, 1e-9));
  });

  test(
    'setDateRange đổi khoảng ngày cập nhật lại thống kê tương ứng',
    () async {
      await load();
      await viewModel.setDateRange(startDate: secondDay, endDate: secondDay);

      expect(viewModel.error, isNull);
      expect(viewModel.startDate, secondDay);
      expect(viewModel.endDate, secondDay);
      expect(viewModel.totalCapacitySlots, 15);
      expect(viewModel.totalOccupiedSlots, 1);
      expect(viewModel.pendingCount, 1);
      expect(viewModel.peakSlot?.slot, slots[2]);
      expect(viewModel.peakSlot?.bookingCount, 1);
    },
  );

  test('khi không có lượt APPROVED/CHECKED_IN thì peakSlot là null', () async {
    await db.delete('bookings');
    await load();

    expect(viewModel.error, isNull);
    expect(viewModel.totalOccupiedSlots, 0);
    expect(viewModel.overallOccupancyPercent, 0);
    expect(viewModel.pendingCount, 0);
    expect(viewModel.peakSlot, isNull);
    expect(viewModel.peakSlots, isEmpty);
  });

  test('nhiều ca đồng hạng cao nhất được trả về đủ trong peakSlots', () async {
    await seedBooking('b_tie', 'r3', '2026-12-16', slots[2], 'APPROVED');
    await load();

    expect(viewModel.peakSlot?.slot, slots[0]);
    expect(viewModel.peakSlot?.bookingCount, 2);
    expect(viewModel.peakSlots.map((s) => s.slot), [slots[0], slots[2]]);
  });

  test('chặn STUDENT, phiên null, id rỗng và xóa dữ liệu lần trước', () async {
    await load();
    expect(viewModel.stats, isNotNull);

    for (final invalid in [
      _profile('student', role: AppConstants.roleStudent),
      null,
      _profile('   '),
    ]) {
      await viewModel.loadDashboard(
        user: invalid,
        startDate: firstDay,
        endDate: secondDay,
      );
      expect(viewModel.error, 'Cần đăng nhập bằng tài khoản quản lý.');
      expect(viewModel.isLoading, isFalse);
      expect(viewModel.stats, isNull);
      expect(viewModel.roomOccupancies, isEmpty);
      expect(viewModel.pendingCount, 0);
    }
  });

  test('khai sai role MANAGER trên profile vẫn bị Repository chặn', () async {
    await load(user: _profile('student', role: AppConstants.roleManager));

    expect(viewModel.error, 'Phiên không hợp lệ hoặc không có quyền.');
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.stats, isNull);
  });

  test('ngày đảo ngược báo lỗi và tải lại hợp lệ xóa lỗi', () async {
    await load(startDate: secondDay, endDate: firstDay);
    expect(viewModel.error, 'Ngày kết thúc phải từ ngày bắt đầu trở đi.');
    expect(viewModel.stats, isNull);

    await load(startDate: firstDay, endDate: secondDay);
    expect(viewModel.error, isNull);
    expect(viewModel.stats, isNotNull);
  });

  test('clear đặt lại trạng thái về rỗng và thông báo listener', () async {
    await load();
    var notifications = 0;
    viewModel.addListener(() => notifications++);

    viewModel.clear();
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.error, isNull);
    expect(viewModel.stats, isNull);
    expect(viewModel.startDate, isNull);
    expect(viewModel.endDate, isNull);
    expect(notifications, 1);
  });

  test('lỗi SQLite trả thông báo an toàn và kết thúc tải', () async {
    await db.execute('DROP TABLE bookings');
    await load();

    expect(viewModel.error, 'Không thể tải thống kê. Vui lòng thử lại.');
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.stats, isNull);
  });

  test('danh sách trả về là bất biến', () async {
    await load();
    expect(() => viewModel.roomOccupancies.clear(), throwsUnsupportedError);
    expect(() => viewModel.slotDemands.clear(), throwsUnsupportedError);
    expect(() => viewModel.peakSlots.clear(), throwsUnsupportedError);
  });

  group('Yêu cầu bất đồng bộ', () {
    late _DelayedDashboardRepository delayed;
    late DashboardViewModel local;
    var localDisposed = false;

    DashboardStats makeStats(int pendingCount) => DashboardStats(
      startDate: firstDay,
      endDate: secondDay,
      roomOccupancies: const [
        RoomOccupancy(
          roomId: 'r1',
          roomName: 'R1',
          occupiedSlots: 3,
          totalSlots: 10,
        ),
      ],
      slotDemands: [SlotDemand(slot: slots[0], bookingCount: 3)],
      pendingCount: pendingCount,
    );

    setUp(() {
      delayed = _DelayedDashboardRepository();
      local = DashboardViewModel(insightRepository: delayed);
      localDisposed = false;
    });

    tearDown(() {
      if (!localDisposed) local.dispose();
    });

    test('kết quả yêu cầu cũ không ghi đè kết quả mới hơn', () async {
      final firstLoad = local.loadDashboard(
        user: _profile('manager'),
        startDate: firstDay,
        endDate: secondDay,
      );
      final secondLoad = local.refresh();

      delayed.pending[1].complete(makeStats(7));
      await secondLoad;
      delayed.pending[0].complete(makeStats(1));
      await firstLoad;

      expect(local.error, isNull);
      expect(local.isLoading, isFalse);
      expect(local.pendingCount, 7);
    });

    test('lỗi yêu cầu cũ không ghi đè dữ liệu yêu cầu mới', () async {
      final firstLoad = local.loadDashboard(
        user: _profile('manager'),
        startDate: firstDay,
        endDate: secondDay,
      );
      final secondLoad = local.refresh();

      delayed.pending[1].complete(makeStats(5));
      await secondLoad;
      delayed.pending[0].completeError(Exception('SELECT secret_table'));
      await firstLoad;

      expect(local.error, isNull);
      expect(local.pendingCount, 5);
    });

    test(
      'lỗi bất ngờ trả thông báo chung không lộ chi tiết kỹ thuật',
      () async {
        final loading = local.loadDashboard(
          user: _profile('manager'),
          startDate: firstDay,
          endDate: secondDay,
        );
        delayed.pending.single.completeError(Exception('SELECT secret_table'));
        await loading;

        expect(
          local.error,
          'Không thể tải thống kê tổng quan. Vui lòng thử lại.',
        );
        expect(local.isLoading, isFalse);
        expect(local.stats, isNull);
      },
    );

    test('clear khi đang tải hủy kết quả trả về sau đó', () async {
      final loading = local.loadDashboard(
        user: _profile('manager'),
        startDate: firstDay,
        endDate: secondDay,
      );
      local.clear();
      delayed.pending.single.complete(makeStats(4));
      await loading;

      expect(local.isLoading, isFalse);
      expect(local.stats, isNull);
      expect(local.pendingCount, 0);
    });

    test('dispose khi đang tải không phát thông báo hoặc ném lỗi', () async {
      final loading = local.loadDashboard(
        user: _profile('manager'),
        startDate: firstDay,
        endDate: secondDay,
      );
      var notifications = 0;
      local.addListener(() => notifications++);

      local.dispose();
      localDisposed = true;
      delayed.pending.single.complete(makeStats(2));
      await expectLater(loading, completes);
      expect(notifications, 0);
    });
  });
}
