import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../auth/data/models/user_profile.dart';
import '../../group/data/models/study_group.dart';
import '../../matching/data/common_availability_calculator.dart';
import '../data/insight_repository.dart';
import '../data/room_scorer.dart';

class RoomSuggestionViewModel extends ChangeNotifier {
  RoomSuggestionViewModel({
    required InsightRepository insightRepository,
    this.availabilityCalculator = const CommonAvailabilityCalculator(),
    this.scorer = const RoomScorer(),
  }) : _repository = insightRepository;

  final InsightRepository _repository;
  final CommonAvailabilityCalculator availabilityCalculator;
  final RoomScorer scorer;

  bool _isLoading = false;
  bool _disposed = false;
  int _requestId = 0;
  String? _error;
  UserProfile? _user;
  DateTime? _startDate;
  DateTime? _endDate;
  String? _selectedGroupId;
  int _groupSize = 0;
  List<StudyGroup> _groups = const [];
  List<AvailabilitySlot> _weeklyCommonSlots = const [];
  List<RoomSlot> _commonSlots = const [];
  List<RoomCandidate> _candidates = const [];
  List<RoomScore> _suggestions = const [];
  List<String> _requiredEquipment = const [];

  bool get isLoading => _isLoading;
  String? get error => _error;
  DateTime? get startDate => _startDate;
  DateTime? get endDate => _endDate;
  String? get selectedGroupId => _selectedGroupId;
  int get groupSize => _groupSize;
  List<StudyGroup> get groups => _groups;
  List<AvailabilitySlot> get weeklyCommonSlots => _weeklyCommonSlots;
  List<RoomSlot> get commonSlots => _commonSlots;
  List<RoomScore> get suggestions => _suggestions;
  List<String> get requiredEquipment => _requiredEquipment;

  List<String> get availableEquipment {
    final names = {
      for (final candidate in _candidates)
        for (final item in candidate.room.equipment) item.trim().toLowerCase(),
    }..remove('');
    return List.unmodifiable(names.toList()..sort());
  }

  Future<void> loadSuggestions({
    required UserProfile? user,
    required DateTime startDate,
    required DateTime endDate,
    String? groupId,
  }) async {
    if (_disposed) return;
    final request = ++_requestId;
    final sameUser = _user?.id == user?.id;
    final requestedGroup = groupId ?? (sameUser ? _selectedGroupId : null);
    if (!sameUser) _requiredEquipment = const [];
    _user = user;
    _startDate = DateTime(startDate.year, startDate.month, startDate.day);
    _endDate = DateTime(endDate.year, endDate.month, endDate.day);
    _selectedGroupId = requestedGroup;
    _groups = const [];
    _clearResults();
    _error = null;
    _isLoading = true;
    notifyListeners();

    try {
      if (user == null || user.id.trim().isEmpty || !user.isStudent) {
        _selectedGroupId = null;
        throw const InsightException('Cần đăng nhập bằng tài khoản sinh viên.');
      }
      if (_endDate!.isBefore(_startDate!)) {
        throw const InsightException(
          'Ngày kết thúc phải từ ngày bắt đầu trở đi.',
        );
      }
      final groups = await _repository.getSuggestionGroups(userId: user.id);
      if (!_isCurrent(request)) return;
      // Kiểm tra lại ở ViewModel trước khi tải lịch của nhóm.
      _groups = List.unmodifiable(
        groups.where((group) => group.isAcceptedMember(user.id)),
      );
      if (requestedGroup != null &&
          !_groups.any((group) => group.id == requestedGroup)) {
        _selectedGroupId = null;
        throw const InsightException('Bạn chưa tham gia nhóm học này.');
      }
      if (_groups.isEmpty) {
        _selectedGroupId = null;
        return;
      }
      _selectedGroupId = requestedGroup ?? _groups.first.id;
      final schedules = await _repository.getGroupAvailabilities(
        userId: user.id,
        groupId: _selectedGroupId!,
      );
      if (!_isCurrent(request)) return;
      if (!schedules.containsKey(user.id)) {
        _selectedGroupId = null;
        throw const InsightException('Bạn chưa tham gia nhóm học này.');
      }
      _groupSize = schedules.length;
      _weeklyCommonSlots = List.unmodifiable(
        availabilityCalculator.calculate(schedules.values.toList()),
      );
      _commonSlots = _expandSlots(_weeklyCommonSlots, _startDate!, _endDate!);
      if (_commonSlots.isEmpty) return;

      final candidates = await _repository.getRoomCandidates(
        userId: user.id,
        slots: _commonSlots,
      );
      if (!_isCurrent(request)) return;
      _candidates = List.unmodifiable(candidates);
      _suggestions = List.unmodifiable(
        scorer
            .rank(
              candidates: candidates,
              groupSize: _groupSize,
              commonSlots: _commonSlots,
              requiredEquipment: _requiredEquipment,
            )
            .where((score) => score.missingEquipment.isEmpty),
      );
    } on InsightException catch (e) {
      if (_isCurrent(request)) {
        _error = e.message;
        _clearResults();
      }
    } catch (_) {
      if (_isCurrent(request)) {
        _error = 'Không thể tải gợi ý phòng. Vui lòng thử lại.';
        _clearResults();
      }
    } finally {
      if (_isCurrent(request)) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> selectGroup(String groupId) async {
    if (_disposed) return;
    _selectedGroupId = groupId;
    await refresh();
  }

  Future<void> setEquipmentFilter(Iterable<String> equipment) async {
    if (_disposed) return;
    final normalized =
        equipment
            .map((name) => name.trim().toLowerCase())
            .where((name) => name.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    _requiredEquipment = List.unmodifiable(normalized);
    await refresh();
  }

  Future<void> refresh() async {
    if (_disposed) return;
    if (_startDate == null || _endDate == null) {
      notifyListeners();
      return;
    }
    await loadSuggestions(
      user: _user,
      startDate: _startDate!,
      endDate: _endDate!,
      groupId: _selectedGroupId,
    );
  }

  List<RoomSlot> _expandSlots(
    List<AvailabilitySlot> weekly,
    DateTime start,
    DateTime end,
  ) {
    final result = <RoomSlot>[];
    final last = DateTime.utc(end.year, end.month, end.day);
    for (
      var day = DateTime.utc(start.year, start.month, start.day);
      !day.isAfter(last);
      day = day.add(const Duration(days: 1))
    ) {
      for (final slot in weekly) {
        // Hồ sơ lưu thứ 2 = 2, ... Chủ nhật = 8; Dart weekday chạy từ 1 đến 7.
        if (slot.dayOfWeek == day.weekday + 1 &&
            AppConstants.studySlots.contains(slot.slot)) {
          result.add(RoomSlot(date: day, slot: slot.slot));
        }
      }
    }
    return List.unmodifiable(result);
  }

  void _clearResults() {
    _groupSize = 0;
    _weeklyCommonSlots = const [];
    _commonSlots = const [];
    _candidates = const [];
    _suggestions = const [];
  }

  bool _isCurrent(int request) => !_disposed && request == _requestId;

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    super.dispose();
  }
}
