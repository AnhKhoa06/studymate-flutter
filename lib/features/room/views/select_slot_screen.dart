import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../data/booking_repository.dart';
import '../data/models/room.dart';
import '../data/models/room_booking.dart';

/// Kết quả trả về từ [SelectSlotScreen] qua `Navigator.pop`.
@immutable
class SlotSelectionResult {
  const SlotSelectionResult({required this.bookingDate, required this.slot});

  final String bookingDate;
  final String slot;
}

/// Màn hình chọn ngày và ca học trống cho một phòng cụ thể.
class SelectSlotScreen extends StatefulWidget {
  const SelectSlotScreen({
    super.key,
    required this.room,
    this.initialDate,
    this.initialSlot,
    this.bookingRepository,
  });

  final Room room;
  final DateTime? initialDate;
  final String? initialSlot;
  final BookingRepository? bookingRepository;

  @override
  State<SelectSlotScreen> createState() => _SelectSlotScreenState();
}

class _SelectSlotScreenState extends State<SelectSlotScreen> {
  late final BookingRepository _bookingRepository;
  late DateTime _selectedDate;
  String? _selectedSlot;

  bool _isLoading = false;
  String? _error;
  Map<String, RoomBooking> _activeBookingsBySlot = const {};

  @override
  void initState() {
    super.initState();
    _bookingRepository = widget.bookingRepository ?? BookingRepository();
    _selectedDate = widget.initialDate ?? DateTime.now();
    _selectedSlot = widget.initialSlot;
    _loadSlotStatuses();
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

  Future<void> _loadSlotStatuses() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final bookings = await _bookingRepository.getBookingsByDateAndSlot(
        bookingDate: _formatDate(_selectedDate),
        roomId: widget.room.id,
      );
      final map = <String, RoomBooking>{};
      for (final booking in bookings) {
        if (booking.state.isActiveSlot) {
          map[booking.slot] = booking;
        }
      }

      if (!mounted) return;
      setState(() {
        _activeBookingsBySlot = map;
        if (_selectedSlot != null && map.containsKey(_selectedSlot)) {
          _selectedSlot = null;
        }
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải lịch ca trống của phòng.';
        _isLoading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 60)),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _selectedDate = picked;
    });
    await _loadSlotStatuses();
  }

  void _confirmSelection() {
    final slot = _selectedSlot;
    if (slot == null) return;

    Navigator.pop(
      context,
      SlotSelectionResult(bookingDate: _formatDate(_selectedDate), slot: slot),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text('Chọn ca — ${widget.room.name}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text('Ngày: ${_formatDisplayDate(_selectedDate)}'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Làm mới',
                  onPressed: _loadSlotStatuses,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: switch ((_isLoading, _error)) {
              (true, _) => const Center(child: CircularProgressIndicator()),
              (false, final String msg) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(msg),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadSlotStatuses,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
              (false, null) => ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: AppConstants.studySlots.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final slot = AppConstants.studySlots[index];
                  final occupied = _activeBookingsBySlot[slot];
                  final isAvailable = occupied == null;
                  final isSelected = _selectedSlot == slot;

                  return Card(
                    color: isSelected
                        ? theme.colorScheme.primaryContainer
                        : null,
                    child: ListTile(
                      enabled: isAvailable,
                      leading: Icon(
                        isAvailable
                            ? (isSelected
                                  ? Icons.check_circle
                                  : Icons.radio_button_unchecked)
                            : Icons.lock_clock,
                        color: isAvailable
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outline,
                      ),
                      title: Text(
                        slot,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        isAvailable
                            ? 'Phòng trống'
                            : '${occupied.state.label}'
                                  '${occupied.groupName != null ? ' • ${occupied.groupName}' : ''}',
                      ),
                      trailing: isAvailable
                          ? Text(
                              isSelected ? 'Đang chọn' : 'Chọn',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : null,
                      onTap: isAvailable
                          ? () => setState(() => _selectedSlot = slot)
                          : null,
                    ),
                  );
                },
              ),
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _selectedSlot == null ? null : _confirmSelection,
                  child: const Text('Xác nhận ca học'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
