import 'dart:math';

import '../../auth/data/models/user_profile.dart';
import 'models/student_match.dart';

/// Strategy: mỗi tiêu chí ghép đôi là một lớp cài đặt giao diện này.
abstract interface class MatchCriterion {
  String get name;
  int get weight;

  /// Trả về điểm thô từ 0 đến 100.
  double score(UserProfile me, StudentMatch other);
}

/// Số phần tử trùng chia cho kích thước tập nhỏ hơn, quy về thang 100.
double _overlapScore<T>(Set<T> a, Set<T> b) {
  if (a.isEmpty || b.isEmpty) return 0;
  return a.intersection(b).length * 100 / min(a.length, b.length);
}

class CommonSubjectsCriterion implements MatchCriterion {
  const CommonSubjectsCriterion();

  @override
  String get name => 'Môn học chung';

  @override
  int get weight => 40;

  @override
  double score(UserProfile me, StudentMatch other) {
    return _overlapScore(_normalize(me.subjects), _normalize(other.subjects));
  }

  // Bỏ khác biệt hoa thường và khoảng trắng thừa ở hai đầu.
  Set<String> _normalize(List<String> subjects) {
    return subjects.map((s) => s.trim().toLowerCase()).toSet();
  }
}

class CommonAvailabilityCriterion implements MatchCriterion {
  const CommonAvailabilityCriterion();

  @override
  String get name => 'Giờ rảnh chung';

  @override
  int get weight => 30;

  @override
  double score(UserProfile me, StudentMatch other) {
    // AvailabilitySlot đã định nghĩa == theo (thứ, ca) nên giao được bằng Set.
    return _overlapScore(
      me.availabilities.toSet(),
      other.availabilities.toSet(),
    );
  }
}

class GoalCriterion implements MatchCriterion {
  const GoalCriterion();

  @override
  String get name => 'Mục tiêu học tập';

  @override
  int get weight => 15;

  @override
  double score(UserProfile me, StudentMatch other) {
    return me.goal == other.goal ? 100 : 0;
  }
}

class LevelCriterion implements MatchCriterion {
  const LevelCriterion();

  static const List<String> _levels = ['BASIC', 'MEDIUM', 'ADVANCED'];

  @override
  String get name => 'Trình độ';

  @override
  int get weight => 15;

  @override
  double score(UserProfile me, StudentMatch other) {
    final mine = _levels.indexOf(me.level);
    final theirs = _levels.indexOf(other.level);
    if (mine < 0 || theirs < 0) return 0;

    // Khoảng cách giữa hai mức quyết định điểm.
    return switch ((mine - theirs).abs()) {
      0 => 100,
      1 => 50,
      _ => 0,
    };
  }
}

/// Cộng điểm các tiêu chí theo trọng số.
class MatchScoreCalculator {
  const MatchScoreCalculator({this.criteria = defaultCriteria});

  static const List<MatchCriterion> defaultCriteria = [
    CommonSubjectsCriterion(),
    CommonAvailabilityCriterion(),
    GoalCriterion(),
    LevelCriterion(),
  ];

  final List<MatchCriterion> criteria;

  /// Trả về bản sao của [other] đã có tổng điểm và điểm từng tiêu chí.
  StudentMatch evaluate(UserProfile me, StudentMatch other) {
    final details = [
      for (final criterion in criteria)
        CriterionScore(
          name: criterion.name,
          weight: criterion.weight,
          score: criterion.score(me, other),
        ),
    ];
    final total = details.fold<double>(0, (sum, d) => sum + d.weightedPoints);
    return other.copyWith(totalScore: total.round(), criterionScores: details);
  }
}
