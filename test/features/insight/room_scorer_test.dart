import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/features/insight/data/room_scorer.dart';
import 'package:studymate/features/room/data/models/room.dart';

RoomSlot studySlot(int day, [String slot = '07:00-09:00']) =>
    RoomSlot(date: DateTime(2026, 12, day), slot: slot);

RoomCandidate candidate({
  String id = 'room-1',
  String name = 'A101',
  int capacity = 4,
  bool isActive = true,
  List<String> equipment = const ['Máy chiếu', 'Bảng'],
  List<RoomSlot>? slots,
}) => RoomCandidate(
  room: Room(
    id: id,
    name: name,
    capacity: capacity,
    isActive: isActive,
    equipment: equipment,
  ),
  availableSlots: slots ?? [studySlot(15), studySlot(16)],
);

void main() {
  const scorer = RoomScorer();
  final commonSlots = [studySlot(15), studySlot(16)];

  group('Điểm gợi ý phòng', () {
    test('phòng vừa đủ, đủ thiết bị và mọi ca phù hợp được 100', () {
      final result = scorer.evaluate(
        candidate: candidate(),
        groupSize: 4,
        commonSlots: commonSlots,
        requiredEquipment: ['Máy chiếu', 'Bảng'],
      )!;

      expect(result.capacityScore, 100);
      expect(result.equipmentScore, 100);
      expect(result.availabilityScore, 100);
      expect(result.totalScore, 100);
      expect(result.missingEquipment, isEmpty);
      expect(result.matchingSlots, commonSlots);
      expect(result.reasons, hasLength(3));
    });

    test('tính đúng điểm thành phần và tổng trọng số', () {
      final result = scorer.evaluate(
        candidate: candidate(
          capacity: 8,
          equipment: ['Bảng'],
          slots: [studySlot(15)],
        ),
        groupSize: 4,
        commonSlots: commonSlots,
        requiredEquipment: ['Máy chiếu', 'Bảng'],
      )!;

      // 50 * 30% + 50 * 30% + 50 * 40% = 50.
      expect(result.capacityScore, 50);
      expect(result.equipmentScore, 50);
      expect(result.availabilityScore, 50);
      expect(result.totalScore, 50);
      expect(result.missingEquipment, ['máy chiếu']);
      expect(result.reasons[1], contains('còn thiếu: máy chiếu'));
    });

    test('chuẩn hóa thiết bị, bỏ trùng và mục rỗng', () {
      final result = scorer.evaluate(
        candidate: candidate(equipment: ['  MÁY CHIẾU ', 'Bảng']),
        groupSize: 4,
        commonSlots: commonSlots,
        requiredEquipment: ['máy chiếu', ' Máy Chiếu ', '', '   '],
      )!;

      expect(result.equipmentScore, 100);
      expect(result.missingEquipment, isEmpty);
    });

    test('không yêu cầu thiết bị thì tiêu chí thiết bị đạt 100', () {
      final result = scorer.evaluate(
        candidate: candidate(equipment: []),
        groupSize: 4,
        commonSlots: commonSlots,
      )!;

      expect(result.equipmentScore, 100);
      expect(result.totalScore, 100);
    });

    test('không có thiết bị yêu cầu thì tiêu chí thiết bị bằng 0', () {
      final result = scorer.evaluate(
        candidate: candidate(equipment: []),
        groupSize: 4,
        commonSlots: commonSlots,
        requiredEquipment: ['Máy chiếu'],
      )!;

      expect(result.equipmentScore, 0);
      expect(result.totalScore, 70);
      expect(result.missingEquipment, ['máy chiếu']);
    });

    test('ca trùng lặp không tăng điểm và kết quả sắp theo ngày, ca', () {
      final earlier = studySlot(15);
      final later = studySlot(15, '09:00-11:00');
      final result = scorer.evaluate(
        candidate: candidate(slots: [studySlot(16), later, earlier, earlier]),
        groupSize: 4,
        commonSlots: [later, earlier, earlier],
      )!;

      expect(result.availabilityScore, 100);
      expect(result.matchingSlots, [earlier, later]);
    });

    test('cùng giờ nhưng khác ngày hoặc cùng ngày khác ca không trùng', () {
      for (final slot in [studySlot(16), studySlot(15, '09:00-11:00')]) {
        expect(
          scorer.evaluate(
            candidate: candidate(slots: [slot]),
            groupSize: 4,
            commonSlots: [studySlot(15)],
          ),
          isNull,
        );
      }
    });

    test('loại phòng thiếu chỗ, sức chứa 0, ngừng hoạt động, hết ca', () {
      for (final room in [
        candidate(capacity: 3),
        candidate(capacity: 0),
        candidate(isActive: false),
        candidate(slots: []),
      ]) {
        expect(
          scorer.evaluate(
            candidate: room,
            groupSize: 4,
            commonSlots: commonSlots,
          ),
          isNull,
        );
      }
    });

    test('nhóm không có ca chung thì không có gợi ý', () {
      expect(
        scorer.rank(candidates: [candidate()], groupSize: 4, commonSlots: []),
        isEmpty,
      );
    });
  });

  group('Xếp hạng', () {
    test('ưu tiên phòng vừa đủ chỗ khi các tiêu chí còn lại bằng nhau', () {
      final result = scorer.rank(
        candidates: [
          candidate(id: 'large', capacity: 8),
          candidate(id: 'fit'),
        ],
        groupSize: 4,
        commonSlots: commonSlots,
      );

      expect(result.map((score) => score.room.id), ['fit', 'large']);
    });

    test('ưu tiên phòng đủ thiết bị khi sức chứa và lịch giống nhau', () {
      final result = scorer.rank(
        candidates: [
          candidate(id: 'missing', equipment: []),
          candidate(id: 'equipped'),
        ],
        groupSize: 4,
        commonSlots: commonSlots,
        requiredEquipment: ['Máy chiếu'],
      );

      expect(result.map((score) => score.room.id), ['equipped', 'missing']);
    });

    test('ưu tiên nhiều ca phù hợp hơn và loại phòng không đủ điều kiện', () {
      final result = scorer.rank(
        candidates: [
          candidate(id: 'partial', slots: [studySlot(15)]),
          candidate(id: 'small', capacity: 3),
          candidate(id: 'full'),
          candidate(id: 'inactive', isActive: false),
          candidate(id: 'no-overlap', slots: [studySlot(17)]),
        ],
        groupSize: 4,
        commonSlots: commonSlots,
      );

      expect(result.map((score) => score.room.id), ['full', 'partial']);
    });

    test('đồng điểm xếp theo tên rồi id, không phụ thuộc thứ tự đầu vào', () {
      final rooms = [
        candidate(id: 'b', name: 'A101'),
        candidate(id: 'z', name: 'B101'),
        candidate(id: 'a', name: 'A101'),
      ];
      for (final input in [rooms, rooms.reversed]) {
        final result = scorer.rank(
          candidates: input,
          groupSize: 4,
          commonSlots: commonSlots,
        );
        expect(result.map((score) => score.room.id), ['a', 'b', 'z']);
      }
      expect(rooms.first.room.id, 'b');
    });

    test('danh sách phòng rỗng trả danh sách rỗng', () {
      expect(
        scorer.rank(candidates: [], groupSize: 4, commonSlots: commonSlots),
        isEmpty,
      );
    });
  });

  group('Đầu vào và tính bất biến', () {
    test('sĩ số không dương báo lỗi, kể cả khi danh sách phòng rỗng', () {
      for (final size in [0, -1]) {
        expect(
          () => scorer.evaluate(
            candidate: candidate(),
            groupSize: size,
            commonSlots: commonSlots,
          ),
          throwsArgumentError,
        );
        expect(
          () => scorer.rank(
            candidates: [],
            groupSize: size,
            commonSlots: commonSlots,
          ),
          throwsArgumentError,
        );
      }
    });

    test('RoomSlot bỏ phần giờ và kiểm tra ca hợp lệ', () {
      final slot = RoomSlot(
        date: DateTime(2026, 12, 15, 18, 30),
        slot: '07:00-09:00',
      );
      expect(slot, studySlot(15));
      expect(slot.hashCode, studySlot(15).hashCode);
      expect(
        () => RoomSlot(date: DateTime(2026, 12, 15), slot: '12:00-13:00'),
        throwsArgumentError,
      );
    });

    test('sao chép đầu vào và bảo vệ các danh sách kết quả', () {
      final equipment = ['Bảng'];
      final slots = [studySlot(15)];
      final room = candidate(equipment: equipment, slots: slots);
      equipment.clear();
      slots.clear();

      final results = scorer.rank(
        candidates: [room],
        groupSize: 4,
        commonSlots: commonSlots,
        requiredEquipment: ['Bảng'],
      );
      final result = results.single;
      expect(result.equipmentScore, 100);
      expect(result.matchingSlots, [studySlot(15)]);
      expect(() => results.clear(), throwsUnsupportedError);
      expect(() => room.availableSlots.clear(), throwsUnsupportedError);
      expect(() => result.room.equipment.clear(), throwsUnsupportedError);
      expect(() => result.matchingSlots.clear(), throwsUnsupportedError);
      expect(() => result.missingEquipment.clear(), throwsUnsupportedError);
      expect(() => result.reasons.clear(), throwsUnsupportedError);
    });
  });
}
