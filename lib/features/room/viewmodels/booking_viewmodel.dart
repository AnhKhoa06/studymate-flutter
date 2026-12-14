import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../notification/data/models/app_notification.dart';
import '../../notification/viewmodels/notification_viewmodel.dart';
import '../data/booking_repository.dart';
import '../data/models/room_booking.dart';

/// ViewModel quản lý luồng đặt phòng, duyệt/từ chối, hủy và check-in.
class BookingViewModel extends ChangeNotifier {
  BookingViewModel({
    required this.bookingRepository,
    this.notificationViewModel,
  });

  final BookingRepository bookingRepository;
  final NotificationViewModel? notificationViewModel;

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _error;
  String? _actionError;
  bool _disposed = false;

  List<RoomBooking> _groupBookings = const [];
  List<RoomBooking> _pendingBookings = const [];

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get error => _error;
  String? get actionError => _actionError;
  List<RoomBooking> get groupBookings => _groupBookings;
  List<RoomBooking> get pendingBookings => _pendingBookings;

  /// Kiểm tra điểm uy tín có đủ điều kiện đặt phòng (>= 50) hay không.
  bool canBookWithReputation(int reputationScore) =>
      reputationScore >= AppConstants.minReputationForBooking;

  /// Tải lịch đặt phòng theo tuần của một nhóm học (đồng thời quét `NO_SHOW`).
  Future<void> loadGroupBookings(String groupId, {DateTime? now}) async {
    if (_isLoading || _disposed) return;

    _isLoading = true;
    _error = null;
    _notify();

    try {
      await bookingRepository.processExpiredNoShows(now: now);
      _groupBookings = await bookingRepository.getBookingsForGroup(groupId);
    } on BookingException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Không thể tải lịch đặt phòng của nhóm.';
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Tải danh sách yêu cầu đặt phòng đang chờ duyệt cho `MANAGER`.
  Future<void> loadPendingBookings({DateTime? now}) async {
    if (_isLoading || _disposed) return;

    _isLoading = true;
    _error = null;
    _notify();

    try {
      await bookingRepository.processExpiredNoShows(now: now);
      _pendingBookings = await bookingRepository.getPendingBookings();
    } on BookingException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Không thể tải danh sách yêu cầu đặt phòng.';
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Đặt phòng cho nhóm; chặn nếu đang xử lý hoặc điểm uy tín < 50.
  Future<RoomBooking?> createBooking({
    required String roomId,
    required String groupId,
    required String bookedBy,
    required int userReputation,
    required String bookingDate,
    required String slot,
  }) async {
    if (_isSubmitting || _disposed) return null;

    if (!canBookWithReputation(userReputation)) {
      _actionError =
          'Điểm uy tín dưới ${AppConstants.minReputationForBooking} nên tài khoản tạm thời bị khóa đặt phòng.';
      _notify();
      return null;
    }

    _isSubmitting = true;
    _actionError = null;
    _notify();

    try {
      final created = await bookingRepository.createBooking(
        roomId: roomId,
        groupId: groupId,
        bookedBy: bookedBy,
        bookingDate: bookingDate,
        slot: slot,
      );
      _groupBookings = [created, ..._groupBookings];
      _pendingBookings = [..._pendingBookings, created];
      return created;
    } on BookingException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Không thể gửi yêu cầu đặt phòng.';
      return null;
    } finally {
      _isSubmitting = false;
      _notify();
    }
  }

  /// `MANAGER` duyệt yêu cầu đặt phòng và gửi thông báo kết quả.
  Future<RoomBooking?> approveBooking({
    required String bookingId,
    required String managerId,
  }) async {
    if (_isSubmitting || _disposed) return null;

    _isSubmitting = true;
    _actionError = null;
    _notify();

    try {
      final updated = await bookingRepository.approveBooking(
        bookingId: bookingId,
        managerId: managerId,
      );
      _replaceOrRemoveUpdated(updated);
      await _sendBookingResultNotification(
        booking: updated,
        title: 'Đặt phòng đã được duyệt',
        message:
            'Phòng ${updated.roomName ?? updated.roomId} (${updated.bookingDate}, ${updated.slot}) đã được duyệt. Nhớ check-in trong khung ±15 phút.',
      );
      return updated;
    } on BookingException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Không thể duyệt yêu cầu đặt phòng.';
      return null;
    } finally {
      _isSubmitting = false;
      _notify();
    }
  }

  /// `MANAGER` từ chối yêu cầu đặt phòng và gửi thông báo kết quả.
  Future<RoomBooking?> rejectBooking({
    required String bookingId,
    required String managerId,
    String? reason,
  }) async {
    if (_isSubmitting || _disposed) return null;

    _isSubmitting = true;
    _actionError = null;
    _notify();

    try {
      final updated = await bookingRepository.rejectBooking(
        bookingId: bookingId,
        managerId: managerId,
      );
      _replaceOrRemoveUpdated(updated);
      final trimmedReason = reason?.trim() ?? '';
      final reasonSuffix = trimmedReason.isEmpty
          ? ''
          : ' Lý do: $trimmedReason';
      await _sendBookingResultNotification(
        booking: updated,
        title: 'Yêu cầu đặt phòng bị từ chối',
        message:
            'Phòng ${updated.roomName ?? updated.roomId} (${updated.bookingDate}, ${updated.slot}) đã bị từ chối.$reasonSuffix',
      );
      return updated;
    } on BookingException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Không thể từ chối yêu cầu đặt phòng.';
      return null;
    } finally {
      _isSubmitting = false;
      _notify();
    }
  }

  /// Hủy lượt đặt phòng (`PENDING` hoặc `APPROVED`).
  Future<RoomBooking?> cancelBooking({
    required String bookingId,
    required String requesterId,
  }) async {
    if (_isSubmitting || _disposed) return null;

    _isSubmitting = true;
    _actionError = null;
    _notify();

    try {
      final updated = await bookingRepository.cancelBooking(
        bookingId: bookingId,
        requesterId: requesterId,
      );
      _replaceOrRemoveUpdated(updated);
      return updated;
    } on BookingException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Không thể hủy lượt đặt phòng.';
      return null;
    } finally {
      _isSubmitting = false;
      _notify();
    }
  }

  /// Check-in phòng trong khung giờ ±15 phút quanh giờ bắt đầu ca.
  Future<RoomBooking?> checkIn({
    required String bookingId,
    required String requesterId,
    DateTime? now,
  }) async {
    if (_isSubmitting || _disposed) return null;

    _isSubmitting = true;
    _actionError = null;
    _notify();

    try {
      final updated = await bookingRepository.checkIn(
        bookingId: bookingId,
        requesterId: requesterId,
        now: now,
      );
      _replaceOrRemoveUpdated(updated);
      return updated;
    } on BookingException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Không thể check-in phòng học.';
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

  void _replaceOrRemoveUpdated(RoomBooking updated) {
    _groupBookings = _groupBookings
        .map((b) => b.id == updated.id ? updated : b)
        .toList();
    _pendingBookings = _pendingBookings
        .where((b) => b.id != updated.id)
        .toList();
  }

  Future<void> _sendBookingResultNotification({
    required RoomBooking booking,
    required String title,
    required String message,
  }) async {
    final notificationVm = notificationViewModel;
    if (notificationVm == null) return;

    await notificationVm.addNotification(
      userId: booking.bookedBy,
      title: title,
      message: message,
      type: NotificationType.bookingResult,
    );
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
