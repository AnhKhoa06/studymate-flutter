import 'package:flutter/foundation.dart';

/// Model đại diện cho một phòng học và danh sách thiết bị đi kèm.
@immutable
class Room {
  const Room({
    required this.id,
    required this.name,
    this.building = '',
    required this.capacity,
    this.isActive = true,
    this.equipment = const [],
  });

  final String id;
  final String name;
  final String building;
  final int capacity;
  final bool isActive;
  final List<String> equipment;

  /// Tạo bản sao [Room] với các trường được cập nhật.
  Room copyWith({
    String? id,
    String? name,
    String? building,
    int? capacity,
    bool? isActive,
    List<String>? equipment,
  }) {
    return Room(
      id: id ?? this.id,
      name: name ?? this.name,
      building: building ?? this.building,
      capacity: capacity ?? this.capacity,
      isActive: isActive ?? this.isActive,
      equipment: equipment ?? this.equipment,
    );
  }

  /// Chuyển đổi dòng dữ liệu từ bảng `rooms` thành đối tượng [Room].
  factory Room.fromMap(
    Map<String, Object?> map, {
    List<String> equipment = const [],
  }) {
    return Room(
      id: map['id'] as String,
      name: map['name'] as String,
      building: (map['building'] as String?) ?? '',
      capacity: (map['capacity'] as num).toInt(),
      isActive: ((map['is_active'] as num?)?.toInt() ?? 1) == 1,
      equipment: List.unmodifiable(equipment),
    );
  }

  /// Chuyển đổi [Room] sang Map để lưu vào bảng `rooms`.
  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'building': building,
      'capacity': capacity,
      'is_active': isActive ? 1 : 0,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Room &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          building == other.building &&
          capacity == other.capacity &&
          isActive == other.isActive &&
          listEquals(equipment, other.equipment);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    building,
    capacity,
    isActive,
    Object.hashAll(equipment),
  );

  @override
  String toString() =>
      'Room(id: $id, name: $name, building: $building, capacity: $capacity, isActive: $isActive)';
}
