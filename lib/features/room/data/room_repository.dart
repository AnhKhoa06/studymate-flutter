import 'package:sqflite/sqflite.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/database_helper.dart';
import 'models/room.dart';

/// Ngoại lệ nghiệp vụ khi thao tác dữ liệu phòng học.
class RoomException implements Exception {
  const RoomException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Repository quản lý bảng `rooms` và `room_equipment` trong SQLite.
class RoomRepository {
  RoomRepository({this.database});

  final Database? database;
  static int _idSequence = 0;

  Future<Database> get _db async =>
      database ?? await DatabaseHelper.instance.database;

  String _nextRoomId() {
    _idSequence += 1;
    return 'room_${DateTime.now().microsecondsSinceEpoch}_$_idSequence';
  }

  /// Lấy danh sách phòng kèm thiết bị, hỗ trợ lọc theo trạng thái, từ khóa,
  /// tòa nhà và sức chứa tối thiểu.
  Future<List<Room>> getRooms({
    bool activeOnly = true,
    String? query,
    String? building,
    int? minCapacity,
  }) async {
    final db = await _db;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (activeOnly) {
      whereClauses.add('is_active = ?');
      whereArgs.add(1);
    }

    final normalizedBuilding = building?.trim();
    if (normalizedBuilding != null && normalizedBuilding.isNotEmpty) {
      whereClauses.add('LOWER(building) = ?');
      whereArgs.add(normalizedBuilding.toLowerCase());
    }

    if (minCapacity != null && minCapacity > 0) {
      whereClauses.add('capacity >= ?');
      whereArgs.add(minCapacity);
    }

    final normalizedQuery = query?.trim().toLowerCase();
    if (normalizedQuery != null && normalizedQuery.isNotEmpty) {
      final likePattern = '%$normalizedQuery%';
      whereClauses.add(
        '(LOWER(name) LIKE ? OR LOWER(building) LIKE ? OR EXISTS ('
        'SELECT 1 FROM room_equipment re '
        'WHERE re.room_id = rooms.id AND LOWER(re.equipment_name) LIKE ?'
        '))',
      );
      whereArgs.addAll([likePattern, likePattern, likePattern]);
    }

    final rows = await db.query(
      'rooms',
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'building ASC, name ASC',
    );

    if (rows.isEmpty) return const [];

    final roomIds = rows.map((row) => row['id'] as String).toList();
    final equipmentByRoom = await _fetchEquipmentForRooms(db, roomIds);

    return rows
        .map(
          (row) => Room.fromMap(
            row,
            equipment: equipmentByRoom[row['id'] as String] ?? const [],
          ),
        )
        .toList();
  }

  /// Lấy thông tin chi tiết một phòng theo [roomId], trả về `null` nếu không có.
  Future<Room?> getRoomById(String roomId) async {
    final db = await _db;
    final rows = await db.query(
      'rooms',
      where: 'id = ?',
      whereArgs: [roomId],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final equipmentByRoom = await _fetchEquipmentForRooms(db, [roomId]);
    return Room.fromMap(
      rows.first,
      equipment: equipmentByRoom[roomId] ?? const [],
    );
  }

  /// Lấy danh sách tên thiết bị duy nhất hiện có trong toàn hệ thống.
  Future<List<String>> getAllEquipmentNames() async {
    final db = await _db;
    final rows = await db.query(
      'room_equipment',
      distinct: true,
      columns: ['equipment_name'],
      orderBy: 'equipment_name ASC',
    );
    return rows.map((row) => row['equipment_name'] as String).toList();
  }

  /// Thêm phòng học mới (chỉ dành cho `MANAGER`).
  Future<Room> createRoom({
    required String managerId,
    required String name,
    String building = '',
    required int capacity,
    bool isActive = true,
    List<String> equipment = const [],
  }) async {
    final trimmedName = name.trim();
    final trimmedBuilding = building.trim();
    _validateRoomInput(name: trimmedName, capacity: capacity);

    final db = await _db;
    await _requireManager(db, managerId);

    final duplicate = await db.query(
      'rooms',
      columns: ['id'],
      where: 'LOWER(name) = ?',
      whereArgs: [trimmedName.toLowerCase()],
      limit: 1,
    );
    if (duplicate.isNotEmpty) {
      throw RoomException('Tên phòng "$trimmedName" đã tồn tại.');
    }

    final roomId = _nextRoomId();
    final normalizedEquipment = _normalizeEquipment(equipment);

    await db.transaction((txn) async {
      await txn.insert('rooms', {
        'id': roomId,
        'name': trimmedName,
        'building': trimmedBuilding,
        'capacity': capacity,
        'is_active': isActive ? 1 : 0,
      });

      for (final item in normalizedEquipment) {
        await txn.insert('room_equipment', {
          'room_id': roomId,
          'equipment_name': item,
        });
      }
    });

    final created = await getRoomById(roomId);
    if (created == null) {
      throw const RoomException('Không thể đọc lại phòng vừa tạo.');
    }
    return created;
  }

  /// Cập nhật thông tin phòng và danh sách thiết bị (chỉ dành cho `MANAGER`).
  Future<Room> updateRoom({
    required String managerId,
    required String roomId,
    required String name,
    String building = '',
    required int capacity,
    bool isActive = true,
    List<String> equipment = const [],
  }) async {
    final trimmedName = name.trim();
    final trimmedBuilding = building.trim();
    _validateRoomInput(name: trimmedName, capacity: capacity);

    final db = await _db;
    await _requireManager(db, managerId);

    final existing = await db.query(
      'rooms',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [roomId],
      limit: 1,
    );
    if (existing.isEmpty) {
      throw const RoomException('Không tìm thấy phòng cần cập nhật.');
    }

    final duplicate = await db.query(
      'rooms',
      columns: ['id'],
      where: 'LOWER(name) = ? AND id != ?',
      whereArgs: [trimmedName.toLowerCase(), roomId],
      limit: 1,
    );
    if (duplicate.isNotEmpty) {
      throw RoomException('Tên phòng "$trimmedName" đã tồn tại.');
    }

    final normalizedEquipment = _normalizeEquipment(equipment);

    await db.transaction((txn) async {
      await txn.update(
        'rooms',
        {
          'name': trimmedName,
          'building': trimmedBuilding,
          'capacity': capacity,
          'is_active': isActive ? 1 : 0,
        },
        where: 'id = ?',
        whereArgs: [roomId],
      );

      await txn.delete(
        'room_equipment',
        where: 'room_id = ?',
        whereArgs: [roomId],
      );

      for (final item in normalizedEquipment) {
        await txn.insert('room_equipment', {
          'room_id': roomId,
          'equipment_name': item,
        });
      }
    });

    final updated = await getRoomById(roomId);
    if (updated == null) {
      throw const RoomException('Không thể đọc lại phòng vừa cập nhật.');
    }
    return updated;
  }

  Future<void> _requireManager(Database db, String managerId) async {
    final userRows = await db.query(
      'users',
      columns: ['id', 'role'],
      where: 'id = ?',
      whereArgs: [managerId],
      limit: 1,
    );
    if (userRows.isEmpty) {
      throw const RoomException('Không tìm thấy tài khoản quản lý.');
    }
    if (userRows.first['role'] != AppConstants.roleManager) {
      throw const RoomException(
        'Chỉ quản lý (MANAGER) mới có quyền thêm hoặc sửa phòng.',
      );
    }
  }

  void _validateRoomInput({required String name, required int capacity}) {
    if (name.isEmpty) {
      throw const RoomException('Tên phòng không được để trống.');
    }
    if (capacity <= 0) {
      throw const RoomException('Sức chứa phòng phải lớn hơn 0.');
    }
  }

  List<String> _normalizeEquipment(List<String> raw) {
    final seen = <String>{};
    final result = <String>[];
    for (final item in raw) {
      final trimmed = item.trim();
      if (trimmed.isEmpty) continue;
      final key = trimmed.toLowerCase();
      if (seen.add(key)) {
        result.add(trimmed);
      }
    }
    return result;
  }

  Future<Map<String, List<String>>> _fetchEquipmentForRooms(
    Database db,
    List<String> roomIds,
  ) async {
    if (roomIds.isEmpty) return const {};

    final placeholders = List.filled(roomIds.length, '?').join(', ');
    final rows = await db.query(
      'room_equipment',
      columns: ['room_id', 'equipment_name'],
      where: 'room_id IN ($placeholders)',
      whereArgs: roomIds,
      orderBy: 'equipment_name ASC',
    );

    final map = <String, List<String>>{};
    for (final row in rows) {
      final roomId = row['room_id'] as String;
      final name = row['equipment_name'] as String;
      map.putIfAbsent(roomId, () => []).add(name);
    }
    return map;
  }
}
