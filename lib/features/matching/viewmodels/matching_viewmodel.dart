import 'package:flutter/foundation.dart';

import '../data/match_criterion.dart';
import '../data/matching_repository.dart';
import '../data/models/student_match.dart';

// Bảng chữ cái tiếng Việt có dấu -> chữ gốc, để tìm kiếm không cần gõ dấu.
const Map<String, String> _vietnameseGroups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

final Map<String, String> _accentMap = {
  for (final group in _vietnameseGroups.entries)
    for (final char in group.value.split('')) char: group.key,
};

/// Chuyển về chữ thường và bỏ dấu, ví dụ "Đinh Lê" -> "dinh le".
String _normalize(String text) {
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    buffer.write(_accentMap[char] ?? char);
  }
  return buffer.toString();
}

/// ViewModel quản lý danh sách bạn học: tải, chấm điểm, sắp xếp và lọc.
/// Không import widget nào: View lắng nghe qua ListenableBuilder.
class MatchingViewModel extends ChangeNotifier {
  MatchingViewModel({
    required MatchingRepository matchingRepository,
    this.calculator = const MatchScoreCalculator(),
  }) : _repository = matchingRepository;

  final MatchingRepository _repository;
  final MatchScoreCalculator calculator;

  bool _isLoading = false;
  String? _error;
  bool _disposed = false;

  List<StudentMatch> _allMatches = const [];
  String? _selectedSubject;
  String _searchQuery = '';

  bool get isLoading => _isLoading;
  String? get error => _error;
  String? get selectedSubject => _selectedSubject;
  String get searchQuery => _searchQuery;

  /// Danh sách đang hiển thị sau khi áp dụng bộ lọc môn và từ khóa.
  List<StudentMatch> get matches {
    final subject = _selectedSubject?.trim().toLowerCase();
    final query = _normalize(_searchQuery.trim());

    return _allMatches.where((match) {
      if (subject != null && subject.isNotEmpty) {
        final hasSubject = match.subjects.any(
          (s) => s.trim().toLowerCase() == subject,
        );
        if (!hasSubject) return false;
      }
      if (query.isNotEmpty && !_matchesQuery(match, query)) return false;
      return true;
    }).toList();
  }

  /// Các môn xuất hiện ở bạn học (không trùng, sắp A-Z) để làm chip lọc.
  List<String> get availableSubjects {
    final bySubject = <String, String>{};
    for (final match in _allMatches) {
      for (final subject in match.subjects) {
        final key = subject.trim().toLowerCase();
        if (key.isEmpty) continue;
        bySubject.putIfAbsent(key, () => subject.trim());
      }
    }
    return bySubject.values.toList()..sort();
  }

  /// Tải bạn học của [currentUserId] rồi chấm điểm và sắp xếp.
  Future<void> loadMatches(String currentUserId) async {
    if (_isLoading || _disposed) return;

    _isLoading = true;
    _error = null;
    _notify();

    try {
      final me = await _repository.getStudentProfile(currentUserId);
      final candidates = await _repository.getCandidates(currentUserId);

      final scored = candidates.map((candidate) {
        final profile = candidate.profile;
        final match = StudentMatch(
          id: profile.id,
          fullName: profile.fullName,
          level: profile.level,
          goal: profile.goal,
          email: candidate.emailRevealed ? profile.email : null,
          department: profile.department,
          className: profile.className,
          subjects: profile.subjects,
          availabilities: profile.availabilities,
        );
        return calculator.evaluate(me, match);
      }).toList();

      scored.sort((a, b) {
        final byScore = b.totalScore.compareTo(a.totalScore);
        return byScore != 0 ? byScore : a.fullName.compareTo(b.fullName);
      });
      _allMatches = scored;
    } on MatchingException catch (e) {
      _error = e.message;
      _allMatches = const [];
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Chọn môn để lọc; truyền null để bỏ lọc môn.
  void setSubjectFilter(String? subject) {
    _selectedSubject = subject;
    _notify();
  }

  /// Cập nhật từ khóa tìm kiếm (tên, lớp, khoa hoặc môn học), không phân biệt
  /// hoa thường và không cần gõ dấu.
  void setSearchQuery(String query) {
    _searchQuery = query;
    _notify();
  }

  /// Bỏ toàn bộ bộ lọc.
  void clearFilters() {
    _selectedSubject = null;
    _searchQuery = '';
    _notify();
  }

  bool _matchesQuery(StudentMatch match, String query) {
    bool contains(String text) => _normalize(text).contains(query);

    return contains(match.fullName) ||
        contains(match.className) ||
        contains(match.department) ||
        match.subjects.any(contains);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
