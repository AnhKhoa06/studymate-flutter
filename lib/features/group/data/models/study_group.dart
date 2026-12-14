import '../../../../core/constants/app_constants.dart';

/// Các trạng thái của thành viên trong nhóm học.
class GroupMemberStatus {
  GroupMemberStatus._();

  static const String pending = 'PENDING';
  static const String accepted = 'ACCEPTED';
  static const String rejected = 'REJECTED';
}

/// Thành viên hoặc lời mời tham gia nhóm học trong bảng `group_members`.
class GroupMember {
  const GroupMember({
    this.id,
    required this.groupId,
    required this.userId,
    required this.role,
    required this.status,
    required this.joinedAt,
    this.fullName,
    this.email,
  });

  final int? id;
  final String groupId;
  final String userId;
  final String role;
  final String status;
  final DateTime joinedAt;
  final String? fullName;
  final String? email;

  bool get isLeader => role == AppConstants.groupRoleLeader;
  bool get isMember => role == AppConstants.groupRoleMember;
  bool get isAccepted => status == GroupMemberStatus.accepted;
  bool get isPending => status == GroupMemberStatus.pending;
  bool get isRejected => status == GroupMemberStatus.rejected;

  /// Tạo [GroupMember] từ dòng dữ liệu SQLite.
  factory GroupMember.fromMap(Map<String, dynamic> map) {
    return GroupMember(
      id: map['id'] as int?,
      groupId: map['group_id'] as String,
      userId: map['user_id'] as String,
      role: map['role'] as String,
      status: map['status'] as String,
      joinedAt: DateTime.parse(map['joined_at'] as String),
      fullName: map['full_name'] as String?,
      email: map['email'] as String?,
    );
  }

  /// Chuyển đổi sang Map khớp các cột của bảng `group_members`.
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'group_id': groupId,
      'user_id': userId,
      'role': role,
      'status': status,
      'joined_at': joinedAt.toIso8601String(),
    };
  }

  /// Tạo bản sao với các thuộc tính được cập nhật.
  GroupMember copyWith({
    int? id,
    String? groupId,
    String? userId,
    String? role,
    String? status,
    DateTime? joinedAt,
    String? fullName,
    String? email,
  }) {
    return GroupMember(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      userId: userId ?? this.userId,
      role: role ?? this.role,
      status: status ?? this.status,
      joinedAt: joinedAt ?? this.joinedAt,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GroupMember &&
            other.id == id &&
            other.groupId == groupId &&
            other.userId == userId &&
            other.role == role &&
            other.status == status &&
            other.joinedAt == joinedAt);
  }

  @override
  int get hashCode => Object.hash(id, groupId, userId, role, status, joinedAt);
}

/// Nhóm học tập trong bảng `study_groups` kèm danh sách thành viên và quy tắc phân quyền.
class StudyGroup {
  const StudyGroup({
    required this.id,
    required this.name,
    required this.subject,
    required this.leaderId,
    required this.createdAt,
    this.members = const [],
  });

  final String id;
  final String name;
  final String subject;
  final String leaderId;
  final DateTime createdAt;
  final List<GroupMember> members;

  /// Danh sách các thành viên đã chấp nhận tham gia nhóm.
  List<GroupMember> get acceptedMembers =>
      members.where((member) => member.isAccepted).toList();

  /// Tạo [StudyGroup] từ dòng dữ liệu SQLite.
  factory StudyGroup.fromMap(
    Map<String, dynamic> map, {
    List<GroupMember> members = const [],
  }) {
    return StudyGroup(
      id: map['id'] as String,
      name: map['name'] as String,
      subject: (map['subject'] as String?) ?? '',
      leaderId: map['leader_id'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      members: members,
    );
  }

  /// Chuyển đổi sang Map khớp các cột của bảng `study_groups`.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'subject': subject,
      'leader_id': leaderId,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Tạo bản sao với các thuộc tính được cập nhật.
  StudyGroup copyWith({
    String? id,
    String? name,
    String? subject,
    String? leaderId,
    DateTime? createdAt,
    List<GroupMember>? members,
  }) {
    return StudyGroup(
      id: id ?? this.id,
      name: name ?? this.name,
      subject: subject ?? this.subject,
      leaderId: leaderId ?? this.leaderId,
      createdAt: createdAt ?? this.createdAt,
      members: members ?? this.members,
    );
  }

  /// Tìm bản ghi thành viên theo [userId], trả về null nếu không có trong nhóm.
  GroupMember? findMember(String userId) {
    for (final member in members) {
      if (member.userId == userId) {
        return member;
      }
    }
    return null;
  }

  /// Kiểm tra [userId] có phải trưởng nhóm (LEADER) hay không.
  bool isLeader(String userId) => leaderId == userId;

  /// Kiểm tra [userId] có phải thành viên đã tham gia nhóm hay không.
  bool isAcceptedMember(String userId) {
    final member = findMember(userId);
    return member != null && member.isAccepted;
  }

  /// Chỉ trưởng nhóm mới được mời người khác chưa tham gia hoặc chưa có lời mời chờ.
  bool canInvite(String actorUserId, String targetUserId) {
    if (!isLeader(actorUserId) || actorUserId == targetUserId) {
      return false;
    }
    final existing = findMember(targetUserId);
    // Cho phép mời nếu chưa có trong nhóm hoặc trước đó đã từ chối.
    return existing == null || existing.isRejected;
  }

  /// Chỉ trưởng nhóm mới được xóa thành viên khác đang ở trong nhóm hoặc đang chờ duyệt.
  bool canRemoveMember(String actorUserId, String targetUserId) {
    if (!isLeader(actorUserId) || targetUserId == leaderId) {
      return false;
    }
    final target = findMember(targetUserId);
    return target != null && !target.isRejected;
  }

  /// Thành viên thường đã vào nhóm được rời nhóm; trưởng nhóm không thể tự rời.
  bool canLeaveGroup(String actorUserId) {
    if (isLeader(actorUserId)) {
      return false;
    }
    return isAcceptedMember(actorUserId);
  }

  /// Chỉ trưởng nhóm được đại diện nhóm thực hiện đặt phòng.
  bool canBookRoom(String actorUserId) => isLeader(actorUserId);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is StudyGroup &&
            other.id == id &&
            other.name == name &&
            other.subject == subject &&
            other.leaderId == leaderId &&
            other.createdAt == createdAt);
  }

  @override
  int get hashCode => Object.hash(id, name, subject, leaderId, createdAt);
}
