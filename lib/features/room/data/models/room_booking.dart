import 'package:flutter/foundation.dart';

import '../booking_state.dart';

/// Model đại diện cho một lượt đặt phòng học trong bảng `bookings`.
@immutable
class RoomBooking {
  const RoomBooking({
    required this.id,
    required this.roomId,
    required this.groupId,
    required this.bookedBy,
    required this.bookingDate,
    required this.slot,
    required this.state,
    required this.createdAt,
    this.roomName,
    this.roomBuilding,
    this.groupName,
    this.bookedByName,
  });

  final String id;
  final String roomId;
  final String groupId;
  final String bookedBy;
  final String bookingDate;
  final String slot;
  final BookingState state;
  final DateTime createdAt;

  /// Các trường mở rộng lấy từ bảng `rooms`, `study_groups`, `users` (nếu join).
  final String? roomName;
  final String? roomBuilding;
  final String? groupName;
  final String? bookedByName;

  /// Mã trạng thái dạng chuỗi (`PENDING`, `APPROVED`, ...).
  String get status => state.status;

  /// Thời điểm bắt đầu ca học dùng để tính cửa sổ check-in ±15 phút.
  DateTime get slotStart =>
      BookingState.parseSlotStart(bookingDate: bookingDate, slot: slot);

  /// Tạo bản sao [RoomBooking] với các trường được cập nhật.
  RoomBooking copyWith({
    String? id,
    String? roomId,
    String? groupId,
    String? bookedBy,
    String? bookingDate,
    String? slot,
    BookingState? state,
    DateTime? createdAt,
    String? roomName,
    String? roomBuilding,
    String? groupName,
    String? bookedByName,
  }) {
    return RoomBooking(
      id: id ?? this.id,
      roomId: roomId ?? this.roomId,
      groupId: groupId ?? this.groupId,
      bookedBy: bookedBy ?? this.bookedBy,
      bookingDate: bookingDate ?? this.bookingDate,
      slot: slot ?? this.slot,
      state: state ?? this.state,
      createdAt: createdAt ?? this.createdAt,
      roomName: roomName ?? this.roomName,
      roomBuilding: roomBuilding ?? this.roomBuilding,
      groupName: groupName ?? this.groupName,
      bookedByName: bookedByName ?? this.bookedByName,
    );
  }

  /// Chuyển đổi dòng dữ liệu SQLite thành đối tượng [RoomBooking].
  factory RoomBooking.fromMap(Map<String, Object?> map) {
    return RoomBooking(
      id: map['id'] as String,
      roomId: map['room_id'] as String,
      groupId: map['group_id'] as String,
      bookedBy: map['booked_by'] as String,
      bookingDate: map['booking_date'] as String,
      slot: map['slot'] as String,
      state: BookingState.fromStatus(map['status'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      roomName: map['room_name'] as String?,
      roomBuilding: map['room_building'] as String?,
      groupName: map['group_name'] as String?,
      bookedByName: map['booked_by_name'] as String?,
    );
  }

  /// Chuyển đổi sang Map để lưu vào bảng `bookings`.
  Map<String, Object?> toMap() {
    return {
      'id': id,
      'room_id': roomId,
      'group_id': groupId,
      'booked_by': bookedBy,
      'booking_date': bookingDate,
      'slot': slot,
      'status': state.status,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoomBooking &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          roomId == other.roomId &&
          groupId == other.groupId &&
          bookedBy == other.bookedBy &&
          bookingDate == other.bookingDate &&
          slot == other.slot &&
          state == other.state &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    roomId,
    groupId,
    bookedBy,
    bookingDate,
    slot,
    state,
    createdAt,
  );
}
