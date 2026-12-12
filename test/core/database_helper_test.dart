import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/database/database_helper.dart';

void main() {
  sqfliteFfiInit();

  late Database db;

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
  });

  tearDown(() async {
    await db.close();
  });

  test('tạo đủ 9 bảng theo thiết kế', () async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
    );
    final createdTables = rows.map((row) => row['name'] as String).toSet();

    expect(createdTables, containsAll(DatabaseHelper.tableNames));
    expect(createdTables.length, DatabaseHelper.tableNames.length);
  });

  test('tạo đủ các index và partial unique index cho bookings', () async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%'",
    );
    final createdIndexes = rows.map((row) => row['name'] as String).toSet();

    expect(
      createdIndexes,
      containsAll([
        'idx_users_email',
        'idx_bookings_room_date_slot',
        'idx_group_members_user_id',
        'idx_bookings_active_slot',
      ]),
    );
  });

  test('bật PRAGMA foreign_keys và chặn bản ghi mồ côi', () async {
    final pragmaRows = await db.rawQuery('PRAGMA foreign_keys');
    expect(pragmaRows.first['foreign_keys'], 1);

    await expectLater(
      db.insert('user_subjects', {
        'user_id': 'u_khong_ton_tai',
        'subject_name': 'Flutter',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('xóa user sẽ cascade xóa môn học liên quan', () async {
    await db.insert('users', {
      'id': 'u1',
      'email': 'khoa@example.com',
      'password_hash': 'hash',
      'password_salt': 'salt',
      'full_name': 'Khoa',
      'role': 'STUDENT',
      'created_at': '2026-12-12T10:00:00Z',
    });
    await db.insert('user_subjects', {
      'user_id': 'u1',
      'subject_name': 'Mobile',
    });

    await db.delete('users', where: 'id = ?', whereArgs: ['u1']);

    final subjects = await db.query(
      'user_subjects',
      where: 'user_id = ?',
      whereArgs: ['u1'],
    );
    expect(subjects, isEmpty);
  });

  test('partial unique index chặn đặt trùng ca đang hoạt động nhưng cho phép đặt lại khi đã hủy', () async {
    await db.insert('users', {
      'id': 'u1',
      'email': 'u1@example.com',
      'password_hash': 'hash',
      'password_salt': 'salt',
      'full_name': 'User 1',
      'role': 'STUDENT',
      'created_at': '2026-12-12T10:00:00Z',
    });
    await db.insert('rooms', {'id': 'r1', 'name': 'B101', 'capacity': 6});
    await db.insert('study_groups', {
      'id': 'g1',
      'name': 'Nhom 1',
      'leader_id': 'u1',
      'created_at': '2026-12-12T10:00:00Z',
    });
    await db.insert('study_groups', {
      'id': 'g2',
      'name': 'Nhom 2',
      'leader_id': 'u1',
      'created_at': '2026-12-12T10:00:00Z',
    });

    await db.insert('bookings', {
      'id': 'b1',
      'room_id': 'r1',
      'group_id': 'g1',
      'booked_by': 'u1',
      'booking_date': '2026-12-15',
      'slot': '07:00-09:00',
      'status': 'PENDING',
      'created_at': '2026-12-12T10:00:00Z',
    });

    await expectLater(
      db.insert('bookings', {
        'id': 'b2',
        'room_id': 'r1',
        'group_id': 'g2',
        'booked_by': 'u1',
        'booking_date': '2026-12-15',
        'slot': '07:00-09:00',
        'status': 'APPROVED',
        'created_at': '2026-12-12T10:05:00Z',
      }),
      throwsA(isA<DatabaseException>()),
    );

    await db.update(
      'bookings',
      {'status': 'CANCELLED'},
      where: 'id = ?',
      whereArgs: ['b1'],
    );

    final insertedId = await db.insert('bookings', {
      'id': 'b3',
      'room_id': 'r1',
      'group_id': 'g2',
      'booked_by': 'u1',
      'booking_date': '2026-12-15',
      'slot': '07:00-09:00',
      'status': 'PENDING',
      'created_at': '2026-12-12T10:10:00Z',
    });
    expect(insertedId, greaterThan(0));
  });
}
