import 'package:flutter/foundation.dart';

import '../../auth/data/models/user_profile.dart';
import '../../matching/data/common_availability_calculator.dart';
import '../../notification/data/models/app_notification.dart';
import '../../notification/viewmodels/notification_viewmodel.dart';
import '../data/group_repository.dart';
import '../data/models/study_group.dart';
import '../data/notes_storage.dart';

/// ViewModel quản lý danh sách nhóm, lời mời, chi tiết nhóm, giờ rảnh chung và ghi chú.
class GroupViewModel extends ChangeNotifier {
  GroupViewModel({
    required this.groupRepository,
    NotesStorage? notesStorage,
    this.availabilityCalculator = const CommonAvailabilityCalculator(),
    this.notificationViewModel,
  }) : _notesStorage = notesStorage ?? createNotesStorage();

  final GroupRepository groupRepository;
  final NotesStorage _notesStorage;
  final CommonAvailabilityCalculator availabilityCalculator;
  final NotificationViewModel? notificationViewModel;

  bool _isLoading = false;
  bool _isDetailLoading = false;
  bool _isSubmitting = false;
  bool _disposed = false;
  String? _error;
  String? _currentUserId;

  List<StudyGroup> _groups = const [];
  List<StudyGroup> _pendingInvitations = const [];
  StudyGroup? _selectedGroup;
  List<AvailabilitySlot> _commonAvailabilities = const [];
  Map<int, List<String>> _commonAvailabilitiesByDay = const {};
  String _currentNote = '';

  bool get isLoading => _isLoading;
  bool get isDetailLoading => _isDetailLoading;
  bool get isSubmitting => _isSubmitting;
  String? get error => _error;
  String? get currentUserId => _currentUserId;
  List<StudyGroup> get groups => _groups;
  List<StudyGroup> get pendingInvitations => _pendingInvitations;
  StudyGroup? get selectedGroup => _selectedGroup;
  List<AvailabilitySlot> get commonAvailabilities => _commonAvailabilities;
  Map<int, List<String>> get commonAvailabilitiesByDay =>
      _commonAvailabilitiesByDay;
  String get currentNote => _currentNote;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Tải danh sách nhóm đã tham gia và lời mời đang chờ của [userId].
  Future<void> loadGroups(String userId) async {
    _currentUserId = userId;
    _isLoading = true;
    _error = null;
    _safeNotify();

    try {
      await _refreshLists(userId);
    } on GroupException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Không thể tải danh sách nhóm học.';
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  /// Tạo nhóm học mới với [leaderId] làm trưởng nhóm.
  Future<StudyGroup?> createGroup({
    required String name,
    String subject = '',
    required String leaderId,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      _error = 'Tên nhóm học không được để trống.';
      _safeNotify();
      return null;
    }

    _currentUserId = leaderId;
    _isSubmitting = true;
    _error = null;
    _safeNotify();

    try {
      final created = await groupRepository.createGroup(
        name: trimmedName,
        subject: subject.trim(),
        leaderId: leaderId,
      );
      _selectedGroup = created;
      await _refreshLists(leaderId);
      return created;
    } on GroupException catch (e) {
      _error = e.message;
      return null;
    } catch (_) {
      _error = 'Không thể tạo nhóm học mới.';
      return null;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Tải chi tiết nhóm, giờ rảnh chung các thành viên và ghi chú buổi học.
  Future<void> loadGroupDetail(
    String groupId, {
    required String requesterId,
  }) async {
    _currentUserId = requesterId;
    _isDetailLoading = true;
    _error = null;
    _safeNotify();

    try {
      await _loadDetailInternal(groupId, requesterId: requesterId);
    } on GroupException catch (e) {
      _error = e.message;
      _selectedGroup = null;
      _commonAvailabilities = const [];
      _commonAvailabilitiesByDay = const {};
      _currentNote = '';
    } catch (_) {
      _error = 'Không thể tải thông tin chi tiết nhóm.';
    } finally {
      _isDetailLoading = false;
      _safeNotify();
    }
  }

  /// Trưởng nhóm mời sinh viên [targetUserId] vào nhóm [groupId] và tạo thông báo.
  Future<bool> inviteMember({
    required String groupId,
    required String actorUserId,
    required String targetUserId,
  }) async {
    _isSubmitting = true;
    _error = null;
    _safeNotify();

    try {
      await groupRepository.inviteMember(
        groupId: groupId,
        actorUserId: actorUserId,
        targetUserId: targetUserId,
      );
      if (_selectedGroup?.id == groupId) {
        await _loadDetailInternal(groupId, requesterId: actorUserId);
      }
      final groupName = _selectedGroup?.id == groupId
          ? _selectedGroup!.name
          : (await groupRepository.getGroupById(groupId))?.name ?? 'nhóm học';
      await notificationViewModel?.addNotification(
        userId: targetUserId,
        title: 'Lời mời tham gia nhóm',
        message: 'Bạn được mời tham gia nhóm "$groupName".',
        type: NotificationType.groupInvite,
      );
      return true;
    } on GroupException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Không thể gửi lời mời vào nhóm.';
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Chấp nhận lời mời vào nhóm [groupId].
  Future<bool> acceptInvitation({
    required String groupId,
    required String userId,
  }) async {
    _currentUserId = userId;
    _isSubmitting = true;
    _error = null;
    _safeNotify();

    try {
      await groupRepository.acceptInvitation(groupId: groupId, userId: userId);
      await _refreshLists(userId);
      if (_selectedGroup?.id == groupId) {
        await _loadDetailInternal(groupId, requesterId: userId);
      }
      return true;
    } on GroupException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Không thể chấp nhận lời mời.';
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Từ chối lời mời vào nhóm [groupId].
  Future<bool> declineInvitation({
    required String groupId,
    required String userId,
  }) async {
    _currentUserId = userId;
    _isSubmitting = true;
    _error = null;
    _safeNotify();

    try {
      await groupRepository.declineInvitation(groupId: groupId, userId: userId);
      await _refreshLists(userId);
      return true;
    } on GroupException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Không thể từ chối lời mời.';
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Thành viên thường [userId] rời khỏi nhóm [groupId].
  Future<bool> leaveGroup({
    required String groupId,
    required String userId,
  }) async {
    _currentUserId = userId;
    _isSubmitting = true;
    _error = null;
    _safeNotify();

    try {
      await groupRepository.leaveGroup(groupId: groupId, userId: userId);
      if (_selectedGroup?.id == groupId) {
        _selectedGroup = null;
        _commonAvailabilities = const [];
        _commonAvailabilitiesByDay = const {};
        _currentNote = '';
      }
      await _refreshLists(userId);
      return true;
    } on GroupException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Không thể rời nhóm học.';
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Trưởng nhóm [actorUserId] xóa thành viên [targetUserId] khỏi nhóm [groupId].
  Future<bool> removeMember({
    required String groupId,
    required String actorUserId,
    required String targetUserId,
  }) async {
    _currentUserId = actorUserId;
    _isSubmitting = true;
    _error = null;
    _safeNotify();

    try {
      await groupRepository.removeMember(
        groupId: groupId,
        actorUserId: actorUserId,
        targetUserId: targetUserId,
      );
      await _refreshLists(actorUserId);
      if (_selectedGroup?.id == groupId) {
        await _loadDetailInternal(groupId, requesterId: actorUserId);
      }
      return true;
    } on GroupException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Không thể xóa thành viên khỏi nhóm.';
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Đọc ghi chú buổi học của nhóm [groupId] qua [NotesStorage].
  Future<void> loadNote(String groupId) async {
    _error = null;
    try {
      _currentNote = await _notesStorage.readNote(groupId);
    } catch (_) {
      _error = 'Không thể đọc ghi chú buổi học.';
    }
    _safeNotify();
  }

  /// Lưu ghi chú buổi học của nhóm [groupId] qua [NotesStorage].
  Future<bool> saveNote(String groupId, String content) async {
    _isSubmitting = true;
    _error = null;
    _safeNotify();

    try {
      final requesterId = _currentUserId;
      if (requesterId != null) {
        final group = await groupRepository.getGroupById(
          groupId,
          requesterId: requesterId,
        );
        if (group == null || !group.isAcceptedMember(requesterId)) {
          throw const GroupException(
            'Bạn cần tham gia nhóm để lưu ghi chú buổi học.',
          );
        }
      }
      await _notesStorage.writeNote(groupId, content);
      _currentNote = content;
      return true;
    } on GroupException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Không thể lưu ghi chú buổi học.';
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Xóa ghi chú buổi học của nhóm [groupId] qua [NotesStorage].
  Future<bool> deleteNote(String groupId) async {
    _isSubmitting = true;
    _error = null;
    _safeNotify();

    try {
      final requesterId = _currentUserId;
      if (requesterId != null) {
        final group = await groupRepository.getGroupById(
          groupId,
          requesterId: requesterId,
        );
        if (group == null || !group.isAcceptedMember(requesterId)) {
          throw const GroupException(
            'Bạn cần tham gia nhóm để xóa ghi chú buổi học.',
          );
        }
      }
      await _notesStorage.deleteNote(groupId);
      _currentNote = '';
      return true;
    } on GroupException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Không thể xóa ghi chú buổi học.';
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  /// Xóa trạng thái nhóm trong bộ nhớ khi người dùng đăng xuất.
  void clear() {
    _currentUserId = null;
    _groups = const [];
    _pendingInvitations = const [];
    _selectedGroup = null;
    _commonAvailabilities = const [];
    _commonAvailabilitiesByDay = const {};
    _currentNote = '';
    _error = null;
    _isLoading = false;
    _isDetailLoading = false;
    _isSubmitting = false;
    _safeNotify();
  }

  Future<void> _refreshLists(String userId) async {
    final groups = await groupRepository.getGroupsForUser(userId);
    final invites = await groupRepository.getPendingInvitationsForUser(userId);
    _groups = List.unmodifiable(groups);
    _pendingInvitations = List.unmodifiable(invites);
  }

  Future<void> _loadDetailInternal(
    String groupId, {
    required String requesterId,
  }) async {
    final group = await groupRepository.getGroupById(
      groupId,
      requesterId: requesterId,
    );
    if (group == null) {
      throw const GroupException('Không tìm thấy nhóm học.');
    }

    _selectedGroup = group;
    if (group.isAcceptedMember(requesterId)) {
      final schedules = await groupRepository.getGroupMemberAvailabilities(
        groupId: groupId,
        requesterId: requesterId,
      );
      final common = availabilityCalculator.calculate(
        schedules.values.toList(),
      );
      _commonAvailabilities = List.unmodifiable(common);
      _commonAvailabilitiesByDay = Map.unmodifiable(
        availabilityCalculator.groupByDay(common),
      );
      _currentNote = await _notesStorage.readNote(groupId);
    } else {
      _commonAvailabilities = const [];
      _commonAvailabilitiesByDay = const {};
      _currentNote = '';
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
