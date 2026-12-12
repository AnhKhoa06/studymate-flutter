import '../../../../core/constants/app_constants.dart';

/// Khung giờ rảnh trong tuần của người dùng.
class AvailabilitySlot {
  const AvailabilitySlot({required this.dayOfWeek, required this.slot});

  final int dayOfWeek;
  final String slot;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AvailabilitySlot &&
            other.dayOfWeek == dayOfWeek &&
            other.slot == slot);
  }

  @override
  int get hashCode => Object.hash(dayOfWeek, slot);
}

/// Hồ sơ người dùng đã đăng nhập (STUDENT hoặc MANAGER).
class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.department,
    required this.className,
    required this.level,
    required this.goal,
    required this.reputationScore,
    required this.subjects,
    required this.availabilities,
  });

  final String id;
  final String email;
  final String fullName;
  final String role;
  final String department;
  final String className;
  final String level;
  final String goal;
  final int reputationScore;
  final List<String> subjects;
  final List<AvailabilitySlot> availabilities;

  bool get isStudent => role == AppConstants.roleStudent;
  bool get isManager => role == AppConstants.roleManager;

  UserProfile copyWith({
    String? fullName,
    String? department,
    String? className,
    String? level,
    String? goal,
    int? reputationScore,
    List<String>? subjects,
    List<AvailabilitySlot>? availabilities,
  }) {
    return UserProfile(
      id: id,
      email: email,
      fullName: fullName ?? this.fullName,
      role: role,
      department: department ?? this.department,
      className: className ?? this.className,
      level: level ?? this.level,
      goal: goal ?? this.goal,
      reputationScore: reputationScore ?? this.reputationScore,
      subjects: subjects ?? this.subjects,
      availabilities: availabilities ?? this.availabilities,
    );
  }
}
