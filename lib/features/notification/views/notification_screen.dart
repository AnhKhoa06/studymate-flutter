import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../auth/viewmodels/auth_viewmodel.dart';
import '../data/models/app_notification.dart';
import '../viewmodels/notification_viewmodel.dart';

/// Màn hình danh sách thông báo của người dùng theo thời gian.
class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy HH:mm');
  String? _loadedUserId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = context.read<AuthViewModel>().currentUser?.id;
    final notificationVm = _maybeReadNotificationVm(context);
    if (userId != null && notificationVm != null && _loadedUserId != userId) {
      _loadedUserId = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          notificationVm.loadNotifications(userId);
        }
      });
    }
  }

  NotificationViewModel? _maybeReadNotificationVm(BuildContext context) {
    try {
      return Provider.of<NotificationViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().currentUser;
    final notificationVm = _maybeReadNotificationVm(context);

    if (user == null || notificationVm == null) {
      return const Center(child: Text('Chưa có thông báo nào.'));
    }

    return ListenableBuilder(
      listenable: notificationVm,
      builder: (context, _) {
        return switch ((
          notificationVm.isLoading,
          notificationVm.error,
          notificationVm.notifications,
        )) {
          (true, _, []) => const Center(child: CircularProgressIndicator()),
          (false, final String errorMessage, []) => _NotificationErrorView(
            message: errorMessage,
            onRetry: () => notificationVm.loadNotifications(user.id),
          ),
          (_, _, final items) when items.isEmpty => _NotificationEmptyView(
            onRefresh: () => notificationVm.loadNotifications(user.id),
          ),
          (_, _, final items) => RefreshIndicator(
            onRefresh: () => notificationVm.loadNotifications(user.id),
            child: Column(
              children: [
                if (notificationVm.unreadCount > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${notificationVm.unreadCount} thông báo chưa đọc',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TextButton.icon(
                          onPressed: notificationVm.markAllAsRead,
                          icon: const Icon(Icons.done_all, size: 18),
                          label: const Text('Đọc tất cả'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return _NotificationTile(
                        notification: item,
                        formattedTime: _dateFormat.format(item.createdAt),
                        onTap: () {
                          if (!item.isRead) {
                            notificationVm.markAsRead(item.id);
                          }
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        };
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.formattedTime,
    required this.onTap,
  });

  final AppNotification notification;
  final String formattedTime;
  final VoidCallback onTap;

  IconData _iconForType(String type) {
    return switch (type) {
      NotificationType.groupInvite => Icons.group_add_outlined,
      NotificationType.bookingResult => Icons.meeting_room_outlined,
      NotificationType.checkInReminder => Icons.alarm_outlined,
      _ => Icons.notifications_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isUnread = !notification.isRead;

    return Card(
      color: isUnread
          ? colorScheme.primaryContainer.withValues(alpha: 0.35)
          : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: isUnread
                    ? colorScheme.primary
                    : colorScheme.surfaceContainerHighest,
                foregroundColor: isUnread
                    ? colorScheme.onPrimary
                    : colorScheme.onSurfaceVariant,
                child: Icon(_iconForType(notification.type)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: isUnread
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (isUnread)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(notification.message, style: textTheme.bodyMedium),
                    const SizedBox(height: 6),
                    Text(
                      formattedTime,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationErrorView extends StatelessWidget {
  const _NotificationErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationEmptyView extends StatelessWidget {
  const _NotificationEmptyView({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            const Text(
              'Bạn chưa có thông báo nào.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Làm mới'),
            ),
          ],
        ),
      ),
    );
  }
}
