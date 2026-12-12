import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../constants/app_constants.dart';

/// Lớp quản lý kết nối và schema SQLite dùng chung cho toàn ứng dụng.
class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static const List<String> tableNames = [
    'users',
    'user_subjects',
    'availabilities',
    'rooms',
    'room_equipment',
    'study_groups',
    'group_members',
    'bookings',
    'notifications',
  ];

  Database? _database;

  /// Trả về instance SQLite đã khởi tạo, tự động dùng FFI Web khi chạy trên Chrome.
  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
      return openDatabase(
        AppConstants.databaseName,
        version: AppConstants.databaseVersion,
        onConfigure: onConfigure,
        onCreate: onCreate,
        onUpgrade: onUpgrade,
      );
    }

    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, AppConstants.databaseName);
    return openDatabase(
      dbPath,
      version: AppConstants.databaseVersion,
      onConfigure: onConfigure,
      onCreate: onCreate,
      onUpgrade: onUpgrade,
    );
  }

  /// Tạo database trong bộ nhớ phục vụ kiểm thử bằng sqflite_common_ffi.
  static Future<Database> openInMemoryForTest(DatabaseFactory factory) {
    return factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: AppConstants.databaseVersion,
        onConfigure: onConfigure,
        onCreate: onCreate,
        onUpgrade: onUpgrade,
      ),
    );
  }

  /// Bật ràng buộc khóa ngoại trước khi thực thi truy vấn.
  static Future<void> onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  /// Khởi tạo 9 bảng chuẩn hóa 3NF và các index cần thiết.
  static Future<void> onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        password_salt TEXT NOT NULL,
        full_name TEXT NOT NULL,
        role TEXT NOT NULL,
        department TEXT NOT NULL DEFAULT '',
        class_name TEXT NOT NULL DEFAULT '',
        level TEXT NOT NULL DEFAULT 'MEDIUM',
        goal TEXT NOT NULL DEFAULT 'EXAM_PREP',
        reputation_score INTEGER NOT NULL DEFAULT 100,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE user_subjects (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL,
        subject_name TEXT NOT NULL,
        UNIQUE(user_id, subject_name),
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE availabilities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL,
        day_of_week INTEGER NOT NULL,
        slot TEXT NOT NULL,
        UNIQUE(user_id, day_of_week, slot),
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE rooms (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        building TEXT NOT NULL DEFAULT '',
        capacity INTEGER NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE room_equipment (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        room_id TEXT NOT NULL,
        equipment_name TEXT NOT NULL,
        UNIQUE(room_id, equipment_name),
        FOREIGN KEY (room_id) REFERENCES rooms(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE study_groups (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        subject TEXT NOT NULL DEFAULT '',
        leader_id TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (leader_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE group_members (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        group_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        role TEXT NOT NULL,
        status TEXT NOT NULL,
        joined_at TEXT NOT NULL,
        UNIQUE(group_id, user_id),
        FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE bookings (
        id TEXT PRIMARY KEY,
        room_id TEXT NOT NULL,
        group_id TEXT NOT NULL,
        booked_by TEXT NOT NULL,
        booking_date TEXT NOT NULL,
        slot TEXT NOT NULL,
        status TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (room_id) REFERENCES rooms(id) ON DELETE CASCADE,
        FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE,
        FOREIGN KEY (booked_by) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE notifications (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        type TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    // Tạo các index tăng tốc truy vấn và chống đặt trùng phòng.
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_users_email ON users(email)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bookings_room_date_slot '
      'ON bookings(room_id, booking_date, slot)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_group_members_user_id '
      'ON group_members(user_id)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_bookings_active_slot '
      'ON bookings(room_id, booking_date, slot) '
      "WHERE status IN ('PENDING', 'APPROVED', 'CHECKED_IN')",
    );
  }

  /// Điểm mở rộng để nâng cấp schema khi tăng databaseVersion.
  static Future<void> onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {}

  /// Đóng kết nối database hiện tại (nếu đang mở).
  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
