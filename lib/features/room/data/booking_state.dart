import 'package:studymate/core/constants/app_constants.dart';

/// Ngoại lệ phát sinh khi thực hiện chuyển trạng thái đặt phòng không hợp lệ.
class BookingStateException implements Exception {
  final String message;

  const BookingStateException(this.message);

  @override
  String toString() => 'BookingStateException: $message';
}

/// Lớp trừu tượng biểu diễn trạng thái đặt phòng theo mẫu thiết kế State.
///
/// Mỗi trạng thái cụ thể tự quy định các chuyển đổi hợp lệ và điều kiện
/// check-in / đánh dấu vắng mặt (`NO_SHOW`).
sealed class BookingState {
  const BookingState();

  /// Mã trạng thái lưu trong SQLite (`PENDING`, `APPROVED`, ...).
  String get status;

  /// Nhãn tiếng Việt hiển thị trên giao diện.
  String get label;

  /// Có thể duyệt yêu cầu ở trạng thái hiện tại hay không.
  bool get canApprove => false;

  /// Có thể từ chối yêu cầu ở trạng thái hiện tại hay không.
  bool get canReject => false;

  /// Có thể hủy đặt phòng ở trạng thái hiện tại hay không.
  bool get canCancel => false;

  /// Trạng thái hiện tại có cho phép check-in (nếu đúng khung giờ) hay không.
  bool get canCheckIn => false;

  /// Trạng thái hiện tại có thể chuyển sang `NO_SHOW` (nếu quá hạn) hay không.
  bool get canMarkNoShow => false;

  /// Trạng thái đang giữ chỗ phòng (khớp với unique index chống đặt trùng).
  bool get isActiveSlot => false;

  /// Trạng thái kết thúc, không thể chuyển tiếp sang trạng thái khác.
  bool get isTerminal => false;

  /// Chuyển từ `PENDING` sang `APPROVED`.
  BookingState approve() {
    throw BookingStateException(
      'Không thể duyệt đặt phòng đang ở trạng thái "$label".',
    );
  }

  /// Chuyển từ `PENDING` sang `REJECTED`.
  BookingState reject() {
    throw BookingStateException(
      'Không thể từ chối đặt phòng đang ở trạng thái "$label".',
    );
  }

  /// Chuyển từ `PENDING` hoặc `APPROVED` sang `CANCELLED`.
  BookingState cancel() {
    throw BookingStateException(
      'Không thể hủy đặt phòng đang ở trạng thái "$label".',
    );
  }

  /// Thực hiện check-in trong khung giờ ±15 phút quanh [slotStart].
  BookingState checkIn({required DateTime slotStart, DateTime? now}) {
    throw BookingStateException(
      'Không thể check-in khi đặt phòng đang ở trạng thái "$label".',
    );
  }

  /// Chuyển sang `NO_SHOW` khi đã quá hạn check-in.
  BookingState markNoShow({required DateTime slotStart, DateTime? now}) {
    throw BookingStateException(
      'Không thể đánh dấu vắng mặt khi đặt phòng đang ở trạng thái "$label".',
    );
  }

  /// Kiểm tra trạng thái hiện tại có thể check-in tại thời điểm [now] không.
  bool canCheckInAt({required DateTime slotStart, DateTime? now}) {
    if (!canCheckIn) return false;
    return isWithinCheckInWindow(slotStart: slotStart, now: now);
  }

  /// Kiểm tra trạng thái hiện tại đã quá hạn để chuyển `NO_SHOW` tại [now] chưa.
  bool isNoShowAt({required DateTime slotStart, DateTime? now}) {
    if (!canMarkNoShow) return false;
    return isCheckInExpired(slotStart: slotStart, now: now);
  }

  /// Thời điểm mở cửa sổ check-in (`slotStart - 15 phút`).
  static DateTime checkInWindowStart(DateTime slotStart) {
    return slotStart.subtract(
      const Duration(minutes: AppConstants.checkInWindowMinutes),
    );
  }

  /// Thời điểm đóng cửa sổ check-in (`slotStart + 15 phút`).
  static DateTime checkInWindowEnd(DateTime slotStart) {
    return slotStart.add(
      const Duration(minutes: AppConstants.checkInWindowMinutes),
    );
  }

  /// Kiểm tra [now] có nằm trong khung [slotStart - 15p, slotStart + 15p] không.
  static bool isWithinCheckInWindow({
    required DateTime slotStart,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final start = checkInWindowStart(slotStart);
    final end = checkInWindowEnd(slotStart);
    return !current.isBefore(start) && !current.isAfter(end);
  }

  /// Kiểm tra [now] đã vượt quá thời hạn check-in (`slotStart + 15p`) chưa.
  static bool isCheckInExpired({required DateTime slotStart, DateTime? now}) {
    final current = now ?? DateTime.now();
    return current.isAfter(checkInWindowEnd(slotStart));
  }

  /// Phân tích ngày (`YYYY-MM-DD`) và ca (`HH:mm-HH:mm`) thành thời điểm bắt đầu.
  static DateTime parseSlotStart({
    required String bookingDate,
    required String slot,
  }) {
    final dateParts = bookingDate.trim().split('-');
    if (dateParts.length != 3) {
      throw FormatException('Ngày đặt phòng không hợp lệ: $bookingDate');
    }
    final year = int.parse(dateParts[0]);
    final month = int.parse(dateParts[1]);
    final day = int.parse(dateParts[2]);

    final slotStartText = slot.trim().split('-').first;
    final timeParts = slotStartText.split(':');
    if (timeParts.length != 2) {
      throw FormatException('Ca học không hợp lệ: $slot');
    }
    final hour = int.parse(timeParts[0]);
    final minute = int.parse(timeParts[1]);

    return DateTime(year, month, day, hour, minute);
  }

  /// Khởi tạo đối tượng [BookingState] từ chuỗi trạng thái trong cơ sở dữ liệu.
  static BookingState fromStatus(String status) {
    return switch (status.trim().toUpperCase()) {
      'PENDING' => const PendingBookingState(),
      'APPROVED' => const ApprovedBookingState(),
      'CHECKED_IN' => const CheckedInBookingState(),
      'NO_SHOW' => const NoShowBookingState(),
      'REJECTED' => const RejectedBookingState(),
      'CANCELLED' => const CancelledBookingState(),
      _ => throw ArgumentError.value(
        status,
        'status',
        'Trạng thái đặt phòng không hợp lệ',
      ),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BookingState &&
          runtimeType == other.runtimeType &&
          status == other.status;

  @override
  int get hashCode => status.hashCode;

  @override
  String toString() => status;
}

/// Trạng thái chờ quản lý duyệt (`PENDING`).
final class PendingBookingState extends BookingState {
  const PendingBookingState();

  @override
  String get status => 'PENDING';

  @override
  String get label => 'Chờ duyệt';

  @override
  bool get canApprove => true;

  @override
  bool get canReject => true;

  @override
  bool get canCancel => true;

  @override
  bool get isActiveSlot => true;

  @override
  BookingState approve() => const ApprovedBookingState();

  @override
  BookingState reject() => const RejectedBookingState();

  @override
  BookingState cancel() => const CancelledBookingState();
}

/// Trạng thái đã được duyệt (`APPROVED`), chờ nhóm check-in.
final class ApprovedBookingState extends BookingState {
  const ApprovedBookingState();

  @override
  String get status => 'APPROVED';

  @override
  String get label => 'Đã duyệt';

  @override
  bool get canCancel => true;

  @override
  bool get canCheckIn => true;

  @override
  bool get canMarkNoShow => true;

  @override
  bool get isActiveSlot => true;

  @override
  BookingState cancel() => const CancelledBookingState();

  @override
  BookingState checkIn({required DateTime slotStart, DateTime? now}) {
    final current = now ?? DateTime.now();
    if (current.isBefore(BookingState.checkInWindowStart(slotStart))) {
      throw const BookingStateException(
        'Chưa đến khung giờ check-in (chỉ mở trước giờ bắt đầu 15 phút).',
      );
    }
    if (current.isAfter(BookingState.checkInWindowEnd(slotStart))) {
      throw const BookingStateException(
        'Đã quá hạn check-in (quá 15 phút sau giờ bắt đầu ca).',
      );
    }
    return const CheckedInBookingState();
  }

  @override
  BookingState markNoShow({required DateTime slotStart, DateTime? now}) {
    final current = now ?? DateTime.now();
    if (!BookingState.isCheckInExpired(slotStart: slotStart, now: current)) {
      throw const BookingStateException(
        'Chưa quá hạn check-in nên chưa thể đánh dấu vắng mặt.',
      );
    }
    return const NoShowBookingState();
  }
}

/// Trạng thái đã check-in thành công (`CHECKED_IN`).
final class CheckedInBookingState extends BookingState {
  const CheckedInBookingState();

  @override
  String get status => 'CHECKED_IN';

  @override
  String get label => 'Đã check-in';

  @override
  bool get isActiveSlot => true;

  @override
  bool get isTerminal => true;
}

/// Trạng thái vắng mặt quá hạn check-in (`NO_SHOW`).
final class NoShowBookingState extends BookingState {
  const NoShowBookingState();

  @override
  String get status => 'NO_SHOW';

  @override
  String get label => 'Vắng mặt';

  @override
  bool get isTerminal => true;
}

/// Trạng thái bị quản lý từ chối (`REJECTED`).
final class RejectedBookingState extends BookingState {
  const RejectedBookingState();

  @override
  String get status => 'REJECTED';

  @override
  String get label => 'Từ chối';

  @override
  bool get isTerminal => true;
}

/// Trạng thái đã hủy bởi nhóm (`CANCELLED`).
final class CancelledBookingState extends BookingState {
  const CancelledBookingState();

  @override
  String get status => 'CANCELLED';

  @override
  String get label => 'Đã hủy';

  @override
  bool get isTerminal => true;
}
