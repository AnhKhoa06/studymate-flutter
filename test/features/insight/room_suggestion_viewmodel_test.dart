import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/group/data/models/study_group.dart';
import 'package:studymate/features/insight/data/insight_repository.dart';
import 'package:studymate/features/insight/data/room_scorer.dart';
import 'package:studymate/features/insight/viewmodels/room_suggestion_viewmodel.dart';
import 'package:studymate/features/room/data/models/room.dart';

UserProfile profile(String id, {String role = AppConstants.roleStudent}) =>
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

class DelayedInsightRepository extends InsightRepository {
  final started = [Completer<void>(), Completer<void>()];
  final pending = <Completer<List<RoomCandidate>>>[];
  bool includeCurrentUser = true;

  @override
  Future<List<StudyGroup>> getSuggestionGroups({
    required String userId,
  }) async => [
    for (final groupId in ['g1', 'g2'])
      StudyGroup(
        id: groupId,
        name: groupId,
        subject: '',
        leaderId: userId,
        createdAt: DateTime(2026, 12, 15),
        members: [
          GroupMember(
            groupId: groupId,
            userId: userId,
            role: AppConstants.groupRoleLeader,
            status: GroupMemberStatus.accepted,
            joinedAt: DateTime(2026, 12, 15),
          ),
        ],
      ),
  ];

  @override
  Future<Map<String, List<AvailabilitySlot>>> getGroupAvailabilities({
    required String userId,
    required String groupId,
  }) async => {
    (includeCurrentUser ? userId : 'other'): const [
      AvailabilitySlot(dayOfWeek: 3, slot: '09:00-11:00'),
    ],
  };

  @override
  Future<List<RoomCandidate>> getRoomCandidates({
    required String userId,
    required Iterable<RoomSlot> slots,
  }) {
    final completer = Completer<List<RoomCandidate>>();
    pending.add(completer);
    started[pending.length - 1].complete();
    return completer.future;
  }
}

void main() {
  sqfliteFfiInit();

  final start = DateTime(2026, 12, 15);
  final end = DateTime(2026, 12, 20);
  const morning = '07:00-09:00';
  const lateMorning = '09:00-11:00';
  const evening = '18:00-20:00';
  late Database db;
  late InsightRepository repository;
  late RoomSuggestionViewModel viewModel;

  Future<void> seedMember(String groupId, String userId, String status) async {
    await db.insert('group_members', {
      'group_id': groupId,
      'user_id': userId,
      'role': AppConstants.groupRoleMember,
      'status': status,
      'joined_at': start.toIso8601String(),
    });
  }

  Future<void> load({UserProfile? user, String? groupId}) =>
      viewModel.loadSuggestions(
        user: user ?? profile('u1'),
        startDate: start,
        endDate: end,
        groupId: groupId,
      );

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    repository = InsightRepository(database: db);
    viewModel = RoomSuggestionViewModel(insightRepository: repository);
    for (final id in ['u1', 'u2', 'invited', 'outsider', 'manager']) {
      await db.insert('users', {
        'id': id,
        'email': '$id@example.test',
        'full_name': id,
        'role': id == 'manager'
            ? AppConstants.roleManager
            : AppConstants.roleStudent,
        'password_hash': 'test-hash',
        'password_salt': 'test-salt',
        'created_at': start.toIso8601String(),
      });
    }
    for (final id in ['g1', 'g2', 'g3', 'g4']) {
      await db.insert('study_groups', {
        'id': id,
        'name': id,
        'subject': 'Flutter',
        'leader_id': id == 'g1' || id == 'g2' ? 'u1' : 'outsider',
        'created_at': start.toIso8601String(),
      });
    }
    await seedMember('g1', 'u1', GroupMemberStatus.accepted);
    await seedMember('g1', 'u2', GroupMemberStatus.accepted);
    await seedMember('g1', 'invited', GroupMemberStatus.pending);
    await seedMember('g1', 'outsider', GroupMemberStatus.rejected);
    await seedMember('g2', 'u1', GroupMemberStatus.accepted);
    await seedMember('g3', 'outsider', GroupMemberStatus.accepted);
    await seedMember('g3', 'u1', GroupMemberStatus.pending);
    await seedMember('g4', 'outsider', GroupMemberStatus.accepted);
    await seedMember('g4', 'u1', GroupMemberStatus.rejected);
    for (final id in ['u1', 'u2']) {
      for (final slot in [
        if (id == 'u1') const AvailabilitySlot(dayOfWeek: 3, slot: morning),
        const AvailabilitySlot(dayOfWeek: 3, slot: lateMorning),
        const AvailabilitySlot(dayOfWeek: 8, slot: evening),
      ]) {
        await db.insert('availabilities', {
          'user_id': id,
          'day_of_week': slot.dayOfWeek,
          'slot': slot.slot,
        });
      }
    }
    for (final id in ['r1', 'r2', 'r3', 'inactive']) {
      await db.insert('rooms', {
        'id': id,
        'name': id,
        'capacity': switch (id) {
          'r1' => 2,
          'r2' => 4,
          _ => 1,
        },
        'is_active': id == 'inactive' ? 0 : 1,
      });
      await db.insert('room_equipment', {
        'room_id': id,
        'equipment_name': id == 'r2' ? 'Bảng' : 'Máy chiếu',
      });
    }
    await db.insert('bookings', {
      'id': 'b1',
      'room_id': 'r1',
      'group_id': 'g1',
      'booked_by': 'u1',
      'booking_date': '2026-12-15',
      'slot': lateMorning,
      'status': 'PENDING',
      'created_at': start.toIso8601String(),
    });
  });

  tearDown(() async {
    viewModel.dispose();
    await db.close();
  });

  test('ban đầu chưa tải, không lỗi, chưa có dữ liệu', () {
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.error, isNull);
    expect(viewModel.groups, isEmpty);
    expect(viewModel.suggestions, isEmpty);
    expect(viewModel.selectedGroupId, isNull);
  });

  test('tải nhóm ACCEPTED, giao lịch và chấm đúng thứ tự phòng', () async {
    await load();
    expect(viewModel.error, isNull);
    expect(viewModel.groups.map((group) => group.id), ['g1', 'g2']);
    expect(viewModel.selectedGroupId, 'g1');
    expect(viewModel.groupSize, 2);
    expect(viewModel.weeklyCommonSlots, const [
      AvailabilitySlot(dayOfWeek: 3, slot: lateMorning),
      AvailabilitySlot(dayOfWeek: 8, slot: evening),
    ]);
    expect(viewModel.commonSlots, [
      RoomSlot(date: start, slot: lateMorning),
      RoomSlot(date: end, slot: evening),
    ]);
    expect(viewModel.suggestions.map((score) => score.room.id), ['r2', 'r1']);
    expect(viewModel.suggestions.map((score) => score.totalScore), [85, 80]);
    expect(
      viewModel.suggestions.every((score) => score.reasons.isNotEmpty),
      isTrue,
    );
  });

  test('notifyListeners báo trạng thái bắt đầu và kết thúc tải', () async {
    final states = <bool>[];
    viewModel.addListener(() => states.add(viewModel.isLoading));
    await load();
    expect(states, [true, false]);
  });

  test('đổi nhóm cập nhật sĩ số, giờ chung và kết quả', () async {
    await load();
    await viewModel.selectGroup('g2');
    expect(viewModel.selectedGroupId, 'g2');
    expect(viewModel.groupSize, 1);
    expect(viewModel.commonSlots, hasLength(3));
    expect(viewModel.suggestions.first.room.id, 'r3');
    expect(viewModel.suggestions.first.totalScore, 100);
  });

  test(
    'lọc đủ thiết bị, chuẩn hóa và bỏ trùng; xóa lọc trả đủ phòng',
    () async {
      await load();
      var notifications = 0;
      viewModel.addListener(() => notifications++);
      await viewModel.setEquipmentFilter([
        ' MÁY CHIẾU ',
        'máy chiếu',
        '',
        '  ',
      ]);
      expect(viewModel.requiredEquipment, ['máy chiếu']);
      expect(viewModel.suggestions.map((score) => score.room.id), ['r1']);
      expect(viewModel.availableEquipment, ['bảng', 'máy chiếu']);
      expect(notifications, 2);
      await viewModel.setEquipmentFilter([]);
      expect(viewModel.suggestions.map((score) => score.room.id), ['r2', 'r1']);
    },
  );

  test('không phòng đáp ứng thiết bị là trạng thái dữ liệu rỗng', () async {
    await load();
    await viewModel.setEquipmentFilter(['Thiết bị không có']);
    expect(viewModel.error, isNull);
    expect(viewModel.suggestions, isEmpty);
    expect(viewModel.availableEquipment, isNotEmpty);
  });

  test('thành viên ACCEPTED chưa có lịch khiến giao giờ rảnh rỗng', () async {
    await db.delete('availabilities', where: 'user_id = ?', whereArgs: ['u2']);
    final schedules = await repository.getGroupAvailabilities(
      userId: 'u1',
      groupId: 'g1',
    );
    expect(schedules.keys, unorderedEquals(['u1', 'u2']));
    expect(schedules['u2'], isEmpty);
    await load();
    expect(viewModel.groupSize, 2);
    expect(viewModel.commonSlots, isEmpty);
    expect(viewModel.suggestions, isEmpty);
    expect(viewModel.error, isNull);
  });

  test(
    'lịch trong khoảng một ngày bỏ phần giờ và không lấy ngày ngoài biên',
    () async {
      await viewModel.loadSuggestions(
        user: profile('u1'),
        startDate: DateTime(2026, 12, 20, 23),
        endDate: DateTime(2026, 12, 20, 1),
      );
      expect(viewModel.commonSlots, [RoomSlot(date: end, slot: evening)]);
      expect(viewModel.startDate, end);
      expect(viewModel.endDate, end);
    },
  );

  test('ngày không khớp lịch tuần trả dữ liệu rỗng', () async {
    await viewModel.loadSuggestions(
      user: profile('u1'),
      startDate: DateTime(2026, 12, 16),
      endDate: DateTime(2026, 12, 16),
    );
    expect(viewModel.error, isNull);
    expect(viewModel.commonSlots, isEmpty);
    expect(viewModel.suggestions, isEmpty);
  });

  test('chưa tham gia nhóm nào thì danh sách rỗng, không lỗi', () async {
    await load(user: profile('invited'));
    expect(viewModel.error, isNull);
    expect(viewModel.groups, isEmpty);
    expect(viewModel.selectedGroupId, isNull);
    expect(viewModel.suggestions, isEmpty);
  });

  test(
    'chặn nhóm đang chờ, bị từ chối hoặc không tồn tại ở ViewModel',
    () async {
      for (final id in ['g3', 'g4', 'missing', "' OR 1=1 --"]) {
        await load(groupId: id);
        expect(viewModel.error, isNotNull);
        expect(viewModel.suggestions, isEmpty);
        expect(viewModel.selectedGroupId, isNull);
      }
    },
  );

  test(
    'Repository chặn người ngoài, lời mời chờ và nhóm không tồn tại',
    () async {
      for (final request in [
        ('outsider', 'g1'),
        ('invited', 'g1'),
        ('u1', 'g3'),
        ('u1', 'missing'),
        ('u1', "' OR 1=1 --"),
      ]) {
        await expectLater(
          repository.getGroupAvailabilities(
            userId: request.$1,
            groupId: request.$2,
          ),
          throwsA(isA<InsightException>()),
        );
      }
    },
  );

  test(
    'Repository kiểm tra tài khoản và vai trò ở cả hai truy vấn mới',
    () async {
      for (final id in ['manager', 'missing', '', "' OR 1=1 --"]) {
        await expectLater(
          repository.getSuggestionGroups(userId: id),
          throwsA(isA<InsightException>()),
        );
        await expectLater(
          repository.getGroupAvailabilities(userId: id, groupId: 'g1'),
          throwsA(isA<InsightException>()),
        );
      }
    },
  );

  test('ViewModel chặn MANAGER và phiên null, xóa kết quả lần trước', () async {
    await load();
    for (final user in [
      profile('manager', role: AppConstants.roleManager),
      null,
      profile(''),
    ]) {
      await viewModel.loadSuggestions(
        user: user,
        startDate: start,
        endDate: end,
      );
      expect(viewModel.error, isNotNull);
      expect(viewModel.isLoading, isFalse);
      expect(viewModel.groups, isEmpty);
      expect(viewModel.suggestions, isEmpty);
    }
  });

  test('khai sai role trên profile vẫn bị kiểm tra lại từ SQLite', () async {
    await load(user: profile('manager'));
    expect(viewModel.error, isNotNull);
    expect(viewModel.groups, isEmpty);
    expect(viewModel.suggestions, isEmpty);
  });

  test(
    'refresh kiểm tra lại thành viên và xóa kết quả khi đã rời nhóm',
    () async {
      await load();
      await db.delete(
        'group_members',
        where: 'user_id = ? AND group_id = ?',
        whereArgs: ['u1', 'g1'],
      );
      await viewModel.refresh();
      expect(viewModel.error, isNotNull);
      expect(viewModel.suggestions, isEmpty);
      expect(viewModel.selectedGroupId, isNull);
    },
  );

  test('đổi tài khoản xóa nhóm và bộ lọc của tài khoản trước', () async {
    await load();
    await viewModel.setEquipmentFilter(['Máy chiếu']);
    await load(user: profile('outsider'));
    expect(viewModel.error, isNull);
    expect(viewModel.groups.map((group) => group.id), ['g3', 'g4']);
    expect(viewModel.selectedGroupId, 'g3');
    expect(viewModel.requiredEquipment, isEmpty);
  });

  test('ngày đảo ngược báo lỗi và tải lại hợp lệ xóa lỗi', () async {
    await viewModel.loadSuggestions(
      user: profile('u1'),
      startDate: end,
      endDate: start,
    );
    expect(viewModel.error, isNotNull);
    expect(viewModel.suggestions, isEmpty);
    await load();
    expect(viewModel.error, isNull);
    expect(viewModel.suggestions, isNotEmpty);
  });

  test('nhóm và lịch được bảo vệ, không lấy email thành viên', () async {
    await load();
    expect(
      viewModel.groups.first.members.every((member) => member.email == null),
      isTrue,
    );
    expect(() => viewModel.groups.clear(), throwsUnsupportedError);
    expect(
      () => viewModel.groups.first.members.clear(),
      throwsUnsupportedError,
    );
    expect(() => viewModel.suggestions.clear(), throwsUnsupportedError);
    expect(() => viewModel.weeklyCommonSlots.clear(), throwsUnsupportedError);
    expect(() => viewModel.commonSlots.clear(), throwsUnsupportedError);
    expect(() => viewModel.requiredEquipment.clear(), throwsUnsupportedError);
    final schedules = await repository.getGroupAvailabilities(
      userId: 'u1',
      groupId: 'g1',
    );
    expect(() => schedules.clear(), throwsUnsupportedError);
    expect(() => schedules['u1']!.clear(), throwsUnsupportedError);
  });

  test('lỗi SQLite có thông báo an toàn và kết thúc trạng thái tải', () async {
    await db.execute('DROP TABLE availabilities');
    await load();
    expect(viewModel.error, 'Không thể tải giờ rảnh chung. Vui lòng thử lại.');
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.suggestions, isEmpty);
  });

  group('Yêu cầu bất đồng bộ', () {
    late DelayedInsightRepository delayed;
    late RoomSuggestionViewModel local;
    var localDisposed = false;

    Future<void> loadLocal() => local.loadSuggestions(
      user: profile('u1'),
      startDate: start,
      endDate: start,
    );

    RoomCandidate room(String id) => RoomCandidate(
      room: Room(id: id, name: id, capacity: 1, equipment: const ['Máy chiếu']),
      availableSlots: [RoomSlot(date: start, slot: lateMorning)],
    );

    setUp(() {
      delayed = DelayedInsightRepository();
      local = RoomSuggestionViewModel(insightRepository: delayed);
      localDisposed = false;
    });

    tearDown(() {
      if (!localDisposed) local.dispose();
    });

    test('kết quả cũ không ghi đè kết quả sau khi đổi thiết bị', () async {
      final oldLoad = loadLocal();
      await delayed.started[0].future;
      final newLoad = local.setEquipmentFilter(['Máy chiếu']);
      await delayed.started[1].future;
      delayed.pending[1].complete([room('new')]);
      await newLoad;
      delayed.pending[0].complete([room('old')]);
      await oldLoad;
      expect(local.suggestions.single.room.id, 'new');
      expect(local.isLoading, isFalse);
      expect(local.requiredEquipment, ['máy chiếu']);
    });

    test('lỗi yêu cầu cũ không ghi đè kết quả sau khi đổi nhóm', () async {
      final oldLoad = loadLocal();
      await delayed.started[0].future;
      final newLoad = local.selectGroup('g2');
      await delayed.started[1].future;
      delayed.pending[1].complete([room('new')]);
      await newLoad;
      delayed.pending[0].completeError(Exception('SELECT private_path'));
      await oldLoad;
      expect(local.error, isNull);
      expect(local.selectedGroupId, 'g2');
      expect(local.suggestions.single.room.id, 'new');
    });

    test('lỗi bất ngờ có thông báo chung và kết thúc tải', () async {
      final loading = loadLocal();
      await delayed.started[0].future;
      delayed.pending.single.completeError(Exception('SELECT private_path'));
      await loading;
      expect(local.error, 'Không thể tải gợi ý phòng. Vui lòng thử lại.');
      expect(local.isLoading, isFalse);
      expect(local.suggestions, isEmpty);
    });

    test(
      'dispose khi đang tải không phát thông báo tiếp hoặc ném lỗi',
      () async {
        final loading = loadLocal();
        await delayed.started[0].future;
        var notifications = 0;
        local.addListener(() => notifications++);
        local.dispose();
        localDisposed = true;
        delayed.pending.single.complete([room('old')]);
        await expectLater(loading, completes);
        expect(notifications, 0);
      },
    );

    test('ViewModel chặn lịch nhóm không chứa người dùng hiện tại', () async {
      delayed.includeCurrentUser = false;
      await loadLocal();
      expect(local.error, isNotNull);
      expect(local.suggestions, isEmpty);
      expect(delayed.pending, isEmpty);
    });
  });
}
