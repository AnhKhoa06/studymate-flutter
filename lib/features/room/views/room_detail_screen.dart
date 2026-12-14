import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../group/data/group_repository.dart';
import '../../group/data/models/study_group.dart';
import '../../notification/viewmodels/notification_viewmodel.dart';
import '../data/booking_repository.dart';
import '../data/models/room.dart';
import '../viewmodels/booking_viewmodel.dart';
import 'select_slot_screen.dart';

/// Màn hình chi tiết phòng học và đặt phòng theo ca cho nhóm học.
class RoomDetailScreen extends StatefulWidget {
  const RoomDetailScreen({
    super.key,
    required this.room,
    this.initialDate,
    this.initialSlot,
    this.bookingViewModel,
    this.bookingRepository,
    this.groupRepository,
    this.initialGroups,
    this.currentUserId,
    this.currentUserReputation,
  });

  final Room room;
  final DateTime? initialDate;
  final String? initialSlot;
  final BookingViewModel? bookingViewModel;
  final BookingRepository? bookingRepository;
  final GroupRepository? groupRepository;
  final List<StudyGroup>? initialGroups;
  final String? currentUserId;
  final int? currentUserReputation;

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  BookingViewModel? _ownedBookingViewModel;
  late BookingViewModel _bookingViewModel;
  late BookingRepository _bookingRepository;
  late GroupRepository _groupRepository;

  late DateTime _selectedDate;
  late String _selectedSlot;
  List<StudyGroup> _groups = const [];
  String? _selectedGroupId;
  bool _loadingGroups = false;
  bool _initialized = false;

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

    _bookingRepository = widget.bookingRepository ?? BookingRepository();
    _groupRepository = widget.groupRepository ?? GroupRepository();

    final providedVm =
        widget.bookingViewModel ?? _maybeRead<BookingViewModel>();
    if (providedVm != null) {
      _bookingViewModel = providedVm;
    } else {
      _ownedBookingViewModel = BookingViewModel(
        bookingRepository: _bookingRepository,
        notificationViewModel: _maybeRead<NotificationViewModel>(),
      );
      _bookingViewModel = _ownedBookingViewModel!;
    }

    _selectedDate = widget.initialDate ?? DateTime.now();
    _selectedSlot = widget.initialSlot ?? AppConstants.studySlots.first;

    if (widget.initialGroups != null) {
      _groups = widget.initialGroups!;
      if (_groups.isNotEmpty) {
        _selectedGroupId = _groups.first.id;
      }
    } else {
      _loadUserGroups();
    }
  }

  @override
  void dispose() {
    _ownedBookingViewModel?.dispose();
    super.dispose();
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
    } finally {
      if (mounted) {
        setState(() => _loadingGroups = false);
      }
    }
  }

  String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  String _formatDisplayDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _openSelectSlot() async {
    final result = await Navigator.push<SlotSelectionResult>(
      context,
      MaterialPageRoute(
        builder: (_) => SelectSlotScreen(
          room: widget.room,
          initialDate: _selectedDate,
          initialSlot: _selectedSlot,
          bookingRepository: _bookingRepository,
        ),
      ),
    );
    if (result == null || !mounted) return;

    setState(() {
      _selectedDate = DateTime.parse(result.bookingDate);
      _selectedSlot = result.slot;
    });
  }

  Future<void> _submitBooking() async {
    final authUser = _maybeRead<AuthViewModel>()?.currentUser;
    final userId = widget.currentUserId ?? authUser?.id;
    final reputation =
        widget.currentUserReputation ?? authUser?.reputationScore ?? 100;
    final groupId = _selectedGroupId;

    if (userId == null || groupId == null) return;

    final created = await _bookingViewModel.createBooking(
      roomId: widget.room.id,
      groupId: groupId,
      bookedBy: userId,
      userReputation: reputation,
      bookingDate: _formatDate(_selectedDate),
      slot: _selectedSlot,
    );
    if (!mounted) return;

    if (created != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã gửi yêu cầu đặt phòng! Vui lòng chờ quản lý duyệt.',
          ),
        ),
      );
      Navigator.pop(context, created);
    } else {
      final message =
          _bookingViewModel.actionError ?? 'Không thể đặt phòng học.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authUser = _maybeRead<AuthViewModel>()?.currentUser;
    final reputation =
        widget.currentUserReputation ?? authUser?.reputationScore ?? 100;
    final isManager = authUser?.role == AppConstants.roleManager;
    final hasEnoughReputation = _bookingViewModel.canBookWithReputation(
      reputation,
    );

    return Scaffold(
      appBar: AppBar(title: Text('Phòng ${widget.room.name}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.room.building.isEmpty
                        ? widget.room.name
                        : '${widget.room.name} • ${widget.room.building}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.groups_outlined, size: 18),
                      const SizedBox(width: 6),
                      Text('Sức chứa: ${widget.room.capacity} người'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        widget.room.isActive
                            ? Icons.check_circle_outline
                            : Icons.block,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.room.isActive
                            ? 'Đang hoạt động'
                            : 'Tạm ngưng hoạt động',
                      ),
                    ],
                  ),
                  if (widget.room.equipment.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Thiết bị có sẵn', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: widget.room.equipment
                          .map((item) => Chip(label: Text(item)))
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (!isManager) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Thông tin đặt phòng',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.schedule),
                      title: Text(
                        '${_formatDisplayDate(_selectedDate)} • $_selectedSlot',
                      ),
                      subtitle: const Text('Bấm để đổi ngày hoặc ca học'),
                      trailing: OutlinedButton(
                        onPressed: _openSelectSlot,
                        child: const Text('Chọn ca'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_loadingGroups)
                      const Center(child: CircularProgressIndicator())
                    else if (_groups.isEmpty)
                      const Text(
                        'Bạn cần tham gia hoặc tạo ít nhất một nhóm học trước khi đặt phòng.',
                      )
                    else
                      DropdownButtonFormField<String>(
                        initialValue: _selectedGroupId,
                        decoration: const InputDecoration(
                          labelText: 'Đặt cho nhóm học',
                          border: OutlineInputBorder(),
                        ),
                        items: _groups
                            .map(
                              (g) => DropdownMenuItem(
                                value: g.id,
                                child: Text(g.name),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          setState(() => _selectedGroupId = value);
                        },
                      ),
                    if (!hasEnoughReputation) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Điểm uy tín hiện tại ($reputation) dưới ${AppConstants.minReputationForBooking}, tạm thời không thể đặt phòng.',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            ListenableBuilder(
              listenable: _bookingViewModel,
              builder: (context, _) {
                final canSubmit =
                    widget.room.isActive &&
                    hasEnoughReputation &&
                    _selectedGroupId != null &&
                    !_bookingViewModel.isSubmitting;

                return SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: canSubmit ? _submitBooking : null,
                    icon: _bookingViewModel.isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.event_available),
                    label: Text(
                      _bookingViewModel.isSubmitting
                          ? 'Đang gửi yêu cầu...'
                          : 'Đặt phòng cho nhóm',
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
