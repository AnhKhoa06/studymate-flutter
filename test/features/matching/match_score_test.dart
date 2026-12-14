import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/matching/data/match_criterion.dart';
import 'package:studymate/features/matching/data/models/student_match.dart';

const mon1 = AvailabilitySlot(dayOfWeek: 2, slot: '07:00-09:00');
const mon2 = AvailabilitySlot(dayOfWeek: 2, slot: '09:00-11:00');
const tue1 = AvailabilitySlot(dayOfWeek: 3, slot: '07:00-09:00');
const wed3 = AvailabilitySlot(dayOfWeek: 4, slot: '13:00-15:00');
const thu5 = AvailabilitySlot(dayOfWeek: 5, slot: '18:00-20:00');
const fri4 = AvailabilitySlot(dayOfWeek: 6, slot: '15:00-17:00');

UserProfile buildMe({
  List<String> subjects = const [],
  List<AvailabilitySlot> slots = const [],
  String level = 'MEDIUM',
  String goal = 'EXAM_PREP',
}) {
  return UserProfile(
    id: 'me',
    email: 'me@studymate.edu.vn',
    fullName: 'Tôi',
    role: AppConstants.roleStudent,
    department: '',
    className: '',
    level: level,
    goal: goal,
    reputationScore: AppConstants.initialReputation,
    subjects: subjects,
    availabilities: slots,
  );
}

StudentMatch buildOther({
  List<String> subjects = const [],
  List<AvailabilitySlot> slots = const [],
  String level = 'MEDIUM',
  String goal = 'EXAM_PREP',
}) {
  return StudentMatch(
    id: 'other',
    fullName: 'Bạn học',
    level: level,
    goal: goal,
    subjects: subjects,
    availabilities: slots,
  );
}

void main() {
  group('Môn học chung', () {
    const criterion = CommonSubjectsCriterion();

    test('chia số môn trùng cho số môn của người ít môn hơn', () {
      final me = buildMe(subjects: ['Flutter', 'CSDL', 'Mạng máy tính']);
      final other = buildOther(subjects: [' flutter ', 'AI']);

      expect(criterion.score(me, other), 50);
    });

    test('một người chưa có môn thì 0 điểm', () {
      final me = buildMe(subjects: ['Flutter']);

      expect(criterion.score(me, buildOther()), 0);
    });
  });

  group('Giờ rảnh chung', () {
    const criterion = CommonAvailabilityCriterion();

    test('chia số ca trùng cho số ca của người ít ca hơn', () {
      final me = buildMe(slots: [mon1, mon2, wed3]);
      final other = buildOther(slots: [mon1, thu5]);

      expect(criterion.score(me, other), 50);
    });

    test('cùng ca nhưng khác ngày thì không tính', () {
      final me = buildMe(slots: [mon1]);
      final other = buildOther(slots: [tue1]);

      expect(criterion.score(me, other), 0);
    });
  });

  test('Mục tiêu: cùng 100, khác 0', () {
    const criterion = GoalCriterion();
    final me = buildMe(goal: 'EXAM_PREP');

    expect(criterion.score(me, buildOther(goal: 'EXAM_PREP')), 100);
    expect(criterion.score(me, buildOther(goal: 'DEEP_DIVE')), 0);
  });

  test('Trình độ: cùng mức 100, lệch một 50, lệch hai 0', () {
    const criterion = LevelCriterion();
    final me = buildMe(level: 'BASIC');

    expect(criterion.score(me, buildOther(level: 'BASIC')), 100);
    expect(criterion.score(me, buildOther(level: 'MEDIUM')), 50);
    expect(criterion.score(me, buildOther(level: 'ADVANCED')), 0);
  });

  group('Tổng điểm', () {
    const calculator = MatchScoreCalculator();

    test('tổng trọng số bằng 100', () {
      final sum = calculator.criteria.fold<int>(0, (s, c) => s + c.weight);

      expect(sum, 100);
    });

    test('hai hồ sơ giống nhau được 100', () {
      final me = buildMe(subjects: ['Flutter'], slots: [mon1]);
      final other = buildOther(subjects: ['Flutter'], slots: [mon1]);

      expect(calculator.evaluate(me, other).totalScore, 100);
    });

    test('khác nhau hoàn toàn được 0', () {
      final me = buildMe(subjects: ['Flutter'], slots: [mon1], level: 'BASIC');
      final other = buildOther(
        subjects: ['AI'],
        slots: [thu5],
        level: 'ADVANCED',
        goal: 'DEEP_DIVE',
      );

      expect(calculator.evaluate(me, other).totalScore, 0);
    });

    test('dữ liệu mẫu Khoa và Khương được 69 điểm', () {
      final khoa = buildMe(
        subjects: ['Lập trình Flutter', 'Cấu trúc dữ liệu', 'Cơ sở dữ liệu'],
        slots: [mon1, mon2, wed3, fri4],
        level: 'ADVANCED',
        goal: 'GROUP_PROJECT',
      );
      final khuong = buildOther(
        subjects: ['Lập trình Flutter', 'Cơ sở dữ liệu', 'Mạng máy tính'],
        slots: [mon2, wed3, thu5],
        level: 'MEDIUM',
        goal: 'GROUP_PROJECT',
      );

      final result = calculator.evaluate(khoa, khuong);
      final points = result.criterionScores.map((c) => c.weightedPoints);

      // 26.67 + 20 + 15 + 7.5 = 69.17
      expect(result.totalScore, 69);
      expect(points.elementAt(0), closeTo(26.67, 0.01));
      expect(points.elementAt(1), closeTo(20, 0.01));
      expect(points.elementAt(2), 15);
      expect(points.elementAt(3), 7.5);
    });
  });
}
