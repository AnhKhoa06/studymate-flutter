import 'package:sqflite/sqflite.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/database_helper.dart';
import '../../auth/data/models/user_profile.dart';
import '../../group/data/models/study_group.dart';

/// Lỗi nghiệp vụ của module tìm bạn. Thông báo an toàn để hiện cho người dùng.
class MatchingException implements Exception {
  const MatchingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Một bạn học ứng viên đọc từ SQLite, chưa chấm điểm.
class MatchCandidate {
  const MatchCandidate({required this.profile, required this.emailRevealed});

  /// Hồ sơ bạn học. Email là chuỗi rỗng nếu chưa được phép xem.
  final UserProfile profile;

  /// True khi đã cùng nhóm (đã chấp nhận lời mời) với người dùng hiện tại.
  final bool emailRevealed;
}

/// Repository truy vấn bạn học từ SQLite: sinh viên, môn học và giờ rảnh.
class MatchingRepository {
  MatchingRepository({this.database});

  final Database? database;

  Future<Database> get _db async =>
      database ?? await DatabaseHelper.instance.database;

  static const String _genericLoadError =
      'Không thể tải dữ liệu bạn học. Vui lòng thử lại.';

  /// Hồ sơ đầy đủ (kể cả email) của chính người dùng đang đăng nhập,
  /// dùng làm mốc để chấm điểm với các bạn học.
  Future<UserProfile> getStudentProfile(String userId) async {
    try {
      final db = await _db;
      final rows = await db.query(
        'users',
        where: 'id = ? AND role = ?',
        whereArgs: [userId, AppConstants.roleStudent],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const MatchingException('Không tìm thấy hồ sơ sinh viên.');
      }

      final subjectRows = await db.query(
        'user_subjects',
        columns: ['subject_name'],
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'subject_name ASC',
      );
      final slotRows = await db.query(
        'availabilities',
        columns: ['day_of_week', 'slot'],
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'day_of_week ASC, slot ASC',
      );

      return _buildProfile(
        rows.first,
        subjects: subjectRows.map((r) => r['subject_name'] as String).toList(),
        availabilities: slotRows.map(_toSlot).toList(),
        email: rows.first['email'] as String,
      );
    } on MatchingException {
      rethrow;
    } on DatabaseException {
      throw const MatchingException(_genericLoadError);
    }
  }

  /// Danh sách sinh viên khác (trừ [currentUserId], trừ MANAGER) kèm môn và giờ rảnh.
  /// Email chỉ có giá trị khi đã cùng nhóm với người dùng hiện tại.
  Future<List<MatchCandidate>> getCandidates(String currentUserId) async {
    try {
      final db = await _db;
      await _requireStudent(db, currentUserId);

      final userRows = await db.query(
        'users',
        where: 'role = ? AND id <> ?',
        whereArgs: [AppConstants.roleStudent, currentUserId],
        orderBy: 'full_name ASC',
      );
      if (userRows.isEmpty) return const [];

      // Mỗi loại dữ liệu chỉ cần một truy vấn, tránh gọi lặp theo từng người.
      final subjectRows = await db.rawQuery(
        '''
        SELECT s.user_id, s.subject_name
        FROM user_subjects s
        JOIN users u ON u.id = s.user_id
        WHERE u.role = ? AND u.id <> ?
        ORDER BY s.subject_name ASC
        ''',
        [AppConstants.roleStudent, currentUserId],
      );
      final slotRows = await db.rawQuery(
        '''
        SELECT a.user_id, a.day_of_week, a.slot
        FROM availabilities a
        JOIN users u ON u.id = a.user_id
        WHERE u.role = ? AND u.id <> ?
        ORDER BY a.day_of_week ASC, a.slot ASC
        ''',
        [AppConstants.roleStudent, currentUserId],
      );

      final subjectsByUser = <String, List<String>>{};
      for (final row in subjectRows) {
        subjectsByUser
            .putIfAbsent(row['user_id'] as String, () => [])
            .add(row['subject_name'] as String);
      }
      final slotsByUser = <String, List<AvailabilitySlot>>{};
      for (final row in slotRows) {
        slotsByUser
            .putIfAbsent(row['user_id'] as String, () => [])
            .add(_toSlot(row));
      }

      final connectedIds = await _connectedUserIds(db, currentUserId);

      return userRows.map((row) {
        final id = row['id'] as String;
        final revealed = connectedIds.contains(id);
        return MatchCandidate(
          emailRevealed: revealed,
          profile: _buildProfile(
            row,
            subjects: subjectsByUser[id] ?? const [],
            availabilities: slotsByUser[id] ?? const [],
            email: revealed ? row['email'] as String : '',
          ),
        );
      }).toList();
    } on MatchingException {
      rethrow;
    } on DatabaseException {
      throw const MatchingException(_genericLoadError);
    }
  }

  // Kiểm tra quyền ở Repository: chỉ STUDENT mới được xem danh sách bạn học.
  Future<void> _requireStudent(Database db, String userId) async {
    final rows = await db.query(
      'users',
      columns: ['role'],
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty || rows.first['role'] != AppConstants.roleStudent) {
      throw const MatchingException('Chỉ sinh viên mới có thể tìm bạn học.');
    }
  }

  // Những người đã cùng nhóm (cả hai đều ACCEPTED) với người dùng hiện tại.
  Future<Set<String>> _connectedUserIds(Database db, String userId) async {
    final rows = await db.rawQuery(
      '''
      SELECT DISTINCT other.user_id AS user_id
      FROM group_members me
      JOIN group_members other ON other.group_id = me.group_id
      WHERE me.user_id = ? AND me.status = ?
        AND other.status = ? AND other.user_id <> ?
      ''',
      [userId, GroupMemberStatus.accepted, GroupMemberStatus.accepted, userId],
    );
    return rows.map((r) => r['user_id'] as String).toSet();
  }

  AvailabilitySlot _toSlot(Map<String, Object?> row) {
    return AvailabilitySlot(
      dayOfWeek: row['day_of_week'] as int,
      slot: row['slot'] as String,
    );
  }

  UserProfile _buildProfile(
    Map<String, Object?> row, {
    required List<String> subjects,
    required List<AvailabilitySlot> availabilities,
    required String email,
  }) {
    return UserProfile(
      id: row['id'] as String,
      email: email,
      fullName: row['full_name'] as String,
      role: row['role'] as String,
      department: row['department'] as String? ?? '',
      className: row['class_name'] as String? ?? '',
      level: row['level'] as String? ?? 'MEDIUM',
      goal: row['goal'] as String? ?? 'EXAM_PREP',
      reputationScore:
          row['reputation_score'] as int? ?? AppConstants.initialReputation,
      subjects: subjects,
      availabilities: availabilities,
    );
  }
}
