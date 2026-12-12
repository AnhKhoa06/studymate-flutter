import 'package:flutter/foundation.dart';

import '../../../core/utils/validators.dart';
import '../data/auth_repository.dart';
import '../data/models/user_profile.dart';
import 'auth_viewmodel.dart';

/// ViewModel quản lý việc xem và cập nhật hồ sơ học tập, giờ rảnh theo tuần.
class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({
    required this._authRepository,
    required this._authViewModel,
  });

  final AuthRepository _authRepository;
  final AuthViewModel _authViewModel;

  bool _isLoading = false;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;
  UserProfile? get profile => _authViewModel.currentUser;

  /// Lưu thông tin hồ sơ, môn học và lưới giờ rảnh xuống SQLite.
  Future<bool> saveProfile({
    required String fullName,
    required String department,
    required String className,
    required String level,
    required String goal,
    required List<String> subjects,
    required List<AvailabilitySlot> availabilities,
  }) async {
    final current = _authViewModel.currentUser;
    if (current == null) {
      _setError('Phiên đăng nhập đã hết hạn.');
      return false;
    }

    final nameError = Validators.requiredField(
      fullName,
      fieldName: 'họ và tên',
    );
    if (nameError != null) {
      _setError(nameError);
      return false;
    }

    _setLoading(true);
    _error = null;
    try {
      final updated = await _authRepository.updateProfile(
        userId: current.id,
        fullName: fullName,
        department: department,
        className: className,
        level: level,
        goal: goal,
        subjects: subjects,
        availabilities: availabilities,
      );
      _authViewModel.setCurrentUser(updated);
      return true;
    } on AuthException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Không thể cập nhật hồ sơ lúc này.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String message) {
    _error = message;
    notifyListeners();
  }
}
