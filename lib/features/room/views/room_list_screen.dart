import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../data/booking_repository.dart';
import '../data/booking_state.dart';
import '../data/models/room.dart';
import '../data/models/room_booking.dart';
import '../data/room_repository.dart';
import '../viewmodels/room_viewmodel.dart';
import 'room_detail_screen.dart';
import 'room_form_screen.dart';
import 'weekly_schedule_screen.dart';

/// Màn hình danh sách phòng học và lịch trống theo ngày/ca.
class RoomListScreen extends StatefulWidget {
  const RoomListScreen({super.key, this.viewModel, this.onRoomTap});

  final RoomViewModel? viewModel;
  final ValueChanged<Room>? onRoomTap;

  @override
  State<RoomListScreen> createState() => _RoomListScreenState();
}

class _RoomListScreenState extends State<RoomListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  RoomViewModel? _ownedViewModel;
  RoomViewModel? _activeViewModel;
  DateTime _selectedDate = DateTime.now();
  String _selectedSlot = AppConstants.studySlots.first;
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

    final providedVm = widget.viewModel ?? _maybeRead<RoomViewModel>();
    if (providedVm != null) {
      _activeViewModel = providedVm;
    } else {
      _ownedViewModel = RoomViewModel(
        roomRepository: RoomRepository(),
        bookingRepository: BookingRepository(),
      );
      _activeViewModel = _ownedViewModel;
    }

    final isManager = _maybeRead<AuthViewModel>()?.isManager ?? false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _activeViewModel?.loadRooms(
        date: _formatDate(_selectedDate),
        slot: _selectedSlot,
        includeInactive: isManager,
      );
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _ownedViewModel?.dispose();
    super.dispose();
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

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: now.subtract(const Duration(days: 7)),
      lastDate: now.add(const Duration(days: 60)),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _selectedDate = picked;
    });
    await _activeViewModel?.selectDateAndSlot(
      date: _formatDate(picked),
      slot: _selectedSlot,
    );
  }

  Future<void> _selectSlot(String slot) async {
    if (_selectedSlot == slot) return;
    setState(() {
      _selectedSlot = slot;
    });
    await _activeViewModel?.selectDateAndSlot(
      date: _formatDate(_selectedDate),
      slot: slot,
    );
  }

  void _reload() {
    final isManager = _maybeRead<AuthViewModel>()?.isManager ?? false;
    _activeViewModel?.loadRooms(
      date: _formatDate(_selectedDate),
      slot: _selectedSlot,
      includeInactive: isManager,
    );
  }

  Future<void> _openRoomDetail(Room room) async {
    if (widget.onRoomTap != null) {
      widget.onRoomTap!(room);
      return;
    }
    final isManager = _maybeRead<AuthViewModel>()?.isManager ?? false;
    if (isManager) {
      final saved = await Navigator.push<Room>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              RoomFormScreen(room: room, roomViewModel: _activeViewModel),
        ),
      );
      if (saved != null && mounted) {
        _reload();
      }
      return;
    }

    final created = await Navigator.push<RoomBooking>(
      context,
      MaterialPageRoute(
        builder: (_) => RoomDetailScreen(
          room: room,
          initialDate: _selectedDate,
          initialSlot: _selectedSlot,
        ),
      ),
    );
    if (created != null && mounted) {
      _reload();
    }
  }

  Future<void> _openCreateRoom() async {
    final saved = await Navigator.push<Room>(
      context,
      MaterialPageRoute(
        builder: (_) => RoomFormScreen(roomViewModel: _activeViewModel),
      ),
    );
    if (saved != null && mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = _activeViewModel;
    if (viewModel == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            onChanged: viewModel.setSearchQuery,
            decoration: InputDecoration(
              hintText: 'Tìm theo tên phòng, tòa nhà, thiết bị...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Xóa tìm kiếm',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        viewModel.setSearchQuery('');
                        setState(() {});
                      },
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text('Ngày: ${_formatDisplayDate(_selectedDate)}'),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Làm mới',
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
              ),
              if (!(_maybeRead<AuthViewModel>()?.isManager ?? false)) ...[
                const Spacer(),
                TextButton.icon(
                  onPressed: () async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const WeeklyScheduleScreen(),
                      ),
                    );
                    if (mounted) _reload();
                  },
                  icon: const Icon(Icons.calendar_view_week, size: 18),
                  label: const Text('Lịch tuần'),
                ),
              ] else ...[
                const Spacer(),
                FilledButton.tonalIcon(
                  onPressed: _openCreateRoom,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Thêm phòng'),
                ),
              ],
            ],
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            scrollDirection: Axis.horizontal,
            itemCount: AppConstants.studySlots.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final slot = AppConstants.studySlots[index];
              final isSelected = slot == _selectedSlot;
              return ChoiceChip(
                label: Text(slot),
                selected: isSelected,
                onSelected: (_) => _selectSlot(slot),
              );
            },
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) {
              return switch ((
                viewModel.isLoading,
                viewModel.error,
                viewModel.rooms,
              )) {
                (true, _, _) => const Center(
                  child: CircularProgressIndicator(),
                ),
                (false, final String message, _) => _RoomErrorView(
                  message: message,
                  onRetry: _reload,
                ),
                (false, null, final List<Room> rooms) when rooms.isEmpty =>
                  const Center(
                    child: Text('Không tìm thấy phòng học phù hợp.'),
                  ),
                (false, null, final List<Room> rooms) => ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: rooms.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final room = rooms[index];
                    final booking = viewModel.bookingForRoom(room.id);
                    return _RoomCard(
                      room: room,
                      booking: booking,
                      onTap: () => _openRoomDetail(room),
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

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room, required this.booking, this.onTap});

  final Room room;
  final RoomBooking? booking;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAvailable = booking == null && room.isActive;

    final (statusText, statusColor) = switch ((room.isActive, booking)) {
      (false, _) => ('Ngưng hoạt động', theme.colorScheme.outline),
      (true, null) => ('Trống', Colors.green.shade700),
      (true, final RoomBooking b) => (
        switch (b.state) {
          PendingBookingState() => 'Chờ duyệt',
          ApprovedBookingState() || CheckedInBookingState() => 'Đã đặt',
          _ => b.state.label,
        },
        Colors.orange.shade800,
      ),
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      room.building.isEmpty
                          ? room.name
                          : '${room.name} • ${room.building}',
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
                      statusText,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.groups_outlined,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Sức chứa: ${room.capacity} người',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (!isAvailable && booking != null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        booking?.groupName ?? '',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (room.equipment.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: room.equipment
                      .map(
                        (item) => Chip(
                          label: Text(item),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomErrorView extends StatelessWidget {
  const _RoomErrorView({required this.message, required this.onRetry});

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
            const Icon(Icons.error_outline, size: 42),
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
