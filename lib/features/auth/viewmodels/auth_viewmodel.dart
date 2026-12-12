import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/repositories/sync_repository.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/utils/validators.dart';
import '../data/auth_repository.dart';
import '../data/models/user_profile.dart';

/// ViewModel dùng chung quản lý phiên đăng nhập và phân quyền toàn ứng dụng.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required this._authRepository,
    this._syncRepository,
  });

  final AuthRepository _authRepository;
  final SyncRepository? _syncRepository;

  bool _isLoading = false;
  String? _error;
  UserProfile? _currentUser;

  bool get isLoading => _isLoading;
  String? get error => _error;
  UserProfile? get currentUser => _currentUser;

  bool get isAuthenticated => _currentUser != null;
  bool get isStudent => _currentUser?.isStudent ?? false;
  bool get isManager => _currentUser?.isManager ?? false;

  /// Đồng bộ dữ liệu mẫu (nếu có SyncRepository) và khôi phục phiên đăng nhập.
  Future<void> initialize() async {
    _setLoading(true);
    _error = null;
    try {
      if (_syncRepository != null) {
        await _syncRepository.syncCatalog();
      }
      _currentUser = await _authRepository.getCurrentUser();
    } on SyncException catch (e) {
      _error = e.message;
    } on AuthException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Không thể khởi tạo dữ liệu ứng dụng.';
    } finally {
      _setLoading(false);
    }
  }

  /// Xác thực và đăng nhập người dùng.
  Future<bool> login({required String email, required String password}) async {
    final emailError = Validators.email(email);
    if (emailError != null) {
      _setError(emailError);
      return false;
    }
    final passwordError = Validators.requiredField(
      password,
      fieldName: 'mật khẩu',
    );
    if (passwordError != null) {
      _setError(passwordError);
      return false;
    }

    _setLoading(true);
    _error = null;
    try {
      _currentUser = await _authRepository.login(
        email: email,
        password: password,
      );
      return true;
    } on AuthException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Đăng nhập thất bại. Vui lòng thử lại.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Kiểm tra đầu vào và đăng ký tài khoản mới.
  Future<bool> register({
    required String email,
    required String password,
    required String confirmPassword,
    required String fullName,
    String department = '',
    String className = '',
    String role = AppConstants.roleStudent,
  }) async {
    final nameError = Validators.requiredField(fullName, fieldName: 'họ tên');
    final emailError = Validators.email(email);
    final passwordError = Validators.password(password);
    final confirmError = Validators.confirmPassword(confirmPassword, password);

    final firstError = nameError ?? emailError ?? passwordError ?? confirmError;
    if (firstError != null) {
      _setError(firstError);
      return false;
    }

    _setLoading(true);
    _error = null;
    try {
      _currentUser = await _authRepository.register(
        email: email,
        password: password,
        fullName: fullName,
        department: department,
        className: className,
        role: role,
      );
      return true;
    } on AuthException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Đăng ký thất bại. Vui lòng thử lại.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Đăng xuất và xóa phiên hiện tại.
  Future<void> logout() async {
    await _authRepository.logout();
    _currentUser = null;
    _error = null;
    notifyListeners();
  }

  /// Cập nhật bản sao hồ sơ hiện tại sau khi chỉnh sửa ở màn hình cá nhân.
  void setCurrentUser(UserProfile user) {
    _currentUser = user;
    notifyListeners();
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
