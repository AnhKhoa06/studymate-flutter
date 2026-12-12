import 'package:sqflite/sqflite.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/preferences_service.dart';
import '../../../core/utils/password_hasher.dart';
import 'models/user_profile.dart';

/// Lỗi nghiệp vụ xác thực và hồ sơ người dùng.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Repository xử lý đăng ký, đăng nhập, phiên làm việc và cập nhật hồ sơ.
class AuthRepository {
  AuthRepository({
    required Database database,
    required PreferencesService preferencesService,
  }) : _db = database,
       _prefs = preferencesService;

  final Database _db;
  final PreferencesService _prefs;

  /// Khôi phục người dùng từ phiên đăng nhập đã lưu (null nếu chưa đăng nhập).
  Future<UserProfile?> getCurrentUser() async {
    final userId = _prefs.getCurrentUserId();
    if (userId == null) return null;

    final user = await _loadUserById(userId);
    if (user == null) {
      await _prefs.clearCurrentUserId();
      return null;
    }
    return user;
  }

  /// Đăng nhập bằng email và mật khẩu; báo lỗi chung nếu sai thông tin.
  Future<UserProfile> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final rows = await _db.query(
      'users',
      where: 'LOWER(email) = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );

    if (rows.isEmpty) {
      throw const AuthException('Email hoặc mật khẩu không đúng.');
    }

    final row = rows.first;
    final salt = row['password_salt'] as String? ?? '';
    final expectedHash = row['password_hash'] as String? ?? '';

    final valid = PasswordHasher.verifyPassword(
      password,
      salt: salt,
      expectedHash: expectedHash,
    );
    if (!valid) {
      throw const AuthException('Email hoặc mật khẩu không đúng.');
    }

    final userId = row['id'] as String;
    await _prefs.setCurrentUserId(userId);
    final profile = await _loadUserById(userId);
    if (profile == null) {
      throw const AuthException('Không thể tải thông tin tài khoản.');
    }
    return profile;
  }

  /// Đăng ký tài khoản mới và tự động lưu phiên đăng nhập.
  Future<UserProfile> register({
    required String email,
    required String password,
    required String fullName,
    String department = '',
    String className = '',
    String role = AppConstants.roleStudent,
  }) async {
    if (role != AppConstants.roleStudent && role != AppConstants.roleManager) {
      throw const AuthException('Vai trò tài khoản không hợp lệ.');
    }

    final normalizedEmail = email.trim().toLowerCase();
    final existing = await _db.query(
      'users',
      columns: ['id'],
      where: 'LOWER(email) = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw const AuthException('Email này đã được đăng ký.');
    }

    final hashed = PasswordHasher.hashPassword(password);
    final userId = 'u_${DateTime.now().microsecondsSinceEpoch}';
    final nowIso = DateTime.now().toUtc().toIso8601String();

    await _db.insert('users', {
      'id': userId,
      'email': normalizedEmail,
      'password_hash': hashed.hash,
      'password_salt': hashed.salt,
      'full_name': fullName.trim(),
      'role': role,
      'department': department.trim(),
      'class_name': className.trim(),
      'level': 'MEDIUM',
      'goal': 'EXAM_PREP',
      'reputation_score': AppConstants.initialReputation,
      'created_at': nowIso,
    });

    await _prefs.setCurrentUserId(userId);
    final profile = await _loadUserById(userId);
    if (profile == null) {
      throw const AuthException('Không thể tạo tài khoản lúc này.');
    }
    return profile;
  }

  /// Đăng xuất và xóa id người dùng khỏi phiên cục bộ.
  Future<void> logout() async {
    await _prefs.clearCurrentUserId();
  }

  /// Cập nhật hồ sơ học tập và giờ rảnh (kiểm tra đúng chủ sở hữu phiên).
  Future<UserProfile> updateProfile({
    required String userId,
    required String fullName,
    required String department,
    required String className,
    required String level,
    required String goal,
    required List<String> subjects,
    required List<AvailabilitySlot> availabilities,
  }) async {
    final sessionUserId = _prefs.getCurrentUserId();
    if (sessionUserId == null || sessionUserId != userId) {
      throw const AuthException('Bạn không có quyền cập nhật hồ sơ này.');
    }

    await _db.transaction((txn) async {
      await txn.update(
        'users',
        {
          'full_name': fullName.trim(),
          'department': department.trim(),
          'class_name': className.trim(),
          'level': level,
          'goal': goal,
        },
        where: 'id = ?',
        whereArgs: [userId],
      );

      await txn.delete(
        'user_subjects',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      for (final subject in subjects) {
        final trimmed = subject.trim();
        if (trimmed.isEmpty) continue;
        await txn.insert('user_subjects', {
          'user_id': userId,
          'subject_name': trimmed,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      await txn.delete(
        'availabilities',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      for (final slot in availabilities) {
        await txn.insert('availabilities', {
          'user_id': userId,
          'day_of_week': slot.dayOfWeek,
          'slot': slot.slot,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });

    final updated = await _loadUserById(userId);
    if (updated == null) {
      throw const AuthException('Không tìm thấy hồ sơ sau khi cập nhật.');
    }
    return updated;
  }

  Future<UserProfile?> _loadUserById(String userId) async {
    final userRows = await _db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (userRows.isEmpty) return null;

    final row = userRows.first;
    final subjectRows = await _db.query(
      'user_subjects',
      columns: ['subject_name'],
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'subject_name ASC',
    );
    final availabilityRows = await _db.query(
      'availabilities',
      columns: ['day_of_week', 'slot'],
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'day_of_week ASC, slot ASC',
    );

    return UserProfile(
      id: row['id'] as String,
      email: row['email'] as String,
      fullName: row['full_name'] as String,
      role: row['role'] as String,
      department: row['department'] as String? ?? '',
      className: row['class_name'] as String? ?? '',
      level: row['level'] as String? ?? 'MEDIUM',
      goal: row['goal'] as String? ?? 'EXAM_PREP',
      reputationScore:
          row['reputation_score'] as int? ?? AppConstants.initialReputation,
      subjects: subjectRows
          .map((item) => item['subject_name'] as String)
          .toList(growable: false),
      availabilities: availabilityRows
          .map(
            (item) => AvailabilitySlot(
              dayOfWeek: item['day_of_week'] as int,
              slot: item['slot'] as String,
            ),
          )
          .toList(growable: false),
    );
  }
}
