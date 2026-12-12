/// Các hằng số dùng chung trong toàn bộ ứng dụng StudyMate.
class AppConstants {
  AppConstants._();

  static const String appName = 'StudyMate';

  /// Mật khẩu mặc định gán cho tài khoản mẫu từ mock_api/db.json (chỉ dùng để demo).
  static const String demoDefaultPassword = 'StudyMate@2026';

  static const String databaseName = 'studymate.db';
  static const int databaseVersion = 1;

  static const int initialReputation = 100;
  static const int noShowPenalty = 10;
  static const int minReputationForBooking = 50;
  static const int checkInWindowMinutes = 15;

  static const String roleStudent = 'STUDENT';
  static const String roleManager = 'MANAGER';
  static const String groupRoleLeader = 'LEADER';
  static const String groupRoleMember = 'MEMBER';

  static const List<String> studySlots = [
    '07:00-09:00',
    '09:00-11:00',
    '13:00-15:00',
    '15:00-17:00',
    '18:00-20:00',
  ];
}
