import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/data/models/user_profile.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../data/insight_repository.dart';
import '../viewmodels/dashboard_viewmodel.dart';

enum _RangePreset { today, week, month, custom }

/// Màn hình Dashboard thống kê tổng quan cho vai trò MANAGER.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.viewModel,
    this.initialStartDate,
    this.initialEndDate,
  });

  /// Bên tạo màn hình chịu trách nhiệm dispose ViewModel được truyền vào.
  final DashboardViewModel viewModel;
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late DateTime _anchorDate;
  late DateTime _startDate;
  late DateTime _endDate;
  _RangePreset _preset = _RangePreset.week;
  UserProfile? _user;
  bool _initialized = false;
  bool _loadStarted = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    final rawStart = widget.initialStartDate ?? DateTime.now();
    _anchorDate = DateTime(rawStart.year, rawStart.month, rawStart.day);
    _startDate = _anchorDate;
    if (widget.initialEndDate != null) {
      final rawEnd = widget.initialEndDate!;
      _endDate = DateTime(rawEnd.year, rawEnd.month, rawEnd.day);
      final days = _endDate.difference(_startDate).inDays;
      _preset = switch (days) {
        0 => _RangePreset.today,
        6 => _RangePreset.week,
        29 => _RangePreset.month,
        _ => _RangePreset.custom,
      };
    } else {
      _endDate = DateTime(
        _startDate.year,
        _startDate.month,
        _startDate.day + 6,
      );
      _preset = _RangePreset.week;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    UserProfile? user;
    try {
      user = Provider.of<AuthViewModel>(context).currentUser;
    } on ProviderNotFoundException {
      user = null;
    }
    if (_initialized && identical(user, _user)) return;
    _initialized = true;
    _user = user;
    if (user?.isManager == true) {
      _queueLoad();
    } else {
      _loadGeneration++;
      _loadStarted = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _user?.isManager == true) return;
        widget.viewModel.clear();
      });
    }
  }

  @override
  void didUpdateWidget(DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      if (_user?.isManager == true) {
        _queueLoad();
      }
    }
  }

  void _queueLoad() {
    _loadStarted = false;
    final generation = ++_loadGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() => _loadStarted = true);
      _load();
    });
  }

  Future<void> _load() => widget.viewModel.loadDashboard(
    user: _user,
    startDate: _startDate,
    endDate: _endDate,
  );

  Future<void> _applyPreset(_RangePreset preset) async {
    final end = switch (preset) {
      _RangePreset.today => _anchorDate,
      _RangePreset.week => DateTime(
        _anchorDate.year,
        _anchorDate.month,
        _anchorDate.day + 6,
      ),
      _RangePreset.month => DateTime(
        _anchorDate.year,
        _anchorDate.month,
        _anchorDate.day + 29,
      ),
      _RangePreset.custom => _endDate,
    };
    setState(() {
      _preset = preset;
      _startDate = _anchorDate;
      _endDate = end;
    });
    await _load();
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      firstDate: DateTime(_anchorDate.year - 1),
      lastDate: DateTime(_anchorDate.year + 1, 12, 31),
    );
    if (!mounted || picked == null) return;
    setState(() {
      _startDate = DateTime(
        picked.start.year,
        picked.start.month,
        picked.start.day,
      );
      _endDate = DateTime(picked.end.year, picked.end.month, picked.end.day);
      _preset = _RangePreset.custom;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        if (_user?.isManager != true) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Cần đăng nhập bằng tài khoản quản lý.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!_loadStarted) {
          return const Center(child: CircularProgressIndicator());
        }
        return switch ((vm.isLoading, vm.error, vm.stats)) {
          (true, _, _) => const Center(child: CircularProgressIndicator()),
          (false, final String message, _) => _DashboardErrorView(
            message: message,
            onRetry: _load,
          ),
          (false, null, null) => _DashboardEmptyView(onRefresh: _load),
          (false, null, final DashboardStats _) => _buildContent(context),
        };
      },
    );
  }

  Widget _buildContent(BuildContext context) {
    final vm = widget.viewModel;
    final theme = Theme.of(context);
    final peak = vm.peakSlot;
    final peakValue = peak == null ? 'Chưa có' : peak.slot;
    final peakSubtitle = peak == null
        ? '0 lượt đặt'
        : vm.peakSlots.length > 1
        ? '${peak.bookingCount} lượt (+${vm.peakSlots.length - 1} ca đồng hạng)'
        : '${peak.bookingCount} lượt đã duyệt/check-in';

    final metricCards = [
      _MetricCard(
        title: 'Yêu cầu chờ duyệt',
        value: '${vm.pendingCount}',
        subtitle: vm.pendingCount == 0
            ? 'Không có yêu cầu tồn đọng'
            : 'Cần quản lý xử lý',
        icon: Icons.pending_actions_outlined,
        highlight: vm.pendingCount > 0,
      ),
      _MetricCard(
        title: 'Tỷ lệ lấp đầy',
        value: '${vm.overallOccupancyPercent.toStringAsFixed(1)}%',
        subtitle: '${vm.totalOccupiedSlots}/${vm.totalCapacitySlots} ca',
        icon: Icons.pie_chart_outline,
      ),
      _MetricCard(
        title: 'Phòng hoạt động',
        value: '${vm.activeRoomCount}',
        subtitle: 'Đang mở đặt phòng',
        icon: Icons.meeting_room_outlined,
      ),
      _MetricCard(
        title: 'Ca cao điểm',
        value: peakValue,
        subtitle: peakSubtitle,
        icon: Icons.trending_up,
      ),
    ];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDateRange,
                  icon: const Icon(Icons.date_range, size: 18),
                  label: Text(
                    '${_displayDate(_startDate)} – ${_displayDate(_endDate)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Làm mới thống kê',
                onPressed: vm.isLoading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: const Text('Hôm nay'),
                selected: _preset == _RangePreset.today,
                onSelected: (_) => _applyPreset(_RangePreset.today),
              ),
              ChoiceChip(
                label: const Text('7 ngày'),
                selected: _preset == _RangePreset.week,
                onSelected: (_) => _applyPreset(_RangePreset.week),
              ),
              ChoiceChip(
                label: const Text('30 ngày'),
                selected: _preset == _RangePreset.month,
                onSelected: (_) => _applyPreset(_RangePreset.month),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Tổng quan', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 400) {
                return Column(
                  children: [
                    for (var i = 0; i < metricCards.length; i++) ...[
                      metricCards[i],
                      if (i < metricCards.length - 1) const SizedBox(height: 8),
                    ],
                  ],
                );
              }
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: metricCards[0]),
                      const SizedBox(width: 12),
                      Expanded(child: metricCards[1]),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: metricCards[2]),
                      const SizedBox(width: 12),
                      Expanded(child: metricCards[3]),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Text('Tỷ lệ lấp đầy theo phòng', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (vm.roomOccupancies.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Chưa có phòng đang hoạt động để thống kê.'),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    for (var i = 0; i < vm.roomOccupancies.length; i++) ...[
                      _RoomOccupancyRow(item: vm.roomOccupancies[i]),
                      if (i < vm.roomOccupancies.length - 1)
                        const Divider(height: 20),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text('Phân bố lượt đặt theo ca', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (var i = 0; i < vm.slotDemands.length; i++) ...[
                    _SlotDemandRow(
                      demand: vm.slotDemands[i],
                      isPeak:
                          peak != null &&
                          vm.slotDemands[i].bookingCount == peak.bookingCount,
                    ),
                    if (i < vm.slotDemands.length - 1)
                      const Divider(height: 20),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    this.highlight = false,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = highlight
        ? theme.colorScheme.error
        : theme.colorScheme.primary;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: accent),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: theme.textTheme.labelLarge)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: accent,
              ),
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _RoomOccupancyRow extends StatelessWidget {
  const _RoomOccupancyRow({required this.item});

  final RoomOccupancy item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(item.roomName, style: theme.textTheme.titleSmall),
            ),
            const SizedBox(width: 8),
            Text(
              '${item.occupancyPercent.toStringAsFixed(1)}%',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${item.occupiedSlots}/${item.totalSlots} ca đã duyệt hoặc check-in',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _SlotDemandRow extends StatelessWidget {
  const _SlotDemandRow({required this.demand, required this.isPeak});

  final SlotDemand demand;
  final bool isPeak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(demand.slot, style: theme.textTheme.titleSmall),
            ),
            const SizedBox(width: 8),
            Text(
              '${demand.bookingCount} lượt',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: isPeak ? FontWeight.bold : FontWeight.normal,
                color: isPeak ? theme.colorScheme.primary : null,
              ),
            ),
          ],
        ),
        if (isPeak) ...[
          const SizedBox(height: 2),
          Text(
            'Ca cao điểm',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ],
    );
  }
}

class _DashboardErrorView extends StatelessWidget {
  const _DashboardErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 42),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardEmptyView extends StatelessWidget {
  const _DashboardEmptyView({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Chưa có dữ liệu thống kê.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Tải thống kê'),
            ),
          ],
        ),
      ),
    );
  }
}

String _displayDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
