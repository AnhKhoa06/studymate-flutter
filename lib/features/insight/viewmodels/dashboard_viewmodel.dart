import 'package:flutter/foundation.dart';

import '../../auth/data/models/user_profile.dart';
import '../data/insight_repository.dart';

/// Quản lý dữ liệu thống kê tổng quan cho MANAGER theo 3 trạng thái MVVM.
class DashboardViewModel extends ChangeNotifier {
  DashboardViewModel({required InsightRepository insightRepository})
    : _repository = insightRepository;

  final InsightRepository _repository;

  bool _isLoading = false;
  bool _disposed = false;
  int _requestId = 0;
  String? _error;
  UserProfile? _user;
  DateTime? _startDate;
  DateTime? _endDate;
  DashboardStats? _stats;

  bool get isLoading => _isLoading;
  String? get error => _error;
  DateTime? get startDate => _startDate;
  DateTime? get endDate => _endDate;
  DashboardStats? get stats => _stats;

  List<RoomOccupancy> get roomOccupancies =>
      _stats?.roomOccupancies ?? const [];
  List<SlotDemand> get slotDemands => _stats?.slotDemands ?? const [];
  int get pendingCount => _stats?.pendingCount ?? 0;
  int get activeRoomCount => roomOccupancies.length;

  int get totalOccupiedSlots =>
      roomOccupancies.fold(0, (sum, item) => sum + item.occupiedSlots);

  int get totalCapacitySlots =>
      roomOccupancies.fold(0, (sum, item) => sum + item.totalSlots);

  double get overallOccupancyPercent => totalCapacitySlots == 0
      ? 0
      : totalOccupiedSlots * 100 / totalCapacitySlots;

  /// Ca có lượt APPROVED/CHECKED_IN cao nhất; trả null khi chưa có lượt nào.
  SlotDemand? get peakSlot =>
      slotDemands.isEmpty || slotDemands.first.bookingCount <= 0
      ? null
      : slotDemands.first;

  /// Danh sách các ca đồng hạng cao nhất (rỗng nếu chưa có lượt đặt hợp lệ).
  List<SlotDemand> get peakSlots {
    final peak = peakSlot;
    if (peak == null) return const [];
    return List.unmodifiable(
      slotDemands.where((item) => item.bookingCount == peak.bookingCount),
    );
  }

  Future<void> loadDashboard({
    required UserProfile? user,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    if (_disposed) return;
    final request = ++_requestId;
    _user = user;
    _startDate = DateTime(startDate.year, startDate.month, startDate.day);
    _endDate = DateTime(endDate.year, endDate.month, endDate.day);
    _stats = null;
    _error = null;
    _isLoading = true;
    notifyListeners();

    try {
      // Kiểm tra phiên và vai trò MANAGER ở ViewModel trước khi gọi Repository.
      if (user == null || user.id.trim().isEmpty || !user.isManager) {
        throw const InsightException('Cần đăng nhập bằng tài khoản quản lý.');
      }
      if (_endDate!.isBefore(_startDate!)) {
        throw const InsightException(
          'Ngày kết thúc phải từ ngày bắt đầu trở đi.',
        );
      }
      final stats = await _repository.getDashboardStats(
        managerId: user.id,
        startDate: _startDate!,
        endDate: _endDate!,
      );
      if (!_isCurrent(request)) return;
      _stats = stats;
    } on InsightException catch (e) {
      if (_isCurrent(request)) {
        _error = e.message;
        _stats = null;
      }
    } catch (_) {
      if (_isCurrent(request)) {
        _error = 'Không thể tải thống kê tổng quan. Vui lòng thử lại.';
        _stats = null;
      }
    } finally {
      if (_isCurrent(request)) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> setDateRange({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    if (_disposed) return;
    await loadDashboard(user: _user, startDate: startDate, endDate: endDate);
  }

  Future<void> refresh() async {
    if (_disposed) return;
    if (_startDate == null || _endDate == null) {
      notifyListeners();
      return;
    }
    await loadDashboard(
      user: _user,
      startDate: _startDate!,
      endDate: _endDate!,
    );
  }

  void clear() {
    if (_disposed) return;
    _requestId++;
    _isLoading = false;
    _error = null;
    _user = null;
    _startDate = null;
    _endDate = null;
    _stats = null;
    notifyListeners();
  }

  bool _isCurrent(int request) => !_disposed && request == _requestId;

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    super.dispose();
  }
}
