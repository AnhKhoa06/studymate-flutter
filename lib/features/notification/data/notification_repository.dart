import 'package:sqflite/sqflite.dart';

import '../../../core/database/database_helper.dart';
import 'models/app_notification.dart';

/// Lỗi nghiệp vụ khi thao tác thông báo người dùng.
class NotificationException implements Exception {
  const NotificationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Repository thao tác bảng `notifications` trong SQLite.
class NotificationRepository {
  NotificationRepository({this.database});

  final Database? database;
  static int _idSequence = 0;

  static const Set<String> _allowedTypes = {
    NotificationType.groupInvite,
    NotificationType.bookingResult,
    NotificationType.checkInReminder,
  };

  Future<Database> get _db async =>
      database ?? await DatabaseHelper.instance.database;

  String _nextNotificationId() {
    _idSequence += 1;
    return 'noti_${DateTime.now().microsecondsSinceEpoch}_$_idSequence';
  }

  /// Tạo thông báo mới cho [userId] và lưu vào SQLite.
  Future<AppNotification> createNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
  }) async {
    final trimmedTitle = title.trim();
    final trimmedMessage = message.trim();
    if (trimmedTitle.isEmpty || trimmedMessage.isEmpty) {
      throw const NotificationException(
        'Tiêu đề và nội dung thông báo không được để trống.',
      );
    }
    if (!_allowedTypes.contains(type)) {
      throw const NotificationException('Loại thông báo không hợp lệ.');
    }

    final db = await _db;
    final userRows = await db.query(
      'users',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (userRows.isEmpty) {
      throw const NotificationException('Không tìm thấy người nhận thông báo.');
    }

    final notification = AppNotification(
      id: _nextNotificationId(),
      userId: userId,
      title: trimmedTitle,
      message: trimmedMessage,
      type: type,
      isRead: false,
      createdAt: DateTime.now(),
    );

    await db.insert('notifications', notification.toMap());
    return notification;
  }

  /// Lấy danh sách thông báo của [userId], sắp xếp mới nhất trước.
  Future<List<AppNotification>> getNotificationsForUser(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'notifications',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(AppNotification.fromMap).toList();
  }

  /// Đếm số lượng thông báo chưa đọc của [userId].
  Future<int> getUnreadCount(String userId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) FROM notifications WHERE user_id = ? AND is_read = 0',
      [userId],
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  /// Đánh dấu một thông báo thuộc quyền sở hữu của [userId] là đã đọc.
  Future<void> markAsRead({
    required String notificationId,
    required String userId,
  }) async {
    final db = await _db;
    final updatedRows = await db.update(
      'notifications',
      {'is_read': 1},
      where: 'id = ? AND user_id = ?',
      whereArgs: [notificationId, userId],
    );
    if (updatedRows == 0) {
      throw const NotificationException(
        'Không tìm thấy thông báo hoặc bạn không có quyền cập nhật.',
      );
    }
  }

  /// Đánh dấu toàn bộ thông báo của [userId] là đã đọc.
  Future<void> markAllAsRead(String userId) async {
    final db = await _db;
    await db.update(
      'notifications',
      {'is_read': 1},
      where: 'user_id = ? AND is_read = 0',
      whereArgs: [userId],
    );
  }
}
