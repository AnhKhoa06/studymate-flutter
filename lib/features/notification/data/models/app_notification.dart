/// Các loại thông báo trong ứng dụng StudyMate.
class NotificationType {
  NotificationType._();

  static const String groupInvite = 'GROUP_INVITE';
  static const String bookingResult = 'BOOKING_RESULT';
  static const String checkInReminder = 'CHECK_IN_REMINDER';
}

/// Thông báo trong ứng dụng tương ứng với bảng `notifications`.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.message,
    required this.type,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final DateTime createdAt;

  /// Tạo [AppNotification] từ dòng dữ liệu SQLite.
  factory AppNotification.fromMap(Map<String, dynamic> map) {
    final rawIsRead = map['is_read'];
    final isRead = rawIsRead is bool ? rawIsRead : (rawIsRead as int) == 1;
    return AppNotification(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      title: map['title'] as String,
      message: map['message'] as String,
      type: map['type'] as String,
      isRead: isRead,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  /// Chuyển đổi sang Map khớp các cột của bảng `notifications`.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'title': title,
      'message': message,
      'type': type,
      'is_read': isRead ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Tạo bản sao với các thuộc tính được cập nhật.
  AppNotification copyWith({
    String? id,
    String? userId,
    String? title,
    String? message,
    String? type,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return AppNotification(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AppNotification &&
            other.id == id &&
            other.userId == userId &&
            other.title == title &&
            other.message == message &&
            other.type == type &&
            other.isRead == isRead &&
            other.createdAt == createdAt);
  }

  @override
  int get hashCode =>
      Object.hash(id, userId, title, message, type, isRead, createdAt);
}
