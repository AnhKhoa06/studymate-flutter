import '../../../auth/data/models/user_profile.dart';

/// Điểm của một tiêu chí, dùng để hiển thị chi tiết ở màn hình bạn học.
class CriterionScore {
  const CriterionScore({
    required this.name,
    required this.weight,
    required this.score,
  });

  /// Tên tiêu chí hiển thị cho người dùng.
  final String name;

  /// Trọng số (tổng bốn tiêu chí là 100).
  final int weight;

  /// Điểm thô của tiêu chí, từ 0 đến 100.
  final double score;

  /// Số điểm tiêu chí này đóng góp vào tổng.
  double get weightedPoints => score * weight / 100;
}

/// Một bạn học kèm kết quả ghép đôi với người dùng hiện tại.
class StudentMatch {
  const StudentMatch({
    required this.id,
    required this.fullName,
    required this.level,
    required this.goal,
    this.email,
    this.department = '',
    this.className = '',
    this.subjects = const [],
    this.availabilities = const [],
    this.totalScore = 0,
    this.criterionScores = const [],
  });

  final String id;
  final String fullName;
  final String level;
  final String goal;

  /// Để null khi chưa được phép xem (chưa cùng nhóm).
  final String? email;
  final String department;
  final String className;
  final List<String> subjects;
  final List<AvailabilitySlot> availabilities;

  /// Tổng điểm có trọng số, từ 0 đến 100.
  final int totalScore;
  final List<CriterionScore> criterionScores;

  StudentMatch copyWith({
    int? totalScore,
    List<CriterionScore>? criterionScores,
  }) {
    return StudentMatch(
      id: id,
      fullName: fullName,
      level: level,
      goal: goal,
      email: email,
      department: department,
      className: className,
      subjects: subjects,
      availabilities: availabilities,
      totalScore: totalScore ?? this.totalScore,
      criterionScores: criterionScores ?? this.criterionScores,
    );
  }
}
