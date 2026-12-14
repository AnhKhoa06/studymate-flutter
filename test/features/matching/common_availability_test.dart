import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/matching/data/common_availability_calculator.dart';

const monMorning = AvailabilitySlot(dayOfWeek: 2, slot: '07:00-09:00');
const monLate = AvailabilitySlot(dayOfWeek: 2, slot: '09:00-11:00');
const wedNoon = AvailabilitySlot(dayOfWeek: 4, slot: '13:00-15:00');
const friAfternoon = AvailabilitySlot(dayOfWeek: 6, slot: '15:00-17:00');

void main() {
  const calculator = CommonAvailabilityCalculator();

  group('calculate', () {
    test('hai người có ca chung thì trả đúng các ca trùng', () {
      final result = calculator.calculate([
        [monMorning, monLate, wedNoon],
        [monLate, wedNoon, friAfternoon],
      ]);
      expect(result, [monLate, wedNoon]);
    });

    test('không có ca chung thì trả danh sách rỗng', () {
      final result = calculator.calculate([
        [monMorning],
        [friAfternoon],
      ]);
      expect(result, isEmpty);
    });

    test('danh sách một người thì trả chính các ca của người đó', () {
      final result = calculator.calculate([
        [wedNoon, monMorning],
      ]);
      expect(result, [monMorning, wedNoon]);
    });

    test('danh sách thành viên rỗng thì trả rỗng', () {
      expect(calculator.calculate([]), isEmpty);
    });

    test('ba người: chỉ giữ ca mà cả ba cùng rảnh', () {
      final result = calculator.calculate([
        [monMorning, monLate, wedNoon],
        [monMorning, monLate],
        [monLate, wedNoon],
      ]);
      expect(result, [monLate]);
    });

    test('một người chưa chọn ca nào thì cả nhóm không có ca chung', () {
      final result = calculator.calculate([
        [monMorning, wedNoon],
        [],
      ]);
      expect(result, isEmpty);
    });

    test('cùng ca nhưng khác ngày thì không tính là trùng', () {
      const tuesdayMorning = AvailabilitySlot(
        dayOfWeek: 3,
        slot: '07:00-09:00',
      );
      final result = calculator.calculate([
        [monMorning],
        [tuesdayMorning],
      ]);
      expect(result, isEmpty);
    });

    test('ca trùng lặp trong cùng một người chỉ tính một lần', () {
      final result = calculator.calculate([
        [monMorning, monMorning],
        [monMorning],
      ]);
      expect(result, [monMorning]);
    });

    test('kết quả sắp theo ngày rồi theo thứ tự ca', () {
      final result = calculator.calculate([
        [friAfternoon, wedNoon, monLate, monMorning],
        [monMorning, monLate, wedNoon, friAfternoon],
      ]);
      expect(result, [monMorning, monLate, wedNoon, friAfternoon]);
    });

    test('không làm thay đổi danh sách đầu vào', () {
      final first = [wedNoon, monMorning];
      calculator.calculate([
        first,
        [monMorning, wedNoon],
      ]);
      expect(first, [wedNoon, monMorning]);
    });
  });

  group('groupByDay', () {
    test('gom các ca chung theo ngày trong tuần', () {
      final grouped = calculator.groupByDay([monMorning, monLate, wedNoon]);
      expect(grouped, {
        2: ['07:00-09:00', '09:00-11:00'],
        4: ['13:00-15:00'],
      });
    });

    test('danh sách rỗng thì trả map rỗng', () {
      expect(calculator.groupByDay([]), isEmpty);
    });
  });

  group('calculateForProfiles', () {
    UserProfile profile(String id, List<AvailabilitySlot> slots) {
      return UserProfile(
        id: id,
        email: '$id@studymate.edu.vn',
        fullName: 'Người dùng $id',
        role: 'STUDENT',
        department: 'Công nghệ thông tin',
        className: 'CNTT-K20A',
        level: 'MEDIUM',
        goal: 'EXAM_PREP',
        reputationScore: 100,
        subjects: const [],
        availabilities: slots,
      );
    }

    test('tính từ hồ sơ thành viên', () {
      final result = calculator.calculateForProfiles([
        profile('u1', [monMorning, wedNoon]),
        profile('u2', [wedNoon, friAfternoon]),
      ]);
      expect(result, [wedNoon]);
    });
  });
}
