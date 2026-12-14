import 'package:flutter/foundation.dart';

import '../data/models/app_notification.dart';
import '../data/notification_repository.dart';

/// ViewModel dùng chung quản lý danh sách thông báo và số lượng chưa đọc.
class NotificationViewModel extends ChangeNotifier {
  NotificationViewModel({
    required NotificationRepository notificationRepository,
  }) : _repository = notificationRepository;

  final NotificationRepository _repository;

  bool _isLoading = false;
  String? _error;
  List<AppNotification> _notifications = const [];
  int _unreadCount = 0;
  String? _currentUserId;

  bool get isLoading => _isLoading;
  String? get error => _error;
  List<AppNotification> get notifications => _notifications;
  int get unreadCount => _unreadCount;

  /// Tải danh sách thông báo và số chưa đọc cho [userId].
  Future<void> loadNotifications(String userId) async {
    _currentUserId = userId;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final items = await _repository.getNotificationsForUser(userId);
      final unread = await _repository.getUnreadCount(userId);
      _notifications = items;
      _unreadCount = unread;
    } on NotificationException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Không thể tải danh sách thông báo.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Tạo thông báo mới và cập nhật ngay badge nếu trùng người dùng đang xem.
  Future<bool> addNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
  }) async {
    try {
      final created = await _repository.createNotification(
        userId: userId,
        title: title,
        message: message,
        type: type,
      );
      if (userId == _currentUserId) {
        _notifications = [created, ..._notifications];
        _unreadCount += 1;
        notifyListeners();
      }
      return true;
    } on NotificationException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Không thể tạo thông báo mới.';
      notifyListeners();
      return false;
    }
  }

  /// Đánh dấu một thông báo là đã đọc và giảm số chưa đọc tương ứng.
  Future<void> markAsRead(String notificationId) async {
    final userId = _currentUserId;
    if (userId == null) {
      return;
    }

    try {
      await _repository.markAsRead(
        notificationId: notificationId,
        userId: userId,
      );
      _notifications = _notifications
          .map(
            (item) =>
                item.id == notificationId ? item.copyWith(isRead: true) : item,
          )
          .toList();
      _unreadCount = _notifications.where((item) => !item.isRead).length;
      _error = null;
      notifyListeners();
    } on NotificationException catch (e) {
      _error = e.message;
      notifyListeners();
    } catch (_) {
      _error = 'Không thể cập nhật trạng thái thông báo.';
      notifyListeners();
    }
  }

  /// Đánh dấu tất cả thông báo của người dùng hiện tại là đã đọc.
  Future<void> markAllAsRead() async {
    final userId = _currentUserId;
    if (userId == null) {
      return;
    }

    try {
      await _repository.markAllAsRead(userId);
      _notifications = _notifications
          .map((item) => item.copyWith(isRead: true))
          .toList();
      _unreadCount = 0;
      _error = null;
      notifyListeners();
    } on NotificationException catch (e) {
      _error = e.message;
      notifyListeners();
    } catch (_) {
      _error = 'Không thể đánh dấu đã đọc tất cả thông báo.';
      notifyListeners();
    }
  }

  /// Xóa dữ liệu thông báo trong bộ nhớ khi người dùng đăng xuất.
  void clear() {
    _currentUserId = null;
    _notifications = const [];
    _unreadCount = 0;
    _error = null;
    _isLoading = false;
    notifyListeners();
  }
}
