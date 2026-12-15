import 'package:sqflite/sqflite.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/database_helper.dart';
import '../../auth/data/models/user_profile.dart';
import '../../group/data/models/study_group.dart';
import '../../room/data/models/room.dart';
import 'room_scorer.dart';

class InsightException implements Exception {
  const InsightException(this.message);

  final String message;

  @override
  String toString() => message;
}

class RoomOccupancy {
  const RoomOccupancy({
    required this.roomId,
    required this.roomName,
    required this.occupiedSlots,
    required this.totalSlots,
  });

  final String roomId;
  final String roomName;
  final int occupiedSlots;
  final int totalSlots;

  double get occupancyPercent =>
      totalSlots == 0 ? 0 : occupiedSlots * 100 / totalSlots;
}

class SlotDemand {
  const SlotDemand({required this.slot, required this.bookingCount});

  final String slot;
  final int bookingCount;
}

/// Thống kê chỉ xét phòng đang hoạt động và cả hai ngày biên của khoảng chọn.
class DashboardStats {
  DashboardStats({
    required this.startDate,
    required this.endDate,
    required Iterable<RoomOccupancy> roomOccupancies,
    required Iterable<SlotDemand> slotDemands,
    required this.pendingCount,
  }) : roomOccupancies = List.unmodifiable(roomOccupancies),
       slotDemands = List.unmodifiable(slotDemands);

  final DateTime startDate;
  final DateTime endDate;
  final List<RoomOccupancy> roomOccupancies;

  /// Giảm dần theo số lượt APPROVED/CHECKED_IN, đồng hạng theo giờ bắt đầu.
  final List<SlotDemand> slotDemands;

  /// Số yêu cầu chờ của phòng hoạt động trong khoảng ngày đã chọn.
  final int pendingCount;
}

class InsightRepository {
  InsightRepository({this.database});

  final Database? database;

  Future<Database> get _db async =>
      database ?? await DatabaseHelper.instance.database;

  /// Chỉ lấy nhóm đã tham gia và thành viên ACCEPTED; không đọc email.
  Future<List<StudyGroup>> getSuggestionGroups({required String userId}) async {
    try {
      final db = await _db;
      return await db.transaction<List<StudyGroup>>((txn) async {
        await _requireRole(txn, userId, AppConstants.roleStudent);
        final groupRows = await txn.rawQuery(
          '''
          SELECT sg.* FROM study_groups sg
          JOIN group_members me ON me.group_id = sg.id
          WHERE me.user_id = ? AND me.status = ?
          ORDER BY sg.name, sg.id
          ''',
          [userId, GroupMemberStatus.accepted],
        );
        final memberRows = await txn.rawQuery(
          '''
          SELECT gm.* FROM group_members gm
          JOIN group_members me ON me.group_id = gm.group_id
          WHERE me.user_id = ? AND me.status = ? AND gm.status = ?
          ORDER BY gm.user_id
          ''',
          [userId, GroupMemberStatus.accepted, GroupMemberStatus.accepted],
        );
        final membersByGroup = <String, List<GroupMember>>{};
        for (final row in memberRows) {
          membersByGroup
              .putIfAbsent(row['group_id'] as String, () => [])
              .add(GroupMember.fromMap(row));
        }
        return List<StudyGroup>.unmodifiable([
          for (final row in groupRows)
            StudyGroup.fromMap(
              row,
              members: List.unmodifiable(
                membersByGroup[row['id'] as String] ?? const <GroupMember>[],
              ),
            ),
        ]);
      });
    } on DatabaseException {
      throw const InsightException('Không thể tải nhóm học. Vui lòng thử lại.');
    }
  }

  /// Giữ cả thành viên chưa khai báo giờ rảnh để giao các lịch không bị sai.
  Future<Map<String, List<AvailabilitySlot>>> getGroupAvailabilities({
    required String userId,
    required String groupId,
  }) async {
    try {
      final db = await _db;
      return await db.transaction<Map<String, List<AvailabilitySlot>>>((
        txn,
      ) async {
        await _requireRole(txn, userId, AppConstants.roleStudent);
        final membership = await txn.query(
          'group_members',
          columns: ['id'],
          where: 'group_id = ? AND user_id = ? AND status = ?',
          whereArgs: [groupId, userId, GroupMemberStatus.accepted],
          limit: 1,
        );
        if (membership.isEmpty) {
          throw const InsightException('Bạn chưa tham gia nhóm học này.');
        }
        final rows = await txn.rawQuery(
          '''
          SELECT gm.user_id, a.day_of_week, a.slot
          FROM group_members gm
          LEFT JOIN availabilities a ON a.user_id = gm.user_id
          WHERE gm.group_id = ? AND gm.status = ?
          ORDER BY gm.user_id, a.day_of_week, a.slot
          ''',
          [groupId, GroupMemberStatus.accepted],
        );
        final result = <String, List<AvailabilitySlot>>{};
        for (final row in rows) {
          final slots = result.putIfAbsent(row['user_id'] as String, () => []);
          if (row['day_of_week'] != null && row['slot'] != null) {
            slots.add(
              AvailabilitySlot(
                dayOfWeek: (row['day_of_week'] as num).toInt(),
                slot: row['slot'] as String,
              ),
            );
          }
        }
        return Map<String, List<AvailabilitySlot>>.unmodifiable({
          for (final entry in result.entries)
            entry.key: List<AvailabilitySlot>.unmodifiable(entry.value),
        });
      });
    } on DatabaseException {
      throw const InsightException(
        'Không thể tải giờ rảnh chung. Vui lòng thử lại.',
      );
    }
  }

  /// Dữ liệu cho RoomScorer; chỉ STUDENT được xem gợi ý phòng.
  /// Các ca phải được bên gọi chuyển từ lịch tuần sang ngày cụ thể.
  Future<List<RoomCandidate>> getRoomCandidates({
    required String userId,
    required Iterable<RoomSlot> slots,
  }) async {
    final requested = slots.toSet().toList()
      ..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        return byDate != 0 ? byDate : a.slot.compareTo(b.slot);
      });
    try {
      final db = await _db;
      return await db.transaction<List<RoomCandidate>>((txn) async {
        await _requireRole(txn, userId, AppConstants.roleStudent);
        if (requested.isEmpty) return const <RoomCandidate>[];

        final roomsById = <String, Map<String, Object?>>{};
        final slotsByRoom = <String, List<RoomSlot>>{};
        // Chia nhỏ để không vượt giới hạn tham số của SQLite trên các nền tảng.
        const chunkSize = 200;
        for (var offset = 0; offset < requested.length; offset += chunkSize) {
          final chunk = requested.skip(offset).take(chunkSize).toList();
          final placeholders = List.filled(chunk.length, '(?, ?)').join(', ');
          final rows = await txn.rawQuery(
            '''
            WITH requested(booking_date, slot) AS (VALUES $placeholders)
            SELECT r.*, wanted.booking_date, wanted.slot
            FROM rooms r CROSS JOIN requested wanted
            WHERE r.is_active = ? AND r.capacity > ?
              AND NOT EXISTS (
                SELECT 1 FROM bookings b
                WHERE b.room_id = r.id
                  AND b.booking_date = wanted.booking_date
                  AND b.slot = wanted.slot
                  AND b.status IN (?, ?, ?)
              )
            ORDER BY r.name, r.id, wanted.booking_date, wanted.slot
            ''',
            [
              for (final slot in chunk) ...[_dateKey(slot.date), slot.slot],
              1,
              0,
              'PENDING',
              'APPROVED',
              'CHECKED_IN',
            ],
          );
          for (final row in rows) {
            final id = row['id'] as String;
            roomsById[id] = row;
            slotsByRoom
                .putIfAbsent(id, () => [])
                .add(
                  RoomSlot(
                    date: DateTime.parse(row['booking_date'] as String),
                    slot: row['slot'] as String,
                  ),
                );
          }
        }
        if (roomsById.isEmpty) return const <RoomCandidate>[];

        final equipmentRows = await txn.rawQuery(
          '''
          SELECT e.room_id, e.equipment_name
          FROM room_equipment e JOIN rooms r ON r.id = e.room_id
          WHERE r.is_active = ? AND r.capacity > ?
          ORDER BY e.equipment_name
          ''',
          [1, 0],
        );
        final equipmentByRoom = <String, List<String>>{};
        for (final row in equipmentRows) {
          equipmentByRoom
              .putIfAbsent(row['room_id'] as String, () => [])
              .add(row['equipment_name'] as String);
        }
        final candidates = [
          for (final entry in roomsById.entries)
            RoomCandidate(
              room: Room.fromMap(
                entry.value,
                equipment: equipmentByRoom[entry.key] ?? const [],
              ),
              availableSlots: slotsByRoom[entry.key]!,
            ),
        ];
        candidates.sort((a, b) {
          final byName = a.room.name.compareTo(b.room.name);
          return byName != 0 ? byName : a.room.id.compareTo(b.room.id);
        });
        return List<RoomCandidate>.unmodifiable(candidates);
      });
    } on DatabaseException {
      throw const InsightException(
        'Không thể tải phòng trống. Vui lòng thử lại.',
      );
    }
  }

  /// Lấp đầy và ca cao điểm chỉ tính APPROVED/CHECKED_IN; PENDING đếm riêng.
  /// Tổng ca mỗi phòng = số ngày (gồm hai biên) * 5, không phụ thuộc số thiết bị.
  Future<DashboardStats> getDashboardStats({
    required String managerId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final start = DateTime.utc(startDate.year, startDate.month, startDate.day);
    final end = DateTime.utc(endDate.year, endDate.month, endDate.day);
    if (end.isBefore(start)) {
      throw const InsightException(
        'Ngày kết thúc phải từ ngày bắt đầu trở đi.',
      );
    }
    final totalSlots =
        (end.difference(start).inDays + 1) * AppConstants.studySlots.length;
    final startKey = _dateKey(start);
    final endKey = _dateKey(end);
    // Chỉ thêm placeholder cho cấu trúc SQL; dữ liệu luôn truyền qua tham số.
    final slotPlaceholders = List.filled(
      AppConstants.studySlots.length,
      '?',
    ).join(', ');
    try {
      final db = await _db;
      return await db.transaction((txn) async {
        await _requireRole(txn, managerId, AppConstants.roleManager);
        final roomRows = await txn.rawQuery(
          '''
          SELECT r.id, r.name, COUNT(b.id) AS occupied_slots
          FROM rooms r LEFT JOIN bookings b ON b.room_id = r.id
            AND b.booking_date BETWEEN ? AND ?
            AND b.status IN (?, ?)
            AND b.slot IN ($slotPlaceholders)
          WHERE r.is_active = ? AND r.capacity > ?
          GROUP BY r.id, r.name
          ORDER BY r.name, r.id
          ''',
          [
            startKey,
            endKey,
            'APPROVED',
            'CHECKED_IN',
            ...AppConstants.studySlots,
            1,
            0,
          ],
        );
        final demandRows = await txn.rawQuery(
          '''
          SELECT b.slot, COUNT(b.id) AS booking_count
          FROM bookings b JOIN rooms r ON r.id = b.room_id
          WHERE r.is_active = ? AND r.capacity > ?
            AND b.booking_date BETWEEN ? AND ?
            AND b.status IN (?, ?)
            AND b.slot IN ($slotPlaceholders)
          GROUP BY b.slot
          ''',
          [
            1,
            0,
            startKey,
            endKey,
            'APPROVED',
            'CHECKED_IN',
            ...AppConstants.studySlots,
          ],
        );
        final pendingRows = await txn.rawQuery(
          '''
          SELECT COUNT(b.id) AS pending_count
          FROM bookings b JOIN rooms r ON r.id = b.room_id
          WHERE r.is_active = ? AND r.capacity > ?
            AND b.booking_date BETWEEN ? AND ? AND b.status = ?
            AND b.slot IN ($slotPlaceholders)
          ''',
          [1, 0, startKey, endKey, 'PENDING', ...AppConstants.studySlots],
        );
        final countsBySlot = {
          for (final row in demandRows)
            row['slot'] as String: (row['booking_count'] as num).toInt(),
        };
        final demands =
            [
              for (final slot in AppConstants.studySlots)
                SlotDemand(slot: slot, bookingCount: countsBySlot[slot] ?? 0),
            ]..sort((a, b) {
              final byCount = b.bookingCount.compareTo(a.bookingCount);
              return byCount != 0 ? byCount : a.slot.compareTo(b.slot);
            });
        return DashboardStats(
          startDate: DateTime(start.year, start.month, start.day),
          endDate: DateTime(end.year, end.month, end.day),
          roomOccupancies: [
            for (final row in roomRows)
              RoomOccupancy(
                roomId: row['id'] as String,
                roomName: row['name'] as String,
                occupiedSlots: (row['occupied_slots'] as num).toInt(),
                totalSlots: totalSlots,
              ),
          ],
          slotDemands: demands,
          pendingCount: (pendingRows.single['pending_count'] as num).toInt(),
        );
      });
    } on DatabaseException {
      throw const InsightException('Không thể tải thống kê. Vui lòng thử lại.');
    }
  }

  Future<void> _requireRole(
    DatabaseExecutor db,
    String userId,
    String role,
  ) async {
    final rows = await db.query(
      'users',
      columns: ['id'],
      where: 'id = ? AND role = ?',
      whereArgs: [userId, role],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const InsightException('Phiên không hợp lệ hoặc không có quyền.');
    }
  }

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
