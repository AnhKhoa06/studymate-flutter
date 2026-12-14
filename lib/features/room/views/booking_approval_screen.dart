import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../notification/viewmodels/notification_viewmodel.dart';
import '../data/booking_repository.dart';
import '../data/models/room_booking.dart';
import '../viewmodels/booking_viewmodel.dart';

/// Màn hình duyệt hoặc từ chối các yêu cầu đặt phòng `PENDING` cho `MANAGER`.
class BookingApprovalScreen extends StatefulWidget {
  const BookingApprovalScreen({
    super.key,
    this.bookingViewModel,
    this.currentUserId,
    this.isManagerOverride,
  });

  final BookingViewModel? bookingViewModel;
  final String? currentUserId;
  final bool? isManagerOverride;

  @override
  State<BookingApprovalScreen> createState() => _BookingApprovalScreenState();
}

class _BookingApprovalScreenState extends State<BookingApprovalScreen> {
  BookingViewModel? _ownedViewModel;
  late BookingViewModel _viewModel;
  bool _initialized = false;

  T? _maybeRead<T>({bool listen = false}) {
    try {
      return Provider.of<T>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  bool get _isManager {
    if (widget.isManagerOverride != null) return widget.isManagerOverride!;
    return _maybeRead<AuthViewModel>()?.isManager ?? false;
  }

  String? get _managerId {
    return widget.currentUserId ?? _maybeRead<AuthViewModel>()?.currentUser?.id;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final providedVm =
        widget.bookingViewModel ?? _maybeRead<BookingViewModel>();
    if (providedVm != null) {
      _viewModel = providedVm;
    } else {
      _ownedViewModel = BookingViewModel(
        bookingRepository: BookingRepository(),
        notificationViewModel: _maybeRead<NotificationViewModel>(),
      );
      _viewModel = _ownedViewModel!;
    }

    if (_isManager) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _viewModel.loadPendingBookings();
        }
      });
    }
  }

  @override
  void dispose() {
    _ownedViewModel?.dispose();
    super.dispose();
  }

  Future<void> _approve(RoomBooking booking) async {
    final managerId = _managerId;
    if (!_isManager || managerId == null) return;

    final updated = await _viewModel.approveBooking(
      bookingId: booking.id,
      managerId: managerId,
    );
    if (!mounted) return;

    final message = updated != null
        ? 'Đã duyệt đặt phòng ${updated.roomName ?? updated.roomId}.'
        : (_viewModel.actionError ?? 'Không thể duyệt yêu cầu.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _reject(RoomBooking booking) async {
    final managerId = _managerId;
    if (!_isManager || managerId == null) return;

    final updated = await _viewModel.rejectBooking(
      bookingId: booking.id,
      managerId: managerId,
    );
    if (!mounted) return;

    final message = updated != null
        ? 'Đã từ chối đặt phòng ${updated.roomName ?? updated.roomId}.'
        : (_viewModel.actionError ?? 'Không thể từ chối yêu cầu.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (!_isManager) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Chỉ quản lý (MANAGER) mới có quyền duyệt yêu cầu đặt phòng.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Yêu cầu đang chờ duyệt',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'Làm mới',
                onPressed: _viewModel.loadPendingBookings,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) {
              return switch ((
                _viewModel.isLoading,
                _viewModel.error,
                _viewModel.pendingBookings,
              )) {
                (true, _, _) => const Center(
                  child: CircularProgressIndicator(),
                ),
                (false, final String msg, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(msg, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _viewModel.loadPendingBookings,
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                ),
                (false, null, final List<RoomBooking> items)
                    when items.isEmpty =>
                  const Center(
                    child: Text(
                      'Không có yêu cầu đặt phòng nào đang chờ duyệt.',
                    ),
                  ),
                (false, null, final List<RoomBooking> items) =>
                  ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final booking = items[index];
                      return _PendingBookingCard(
                        booking: booking,
                        isSubmitting: _viewModel.isSubmitting,
                        onApprove: () => _approve(booking),
                        onReject: () => _reject(booking),
                      );
                    },
                  ),
              };
            },
          ),
        ),
      ],
    );
  }
}

class _PendingBookingCard extends StatelessWidget {
  const _PendingBookingCard({
    required this.booking,
    required this.isSubmitting,
    required this.onApprove,
    required this.onReject,
  });

  final RoomBooking booking;
  final bool isSubmitting;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roomTitle =
        booking.roomBuilding != null && booking.roomBuilding!.isNotEmpty
        ? '${booking.roomName ?? booking.roomId} • ${booking.roomBuilding}'
        : (booking.roomName ?? booking.roomId);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    roomTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade800.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    booking.state.label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: Colors.orange.shade800,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('Ngày ${booking.bookingDate} • Ca ${booking.slot}'),
            if (booking.groupName != null && booking.groupName!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Nhóm: ${booking.groupName}'
                  '${booking.bookedByName != null ? ' • Người đặt: ${booking.bookedByName}' : ''}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: isSubmitting ? null : onReject,
                  child: const Text('Từ chối'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: isSubmitting ? null : onApprove,
                  child: const Text('Duyệt'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
