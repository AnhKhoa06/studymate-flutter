import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';
import '../services/preferences_service.dart';
import '../services/sync_service.dart';

/// Kết quả của một lần đồng bộ danh mục mẫu.
class SyncResult {
  const SyncResult({
    required this.syncedFromNetwork,
    required this.usedCachedData,
    required this.insertedRooms,
    required this.insertedUsers,
    this.warningMessage,
  });

  final bool syncedFromNetwork;
  final bool usedCachedData;
  final int insertedRooms;
  final int insertedUsers;
  final String? warningMessage;
}

/// Repository điều phối đồng bộ danh mục mẫu từ HTTP vào SQLite.
class SyncRepository {
  SyncRepository({
    required Database database,
    required this._syncService,
    required PreferencesService preferencesService,
  }) : _db = database,
       _prefs = preferencesService;

  final Database _db;
  final SyncService _syncService;
  final PreferencesService _prefs;

  /// Đồng bộ phòng và sinh viên mẫu vào SQLite; giữ nguyên bản ghi đã có theo id.
  Future<SyncResult> syncCatalog() async {
    final hasLocal = await _hasLocalCatalog();

    try {
      final payload = await _syncService.fetchCatalog();
      var insertedRooms = 0;
      var insertedUsers = 0;
      final nowIso = DateTime.now().toUtc().toIso8601String();

      await _db.transaction((txn) async {
        for (final room in payload.rooms) {
          final inserted = await _insertRoomIfMissing(txn, room);
          if (inserted) insertedRooms++;
        }

        for (final student in payload.students) {
          final inserted = await _insertUserIfMissing(txn, student, nowIso);
          if (inserted) insertedUsers++;
        }
      });

      await _prefs.setLastSyncAt(DateTime.now().toUtc());

      return SyncResult(
        syncedFromNetwork: true,
        usedCachedData: false,
        insertedRooms: insertedRooms,
        insertedUsers: insertedUsers,
      );
    } on SyncException catch (e) {
      // Mất mạng nhưng đã có dữ liệu cục bộ thì tiếp tục dùng dữ liệu đã lưu.
      if (hasLocal) {
        return SyncResult(
          syncedFromNetwork: false,
          usedCachedData: true,
          insertedRooms: 0,
          insertedUsers: 0,
          warningMessage: e.message,
        );
      }
      rethrow;
    }
  }

  Future<bool> _hasLocalCatalog() async {
    final roomCount =
        Sqflite.firstIntValue(
          await _db.rawQuery('SELECT COUNT(*) FROM rooms'),
        ) ??
        0;
    final userCount =
        Sqflite.firstIntValue(
          await _db.rawQuery('SELECT COUNT(*) FROM users'),
        ) ??
        0;
    return roomCount > 0 && userCount > 0;
  }

  Future<bool> _insertRoomIfMissing(
    Transaction txn,
    Map<String, dynamic> room,
  ) async {
    final roomId = room['id'] as String?;
    if (roomId == null || roomId.isEmpty) return false;

    final existing = await txn.query(
      'rooms',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [roomId],
      limit: 1,
    );
    if (existing.isNotEmpty) return false;

    final isActive = room['is_active'] == false ? 0 : 1;
    await txn.insert('rooms', {
      'id': roomId,
      'name': room['name'] ?? roomId,
      'building': room['building'] ?? '',
      'capacity': room['capacity'] ?? 4,
      'is_active': isActive,
    });

    final equipmentList = room['equipment'];
    if (equipmentList is List) {
      for (final item in equipmentList) {
        final name = item.toString().trim();
        if (name.isEmpty) continue;
        await txn.insert('room_equipment', {
          'room_id': roomId,
          'equipment_name': name,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }

    return true;
  }

  Future<bool> _insertUserIfMissing(
    Transaction txn,
    Map<String, dynamic> user,
    String nowIso,
  ) async {
    final userId = user['id'] as String?;
    final email = user['email'] as String?;
    if (userId == null || userId.isEmpty || email == null || email.isEmpty) {
      return false;
    }

    final existing = await txn.query(
      'users',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (existing.isNotEmpty) return false;

    final salt = _generateSalt();
    final passwordHash = _hashPassword(AppConstants.demoDefaultPassword, salt);

    await txn.insert('users', {
      'id': userId,
      'email': email,
      'password_hash': passwordHash,
      'password_salt': salt,
      'full_name': user['full_name'] ?? email,
      'role': user['role'] ?? AppConstants.roleStudent,
      'department': user['department'] ?? '',
      'class_name': user['class_name'] ?? '',
      'level': user['level'] ?? 'MEDIUM',
      'goal': user['goal'] ?? 'EXAM_PREP',
      'reputation_score':
          user['reputation_score'] ?? AppConstants.initialReputation,
      'created_at': nowIso,
    });

    final subjects = user['subjects'];
    if (subjects is List) {
      for (final subject in subjects) {
        final name = subject.toString().trim();
        if (name.isEmpty) continue;
        await txn.insert('user_subjects', {
          'user_id': userId,
          'subject_name': name,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }

    final availabilities = user['availabilities'];
    if (availabilities is List) {
      for (final item in availabilities) {
        if (item is! Map<String, dynamic>) continue;
        final day = item['day_of_week'];
        final slot = item['slot'];
        if (day is int && slot is String && slot.isNotEmpty) {
          await txn.insert('availabilities', {
            'user_id': userId,
            'day_of_week': day,
            'slot': slot,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
    }

    return true;
  }

  String _generateSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _hashPassword(String password, String salt) {
    final bytes = utf8.encode('$salt:$password');
    return sha256.convert(bytes).toString();
  }
}
