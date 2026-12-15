import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/data/models/user_profile.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../group/data/models/study_group.dart';
import '../../room/data/models/room_booking.dart';
import '../../room/views/room_detail_screen.dart';
import '../data/room_scorer.dart';
import '../viewmodels/room_suggestion_viewmodel.dart';

class RoomSuggestionScreen extends StatefulWidget {
  const RoomSuggestionScreen({
    super.key,
    required this.viewModel,
    this.initialGroupId,
    this.initialDate,
  });

  /// Bên tạo màn hình chịu trách nhiệm dispose ViewModel được truyền vào.
  final RoomSuggestionViewModel viewModel;
  final String? initialGroupId;
  final DateTime? initialDate;

  @override
  State<RoomSuggestionScreen> createState() => _RoomSuggestionScreenState();
}

class _RoomSuggestionScreenState extends State<RoomSuggestionScreen> {
  late DateTime _startDate;
  UserProfile? _user;
  bool _initialized = false;
  bool _loadStarted = false;
  bool _isNavigating = false;
  int _loadGeneration = 0;
  final Set<String> _selectedEquipment = {};

  DateTime get _endDate =>
      DateTime(_startDate.year, _startDate.month, _startDate.day + 6);

  @override
  void initState() {
    super.initState();
    final date = widget.initialDate ?? DateTime.now();
    _startDate = DateTime(date.year, date.month, date.day);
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
    if (_user?.id != user?.id) _selectedEquipment.clear();
    _initialized = true;
    _user = user;
    _queueLoad();
  }

  @override
  void didUpdateWidget(RoomSuggestionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel ||
        oldWidget.initialGroupId != widget.initialGroupId) {
      _selectedEquipment.clear();
      _queueLoad();
    }
  }

  void _queueLoad() {
    _loadStarted = false;
    final generation = ++_loadGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() => _loadStarted = true);
      _load(groupId: widget.initialGroupId);
    });
  }

  Future<void> _load({String? groupId}) => widget.viewModel.loadSuggestions(
    user: _user,
    startDate: _startDate,
    endDate: _endDate,
    groupId: groupId,
  );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(_startDate.year - 1),
      lastDate: DateTime(_startDate.year + 1, 12, 31),
    );
    if (!mounted || picked == null) return;
    setState(() => _startDate = picked);
    await _load();
  }

  void _filterEquipment(String name, bool selected) {
    setState(() {
      if (selected) {
        _selectedEquipment.add(name);
      } else {
        _selectedEquipment.remove(name);
      }
    });
    widget.viewModel.setEquipmentFilter(_selectedEquipment);
  }

  /// Đặt nhóm đang chọn lên đầu danh sách để RoomDetailScreen chọn sẵn đúng nhóm.
  List<StudyGroup> _orderedGroupsForBooking() {
    final vm = widget.viewModel;
    final selectedId = vm.selectedGroupId;
    if (selectedId == null) return vm.groups;
    return [
      for (final group in vm.groups)
        if (group.id == selectedId) group,
      for (final group in vm.groups)
        if (group.id != selectedId) group,
    ];
  }

  Future<void> _openBooking({
    required RoomScore score,
    required RoomSlot slot,
  }) async {
    final user = _user;
    if (_isNavigating || user == null || !user.isStudent) return;
    _isNavigating = true;
    try {
      final orderedGroups = _orderedGroupsForBooking();
      final created = await Navigator.push<RoomBooking>(
        context,
        MaterialPageRoute(
          builder: (_) => RoomDetailScreen(
            room: score.room,
            initialDate: slot.date,
            initialSlot: slot.slot,
            initialGroups: orderedGroups.isEmpty ? null : orderedGroups,
            currentUserId: user.id,
            currentUserReputation: user.reputationScore,
          ),
        ),
      );
      if (created != null && mounted && _user?.isStudent == true) {
        await _load();
      }
    } finally {
      _isNavigating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Gợi ý phòng'),
          actions: [
            IconButton(
              tooltip: 'Làm mới gợi ý',
              onPressed: vm.isLoading || _user?.isStudent != true
                  ? null
                  : () => _load(),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: _user?.isStudent != true
            ? const Center(
                child: Text('Cần đăng nhập bằng tài khoản sinh viên.'),
              )
            : !_loadStarted
            ? const Center(child: CircularProgressIndicator())
            : switch ((vm.isLoading, vm.error)) {
                (true, _) => const Center(child: CircularProgressIndicator()),
                (false, final String message) => Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(message, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => _load(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                ),
                (false, null) => _buildSuggestions(context),
              },
      ),
    );
  }

  Widget _buildSuggestions(BuildContext context) {
    final vm = widget.viewModel;
    final equipment = {...vm.availableEquipment, ..._selectedEquipment}.toList()
      ..sort();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        OutlinedButton.icon(
          onPressed: _pickDate,
          icon: const Icon(Icons.date_range),
          label: Text(
            '7 ngày: ${_displayDate(_startDate)} – ${_displayDate(_endDate)}',
          ),
        ),
        const SizedBox(height: 16),
        if (vm.groups.isEmpty)
          const Text(
            'Bạn chưa tham gia nhóm học nào. Hãy tạo hoặc tham gia nhóm trước.',
          )
        else ...[
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Nhóm học'),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: vm.selectedGroupId,
                items: [
                  for (final group in vm.groups)
                    DropdownMenuItem(value: group.id, child: Text(group.name)),
                ],
                onChanged: (id) {
                  if (id != null) vm.selectGroup(id);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${vm.groupSize} thành viên • ${vm.commonSlots.length} ca rảnh chung trong khoảng chọn',
          ),
          const SizedBox(height: 16),
          Text(
            'Thiết bị cần có',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (equipment.isEmpty)
            const Text('Chưa có thiết bị để lọc trong các phòng phù hợp.')
          else
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final name in equipment)
                  FilterChip(
                    label: Text(name),
                    selected: _selectedEquipment.contains(name),
                    onSelected: (selected) => _filterEquipment(name, selected),
                  ),
              ],
            ),
          if (_selectedEquipment.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () {
                  setState(_selectedEquipment.clear);
                  vm.setEquipmentFilter(const []);
                },
                child: const Text('Xóa bộ lọc thiết bị'),
              ),
            ),
          const SizedBox(height: 16),
          if (vm.commonSlots.isEmpty)
            const Text(
              'Nhóm chưa có ca rảnh chung trong khoảng ngày này. Hãy kiểm tra lịch của các thành viên.',
            )
          else if (vm.suggestions.isEmpty)
            const Text(
              'Không có phòng đủ chỗ, trống ca chung và đáp ứng bộ lọc thiết bị.',
            )
          else ...[
            Text(
              '${vm.suggestions.length} phòng, xếp theo điểm phù hợp giảm dần',
            ),
            const SizedBox(height: 8),
            for (final score in vm.suggestions)
              _SuggestionCard(
                score: score,
                onSelectSlot: (slot) => _openBooking(score: score, slot: slot),
              ),
          ],
        ],
      ],
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.score, required this.onSelectSlot});

  final RoomScore score;
  final ValueChanged<RoomSlot> onSelectSlot;

  @override
  Widget build(BuildContext context) {
    final room = score.room;
    final firstSlot = score.matchingSlots.isEmpty
        ? null
        : score.matchingSlots.first;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: firstSlot == null ? null : () => onSelectSlot(firstSlot),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      room.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${score.totalScore.toStringAsFixed(1)}/100',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              if (room.building.isNotEmpty) Text(room.building),
              Text('Sức chứa: ${room.capacity} người'),
              const SizedBox(height: 8),
              Text(
                'Thiết bị: ${room.equipment.isEmpty ? 'Chưa có' : room.equipment.join(', ')}',
              ),
              const SizedBox(height: 12),
              Text(
                'Lý do gợi ý',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final reason in score.reasons) Text('• $reason'),
              const SizedBox(height: 12),
              Text('Ca phù hợp', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final slot in score.matchingSlots)
                    ActionChip(
                      avatar: const Icon(Icons.schedule, size: 16),
                      label: Text('${_displayDate(slot.date)} • ${slot.slot}'),
                      onPressed: () => onSelectSlot(slot),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  onPressed: firstSlot == null
                      ? null
                      : () => onSelectSlot(firstSlot),
                  icon: const Icon(Icons.event_available),
                  label: const Text('Đặt phòng'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _displayDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
