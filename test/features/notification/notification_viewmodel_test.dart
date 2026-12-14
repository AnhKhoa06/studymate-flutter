import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/notification/data/models/app_notification.dart';
import 'package:studymate/features/notification/data/notification_repository.dart';
import 'package:studymate/features/notification/viewmodels/notification_viewmodel.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late NotificationRepository repository;
  late NotificationViewModel viewModel;

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    repository = NotificationRepository(database: db);
    viewModel = NotificationViewModel(notificationRepository: repository);

    await db.insert('users', {
      'id': 'u_huy',
      'email': 'huy@studymate.edu.vn',
      'password_hash': 'hash',
      'password_salt': 'salt',
      'full_name': 'Trần Ngọc Huy',
      'role': AppConstants.roleStudent,
      'created_at': DateTime(2026, 12, 14).toIso8601String(),
    });
    await db.insert('users', {
      'id': 'u_other',
      'email': 'other@studymate.edu.vn',
      'password_hash': 'hash',
      'password_salt': 'salt',
      'full_name': 'Sinh viên khác',
      'role': AppConstants.roleStudent,
      'created_at': DateTime(2026, 12, 14).toIso8601String(),
    });
  });

  tearDown(() async {
    viewModel.dispose();
    await db.close();
  });

  test(
    'tạo thông báo, tải danh sách và cập nhật số chưa đọc chính xác',
    () async {
      await viewModel.loadNotifications('u_huy');
      expect(viewModel.notifications, isEmpty);
      expect(viewModel.unreadCount, 0);

      await viewModel.addNotification(
        userId: 'u_huy',
        title: 'Lời mời vào nhóm',
        message: 'Bạn được mời vào nhóm Flutter',
        type: NotificationType.groupInvite,
      );
      await viewModel.addNotification(
        userId: 'u_huy',
        title: 'Kết quả đặt phòng',
        message: 'Phòng B201 đã được duyệt',
        type: NotificationType.bookingResult,
      );

      expect(viewModel.notifications.length, 2);
      expect(viewModel.unreadCount, 2);

      final firstId = viewModel.notifications.first.id;
      await viewModel.markAsRead(firstId);
      expect(viewModel.unreadCount, 1);

      await viewModel.markAllAsRead();
      expect(viewModel.unreadCount, 0);
      expect(viewModel.notifications.every((item) => item.isRead), isTrue);
    },
  );

  test(
    'kiểm tra quyền sở hữu khi đánh dấu đã đọc thông báo của người khác',
    () async {
      final otherNoti = await repository.createNotification(
        userId: 'u_other',
        title: 'Nhắc check-in',
        message: 'Sắp đến giờ check-in phòng A101',
        type: NotificationType.checkInReminder,
      );

      await expectLater(
        repository.markAsRead(notificationId: otherNoti.id, userId: 'u_huy'),
        throwsA(isA<NotificationException>()),
      );
    },
  );
}
