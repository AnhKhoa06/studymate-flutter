import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../data/booking_repository.dart';
import '../data/models/room.dart';
import '../data/models/room_booking.dart';
import '../data/room_repository.dart';

/// ViewModel quản lý danh sách phòng học và trạng thái trống theo ngày/ca.
class RoomViewModel extends ChangeNotifier {
  RoomViewModel({
    required this.roomRepository,
    required this.bookingRepository,
  });

  final RoomRepository roomRepository;
  final BookingRepository bookingRepository;

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _error;
  String? _actionError;
  bool _disposed = false;

  List<Room> _allRooms = const [];
  Map<String, RoomBooking> _activeBookingsByRoom = const {};
  String _searchQuery = '';
  String _selectedDate = _formatDate(DateTime.now());
  String _selectedSlot = AppConstants.studySlots.first;
  bool _includeInactive = false;

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get error => _error;
  String? get actionError => _actionError;
  String get searchQuery => _searchQuery;
  String get selectedDate => _selectedDate;
  String get selectedSlot => _selectedSlot;
  bool get includeInactive => _includeInactive;

  /// Danh sách phòng đã lọc theo từ khóa tìm kiếm (tên, tòa nhà, thiết bị).
  List<Room> get rooms {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _allRooms;

    return _allRooms.where((room) {
      if (room.name.toLowerCase().contains(query)) return true;
      if (room.building.toLowerCase().contains(query)) return true;
      return room.equipment.any((item) => item.toLowerCase().contains(query));
    }).toList();
  }

  /// Kiểm tra phòng [roomId] có đang trống ở ngày/ca đang chọn hay không.
  bool isRoomAvailable(String roomId) =>
      !_activeBookingsByRoom.containsKey(roomId);

  /// Lấy lượt đặt phòng đang giữ chỗ của [roomId] ở ngày/ca đang chọn (nếu có).
  RoomBooking? bookingForRoom(String roomId) => _activeBookingsByRoom[roomId];

  /// Tải danh sách phòng và lịch đặt phòng theo ngày/ca.
  Future<void> loadRooms({
    String? date,
    String? slot,
    bool? includeInactive,
    DateTime? now,
  }) async {
    if (_isLoading || _disposed) return;

    if (date != null && date.trim().isNotEmpty) {
      _selectedDate = date.trim();
    }
    if (slot != null && slot.trim().isNotEmpty) {
      _selectedSlot = slot.trim();
    }
    if (includeInactive != null) {
      _includeInactive = includeInactive;
    }

    _isLoading = true;
    _error = null;
    _notify();

    try {
      await bookingRepository.processExpiredNoShows(now: now);
      final loadedRooms = await roomRepository.getRooms(
        activeOnly: !_includeInactive,
      );
      final slotBookings = await bookingRepository.getBookingsByDateAndSlot(
        bookingDate: _selectedDate,
        slot: _selectedSlot,
      );

      final bookingMap = <String, RoomBooking>{};
      for (final booking in slotBookings) {
        if (booking.state.isActiveSlot) {
          bookingMap[booking.roomId] = booking;
        }
      }

      _allRooms = loadedRooms;
      _activeBookingsByRoom = bookingMap;
    } on RoomException catch (e) {
      _error = e.message;
    } on BookingException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Không thể tải danh sách phòng học.';
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Đổi ngày hoặc ca đang xem và tải lại trạng thái phòng trống.
  Future<void> selectDateAndSlot({
    required String date,
    required String slot,
    DateTime? now,
  }) {
    return loadRooms(date: date, slot: slot, now: now);
  }

  /// Cập nhật từ khóa tìm kiếm cục bộ và thông báo cho UI vẽ lại.
  void setSearchQuery(String query) {
    _searchQuery = query;
    _notify();
  }

  /// Thêm phòng mới (chỉ `MANAGER`).
  Future<Room?> createRoom({
    required String managerId,
    required String name,
    String building = '',
    required int capacity,
    bool isActive = true,
    List<String> equipment = const [],
  }) async {
    if (_isSubmitting || _disposed) return null;

    _isSubmitting = true;
    _actionError = null;
    _notify();

    try {
      final created = await roomRepository.createRoom(
        managerId: managerId,
        name: name,
        building: building,
        capacity: capacity,
        isActive: isActive,
        equipment: equipment,
      );
      if (_includeInactive || created.isActive) {
        _allRooms = [..._allRooms, created]
          ..sort((a, b) {
            final byBuilding = a.building.compareTo(b.building);
            return byBuilding != 0 ? byBuilding : a.name.compareTo(b.name);
          });
      }
      return created;
    } on RoomException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Không thể tạo phòng học mới.';
      return null;
    } finally {
      _isSubmitting = false;
      _notify();
    }
  }

  /// Cập nhật phòng hiện có (chỉ `MANAGER`).
  Future<Room?> updateRoom({
    required String managerId,
    required String roomId,
    required String name,
    String building = '',
    required int capacity,
    bool isActive = true,
    List<String> equipment = const [],
  }) async {
    if (_isSubmitting || _disposed) return null;

    _isSubmitting = true;
    _actionError = null;
    _notify();

    try {
      final updated = await roomRepository.updateRoom(
        managerId: managerId,
        roomId: roomId,
        name: name,
        building: building,
        capacity: capacity,
        isActive: isActive,
        equipment: equipment,
      );
      if (!_includeInactive && !updated.isActive) {
        _allRooms = _allRooms.where((r) => r.id != updated.id).toList();
      } else {
        final exists = _allRooms.any((r) => r.id == updated.id);
        _allRooms = exists
            ? _allRooms.map((r) => r.id == updated.id ? updated : r).toList()
            : [..._allRooms, updated];
      }
      return updated;
    } on RoomException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Không thể cập nhật thông tin phòng.';
      return null;
    } finally {
      _isSubmitting = false;
      _notify();
    }
  }

  /// Xóa thông báo lỗi thao tác sau khi đã hiển thị trên UI.
  void clearActionError() {
    if (_actionError == null) return;
    _actionError = null;
    _notify();
  }

  static String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
