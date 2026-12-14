import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../group/data/group_repository.dart';
import '../../group/data/models/study_group.dart';
import '../data/booking_repository.dart';
import '../data/booking_state.dart';
import '../data/models/room_booking.dart';
import '../viewmodels/booking_viewmodel.dart';

/// Màn hình lịch đặt phòng theo tuần của nhóm học, hỗ trợ hủy phòng và check-in ±15 phút.
class WeeklyScheduleScreen extends StatefulWidget {
  const WeeklyScheduleScreen({
    super.key,
    this.groupId,
    this.bookingViewModel,
    this.groupRepository,
    this.initialGroups,
    this.currentUserId,
    this.nowProvider,
  });

  final String? groupId;
  final BookingViewModel? bookingViewModel;
  final GroupRepository? groupRepository;
  final List<StudyGroup>? initialGroups;
  final String? currentUserId;
  final DateTime Function()? nowProvider;

  @override
  State<WeeklyScheduleScreen> createState() => _WeeklyScheduleScreenState();
}

class _WeeklyScheduleScreenState extends State<WeeklyScheduleScreen> {
  BookingViewModel? _ownedBookingViewModel;
  late BookingViewModel _bookingViewModel;
  late GroupRepository _groupRepository;

  late DateTime _weekStart;
  List<StudyGroup> _groups = const [];
  String? _selectedGroupId;
  bool _loadingGroups = false;
  bool _initialized = false;

  DateTime get _now => (widget.nowProvider ?? DateTime.now)();

  T? _maybeRead<T>({bool listen = false}) {
    try {
      return Provider.of<T>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    _groupRepository = widget.groupRepository ?? GroupRepository();
    final providedVm =
        widget.bookingViewModel ?? _maybeRead<BookingViewModel>();
    if (providedVm != null) {
      _bookingViewModel = providedVm;
    } else {
      _ownedBookingViewModel = BookingViewModel(
        bookingRepository: BookingRepository(),
      );
      _bookingViewModel = _ownedBookingViewModel!;
    }

    _weekStart = _startOfWeek(_now);

    if (widget.initialGroups != null) {
      _groups = widget.initialGroups!;
      _selectedGroupId =
          widget.groupId ?? (_groups.isNotEmpty ? _groups.first.id : null);
      _loadSchedule();
    } else if (widget.groupId != null) {
      _selectedGroupId = widget.groupId;
      _loadSchedule();
    } else {
      _loadUserGroups();
    }
  }

  @override
  void dispose() {
    _ownedBookingViewModel?.dispose();
    super.dispose();
  }

  DateTime _startOfWeek(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return normalized.subtract(Duration(days: normalized.weekday - 1));
  }

  Future<void> _loadUserGroups() async {
    final userId =
        widget.currentUserId ?? _maybeRead<AuthViewModel>()?.currentUser?.id;
    if (userId == null) return;

    setState(() => _loadingGroups = true);
    try {
      final groups = await _groupRepository.getGroupsForUser(userId);
      if (!mounted) return;
      setState(() {
        _groups = groups;
        if (groups.isNotEmpty) {
          _selectedGroupId ??= groups.first.id;
        }
      });
      await _loadSchedule();
    } finally {
      if (mounted) {
        setState(() => _loadingGroups = false);
      }
    }
  }

  Future<void> _loadSchedule() async {
    final groupId = _selectedGroupId;
    if (groupId == null) return;
    await _bookingViewModel.loadGroupBookings(groupId, now: _now);
  }

  void _changeWeek(int deltaDays) {
    setState(() {
      _weekStart = _weekStart.add(Duration(days: deltaDays));
    });
  }

  String _formatDisplayDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month';
  }

  String _formatWeekdayAndDate(String bookingDate) {
    final parsed = DateTime.tryParse(bookingDate);
    if (parsed == null) return bookingDate;
    const weekdays = [
      '',
      'Thứ 2',
      'Thứ 3',
      'Thứ 4',
      'Thứ 5',
      'Thứ 6',
      'Thứ 7',
      'Chủ nhật',
    ];
    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');
    return '${weekdays[parsed.weekday]}, $day/$month/${parsed.year}';
  }

  bool _isInCurrentWeek(String bookingDate) {
    final parsed = DateTime.tryParse(bookingDate);
    if (parsed == null) return false;
    final dateOnly = DateTime(parsed.year, parsed.month, parsed.day);
    final weekEnd = _weekStart.add(const Duration(days: 6));
    return !dateOnly.isBefore(_weekStart) && !dateOnly.isAfter(weekEnd);
  }

  Future<void> _handleCheckIn(RoomBooking booking) async {
    final userId =
        widget.currentUserId ?? _maybeRead<AuthViewModel>()?.currentUser?.id;
    if (userId == null) return;

    final updated = await _bookingViewModel.checkIn(
      bookingId: booking.id,
      requesterId: userId,
      now: _now,
    );
    if (!mounted) return;

    final message = updated != null
        ? 'Check-in phòng ${updated.roomName ?? updated.roomId} thành công!'
        : (_bookingViewModel.actionError ?? 'Không thể check-in.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleCancel(RoomBooking booking) async {
    final userId =
        widget.currentUserId ?? _maybeRead<AuthViewModel>()?.currentUser?.id;
    if (userId == null) return;

    final updated = await _bookingViewModel.cancelBooking(
      bookingId: booking.id,
      requesterId: userId,
    );
    if (!mounted) return;

    final message = updated != null
        ? 'Đã hủy đặt phòng ${updated.roomName ?? updated.roomId}.'
        : (_bookingViewModel.actionError ?? 'Không thể hủy đặt phòng.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final weekEnd = _weekStart.add(const Duration(days: 6));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch đặt phòng theo tuần'),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: _loadSchedule,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_groups.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: DropdownButtonFormField<String>(
                initialValue: _selectedGroupId,
                decoration: const InputDecoration(
                  labelText: 'Nhóm học',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: _groups
                    .map(
                      (g) => DropdownMenuItem(value: g.id, child: Text(g.name)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null || value == _selectedGroupId) return;
                  setState(() => _selectedGroupId = value);
                  _loadSchedule();
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Tuần trước',
                  onPressed: () => _changeWeek(-7),
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  'Tuần ${_formatDisplayDate(_weekStart)} - ${_formatDisplayDate(weekEnd)}',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                IconButton(
                  tooltip: 'Tuần sau',
                  onPressed: () => _changeWeek(7),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loadingGroups
                ? const Center(child: CircularProgressIndicator())
                : _selectedGroupId == null
                ? const Center(child: Text('Bạn chưa tham gia nhóm học nào.'))
                : ListenableBuilder(
                    listenable: _bookingViewModel,
                    builder: (context, _) {
                      final weekBookings =
                          _bookingViewModel.groupBookings
                              .where((b) => _isInCurrentWeek(b.bookingDate))
                              .toList()
                            ..sort((a, b) {
                              final byDate = a.bookingDate.compareTo(
                                b.bookingDate,
                              );
                              return byDate != 0
                                  ? byDate
                                  : a.slot.compareTo(b.slot);
                            });

                      return switch ((
                        _bookingViewModel.isLoading,
                        _bookingViewModel.error,
                        weekBookings,
                      )) {
                        (true, _, _) => const Center(
                          child: CircularProgressIndicator(),
                        ),
                        (false, final String msg, _) => Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(msg),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _loadSchedule,
                                child: const Text('Thử lại'),
                              ),
                            ],
                          ),
                        ),
                        (false, null, final List<RoomBooking> items)
                            when items.isEmpty =>
                          const Center(
                            child: Text(
                              'Không có lịch đặt phòng nào trong tuần này.',
                            ),
                          ),
                        (false, null, final List<RoomBooking> items) =>
                          ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final booking = items[index];
                              return _BookingScheduleCard(
                                booking: booking,
                                now: _now,
                                weekdayLabel: _formatWeekdayAndDate(
                                  booking.bookingDate,
                                ),
                                isSubmitting: _bookingViewModel.isSubmitting,
                                onCheckIn: () => _handleCheckIn(booking),
                                onCancel: () => _handleCancel(booking),
                              );
                            },
                          ),
                      };
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _BookingScheduleCard extends StatelessWidget {
  const _BookingScheduleCard({
    required this.booking,
    required this.now,
    required this.weekdayLabel,
    required this.isSubmitting,
    required this.onCheckIn,
    required this.onCancel,
  });

  final RoomBooking booking;
  final DateTime now;
  final String weekdayLabel;
  final bool isSubmitting;
  final VoidCallback onCheckIn;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = switch (booking.state) {
      PendingBookingState() => Colors.orange.shade800,
      ApprovedBookingState() => theme.colorScheme.primary,
      CheckedInBookingState() => Colors.green.shade700,
      NoShowBookingState() || RejectedBookingState() => theme.colorScheme.error,
      CancelledBookingState() => theme.colorScheme.outline,
    };

    final canCheckInNow = booking.state.canCheckInAt(
      slotStart: booking.slotStart,
      now: now,
    );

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
                    booking.roomBuilding != null &&
                            booking.roomBuilding!.isNotEmpty
                        ? '${booking.roomName ?? booking.roomId} • ${booking.roomBuilding}'
                        : (booking.roomName ?? booking.roomId),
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
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    booking.state.label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('$weekdayLabel • Ca ${booking.slot}'),
            if (booking.state.canCheckIn && !canCheckInNow) ...[
              const SizedBox(height: 6),
              Text(
                'Check-in mở trong khung ±15 phút quanh giờ bắt đầu ca.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (booking.state.canCheckIn || booking.state.canCancel) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (booking.state.canCancel)
                    OutlinedButton(
                      onPressed: isSubmitting ? null : onCancel,
                      child: const Text('Hủy phòng'),
                    ),
                  if (booking.state.canCheckIn) ...[
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: (!isSubmitting && canCheckInNow)
                          ? onCheckIn
                          : null,
                      icon: const Icon(Icons.how_to_reg, size: 18),
                      label: const Text('Check-in'),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
