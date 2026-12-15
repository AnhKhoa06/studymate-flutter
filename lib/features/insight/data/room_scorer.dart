import '../../../core/constants/app_constants.dart';
import '../../room/data/models/room.dart';

/// Ca theo ngày cụ thể; bên gọi mở rộng giờ rảnh tuần trong khoảng tìm kiếm.
class RoomSlot {
  RoomSlot({required DateTime date, required this.slot})
    : date = DateTime(date.year, date.month, date.day) {
    if (!AppConstants.studySlots.contains(slot)) {
      throw ArgumentError.value(slot, 'slot', 'Ca học không hợp lệ.');
    }
  }

  final DateTime date;
  final String slot;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoomSlot && other.date == date && other.slot == slot;

  @override
  int get hashCode => Object.hash(date, slot);
}

/// Ca trống do Repository cung cấp, không tự truy vấn lịch đặt trong bộ chấm.
class RoomCandidate {
  RoomCandidate({
    required Room room,
    required Iterable<RoomSlot> availableSlots,
  }) : room = room.copyWith(equipment: List.unmodifiable(room.equipment)),
       availableSlots = List.unmodifiable(availableSlots);

  final Room room;
  final List<RoomSlot> availableSlots;
}

class RoomScore {
  RoomScore._({
    required this.room,
    required this.capacityScore,
    required this.equipmentScore,
    required this.availabilityScore,
    required Iterable<RoomSlot> matchingSlots,
    required Iterable<String> missingEquipment,
    required Iterable<String> reasons,
  }) : matchingSlots = List.unmodifiable(matchingSlots),
       missingEquipment = List.unmodifiable(missingEquipment),
       reasons = List.unmodifiable(reasons);

  final Room room;

  /// Điểm thô mỗi tiêu chí trong khoảng 0–100.
  final double capacityScore;
  final double equipmentScore;
  final double availabilityScore;
  final List<RoomSlot> matchingSlots;
  final List<String> missingEquipment;
  final List<String> reasons;

  double get totalScore =>
      (capacityScore * RoomScorer.capacityWeight +
          equipmentScore * RoomScorer.equipmentWeight +
          availabilityScore * RoomScorer.availabilityWeight) /
      100;
}

/// Hàm thuần: cùng đầu vào cho cùng kết quả, không đọc SQLite hoặc trạng thái UI.
class RoomScorer {
  const RoomScorer();

  // Lựa chọn của M5-01; đề cương chưa quy định trọng số gợi ý phòng.
  static const int capacityWeight = 30;
  static const int equipmentWeight = 30;
  static const int availabilityWeight = 40;

  /// Trả null khi phòng ngừng hoạt động, thiếu chỗ hoặc không có ca phù hợp.
  /// Thiếu thiết bị làm giảm điểm và được liệt kê rõ trong kết quả.
  RoomScore? evaluate({
    required RoomCandidate candidate,
    required int groupSize,
    required Iterable<RoomSlot> commonSlots,
    Iterable<String> requiredEquipment = const [],
  }) {
    if (groupSize <= 0) {
      throw ArgumentError.value(groupSize, 'groupSize', 'Sĩ số phải dương.');
    }

    final room = candidate.room;
    if (!room.isActive || room.capacity < groupSize) return null;

    final common = commonSlots.toSet();
    final matching = candidate.availableSlots.toSet().intersection(common);
    if (matching.isEmpty) return null;

    final sortedSlots = matching.toList()..sort(_compareSlots);
    final requested = _normalizeEquipment(requiredEquipment);
    final provided = _normalizeEquipment(room.equipment);
    final missing = requested.difference(provided).toList()..sort();
    final matchedCount = requested.length - missing.length;

    return RoomScore._(
      room: room,
      capacityScore: groupSize * 100 / room.capacity,
      equipmentScore: requested.isEmpty
          ? 100
          : matchedCount * 100 / requested.length,
      availabilityScore: matching.length * 100 / common.length,
      matchingSlots: sortedSlots,
      missingEquipment: missing,
      reasons: [
        'Đủ ${room.capacity} chỗ cho $groupSize thành viên.',
        if (requested.isEmpty)
          'Nhóm không yêu cầu thiết bị.'
        else if (missing.isEmpty)
          'Đáp ứng đủ ${requested.length} thiết bị yêu cầu.'
        else
          'Đáp ứng $matchedCount/${requested.length} thiết bị; '
              'còn thiếu: ${missing.join(', ')}.',
        'Trống ${matching.length}/${common.length} ca nhóm cùng rảnh.',
      ],
    );
  }

  /// Xếp giảm dần theo điểm; đồng điểm dùng tên rồi id để giữ thứ tự ổn định.
  List<RoomScore> rank({
    required Iterable<RoomCandidate> candidates,
    required int groupSize,
    required Iterable<RoomSlot> commonSlots,
    Iterable<String> requiredEquipment = const [],
  }) {
    if (groupSize <= 0) {
      throw ArgumentError.value(groupSize, 'groupSize', 'Sĩ số phải dương.');
    }
    final common = commonSlots.toSet();
    final equipment = _normalizeEquipment(requiredEquipment);
    final scores = <RoomScore>[];
    for (final candidate in candidates) {
      final score = evaluate(
        candidate: candidate,
        groupSize: groupSize,
        commonSlots: common,
        requiredEquipment: equipment,
      );
      if (score != null) scores.add(score);
    }
    scores.sort((a, b) {
      final byScore = b.totalScore.compareTo(a.totalScore);
      if (byScore != 0) return byScore;
      final byName = a.room.name.compareTo(b.room.name);
      return byName != 0 ? byName : a.room.id.compareTo(b.room.id);
    });
    return List.unmodifiable(scores);
  }

  Set<String> _normalizeEquipment(Iterable<String> values) => values
      .map((value) => value.trim().toLowerCase())
      .where((value) => value.isNotEmpty)
      .toSet();

  static int _compareSlots(RoomSlot a, RoomSlot b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.slot.compareTo(b.slot);
  }
}
