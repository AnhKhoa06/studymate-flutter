import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/validators.dart';
import '../data/auth_repository.dart';
import '../data/models/user_profile.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/profile_viewmodel.dart';
import '../viewmodels/theme_viewmodel.dart';

/// Màn hình hồ sơ học tập, chọn giờ rảnh theo tuần và chuyển giao diện sáng/tối.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.viewModel});

  final ProfileViewModel? viewModel;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Map<int, String> _dayLabels = {
    2: 'T2',
    3: 'T3',
    4: 'T4',
    5: 'T5',
    6: 'T6',
    7: 'T7',
    8: 'CN',
  };

  static const Map<String, String> _levelLabels = {
    'BASIC': 'Cơ bản',
    'MEDIUM': 'Trung bình',
    'ADVANCED': 'Nâng cao',
  };

  static const Map<String, String> _goalLabels = {
    'EXAM_PREP': 'Ôn thi',
    'GROUP_PROJECT': 'Làm bài tập nhóm',
    'DEEP_DIVE': 'Nâng cao kiến thức',
  };

  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _departmentController = TextEditingController();
  final _classNameController = TextEditingController();
  final _subjectController = TextEditingController();

  late final ProfileViewModel _viewModel;
  late final bool _ownsViewModel;

  String _selectedLevel = 'MEDIUM';
  String _selectedGoal = 'EXAM_PREP';
  List<String> _subjects = [];
  Set<AvailabilitySlot> _selectedSlots = {};
  bool _initializedFromProfile = false;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
      _ownsViewModel = false;
    } else {
      _viewModel = ProfileViewModel(
        authRepository: context.read<AuthRepository>(),
        authViewModel: context.read<AuthViewModel>(),
      );
      _ownsViewModel = true;
    }
    _syncFieldsFromProfile(_viewModel.profile);
  }

  void _syncFieldsFromProfile(UserProfile? profile) {
    if (profile == null || _initializedFromProfile) return;
    _fullNameController.text = profile.fullName;
    _departmentController.text = profile.department;
    _classNameController.text = profile.className;
    _selectedLevel = _levelLabels.containsKey(profile.level)
        ? profile.level
        : 'MEDIUM';
    _selectedGoal = _goalLabels.containsKey(profile.goal)
        ? profile.goal
        : 'EXAM_PREP';
    _subjects = List<String>.from(profile.subjects);
    _selectedSlots = Set<AvailabilitySlot>.from(profile.availabilities);
    _initializedFromProfile = true;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _departmentController.dispose();
    _classNameController.dispose();
    _subjectController.dispose();
    if (_ownsViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  void _addSubject() {
    final name = _subjectController.text.trim();
    if (name.isEmpty) return;
    if (!_subjects.contains(name)) {
      setState(() {
        _subjects.add(name);
      });
    }
    _subjectController.clear();
  }

  void _toggleSlot(int dayOfWeek, String slot) {
    final target = AvailabilitySlot(dayOfWeek: dayOfWeek, slot: slot);
    setState(() {
      if (_selectedSlots.contains(target)) {
        _selectedSlots.remove(target);
      } else {
        _selectedSlots.add(target);
      }
    });
  }

  Future<void> _save() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final success = await _viewModel.saveProfile(
      fullName: _fullNameController.text,
      department: _departmentController.text,
      className: _classNameController.text,
      level: _selectedLevel,
      goal: _selectedGoal,
      subjects: _subjects,
      availabilities: _selectedSlots.toList(growable: false),
    );

    if (success && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã lưu hồ sơ học tập.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeVm = context.watch<ThemeViewModel>();
    final authVm = context.read<AuthViewModel>();

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final profile = _viewModel.profile;
        _syncFieldsFromProfile(profile);

        return switch ((_viewModel.isLoading, _viewModel.error, profile)) {
          (true, _, null) => const Center(child: CircularProgressIndicator()),
          (_, final String error, null) => Center(child: Text(error)),
          (_, _, final UserProfile currentUser) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSummaryCard(context, currentUser),
                      const SizedBox(height: 12),
                      Card(
                        child: SwitchListTile(
                          title: const Text('Giao diện tối'),
                          subtitle: const Text(
                            'Lưu lựa chọn tự động trên trình duyệt',
                          ),
                          secondary: Icon(
                            themeVm.isDarkMode
                                ? Icons.dark_mode
                                : Icons.light_mode,
                          ),
                          value: themeVm.isDarkMode,
                          onChanged: themeVm.setDarkMode,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_viewModel.error != null) ...[
                        _buildErrorBanner(context, _viewModel.error!),
                        const SizedBox(height: 12),
                      ],
                      _buildProfileFields(),
                      if (currentUser.isStudent) ...[
                        const SizedBox(height: 20),
                        _buildSubjectsSection(context),
                        const SizedBox(height: 20),
                        _buildAvailabilityGrid(context),
                      ],
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _viewModel.isLoading ? null : _save,
                        icon: _viewModel.isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: const Text('Lưu hồ sơ'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: authVm.logout,
                        icon: const Icon(Icons.logout),
                        label: const Text('Đăng xuất'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _ => const SizedBox.shrink(),
        };
      },
    );
  }

  Widget _buildSummaryCard(BuildContext context, UserProfile user) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: colorScheme.primaryContainer,
              child: Icon(
                user.isManager ? Icons.admin_panel_settings : Icons.person,
                color: colorScheme.onPrimaryContainer,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    user.email,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Vai trò: ${user.role} • Điểm uy tín: ${user.reputationScore}/100',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context, String message) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          message,
          style: TextStyle(color: colorScheme.onErrorContainer),
        ),
      ),
    );
  }

  Widget _buildProfileFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _fullNameController,
          decoration: const InputDecoration(labelText: 'Họ và tên'),
          validator: (value) =>
              Validators.requiredField(value, fieldName: 'họ và tên'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _departmentController,
                decoration: const InputDecoration(labelText: 'Khoa'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _classNameController,
                decoration: const InputDecoration(labelText: 'Lớp'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _selectedLevel,
                decoration: const InputDecoration(labelText: 'Trình độ'),
                items: _levelLabels.entries
                    .map(
                      (entry) => DropdownMenuItem<String>(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _selectedLevel = value);
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _selectedGoal,
                decoration: const InputDecoration(labelText: 'Mục tiêu'),
                items: _goalLabels.entries
                    .map(
                      (entry) => DropdownMenuItem<String>(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _selectedGoal = value);
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSubjectsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Môn đang học', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _subjectController,
                decoration: const InputDecoration(
                  labelText: 'Thêm môn học',
                  hintText: 'Ví dụ: Lập trình Flutter',
                ),
                onSubmitted: (_) => _addSubject(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: _addSubject,
              child: const Text('Thêm'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_subjects.isEmpty)
          Text(
            'Chưa có môn học nào.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: _subjects
                .map(
                  (subject) => Chip(
                    label: Text(subject),
                    onDeleted: () {
                      setState(() {
                        _subjects.remove(subject);
                      });
                    },
                  ),
                )
                .toList(growable: false),
          ),
      ],
    );
  }

  Widget _buildAvailabilityGrid(BuildContext context) {
    final days = _dayLabels.entries.toList(growable: false);
    const slots = AppConstants.studySlots;
    final cells = <(int, String)>[
      for (final slot in slots)
        for (final day in days) (day.key, slot),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Giờ rảnh theo tuần (5 ca/ngày)',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Row(
          children: days
              .map(
                (day) => Expanded(
                  child: Center(
                    child: Text(
                      day.value,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                ),
              )
              .toList(growable: false),
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cells.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1.6,
          ),
          itemBuilder: (context, index) {
            final (day, slot) = cells[index];
            final selected = _selectedSlots.contains(
              AvailabilitySlot(dayOfWeek: day, slot: slot),
            );
            final shortSlot = slot.split('-').first;
            return FilterChip(
              selected: selected,
              showCheckmark: false,
              label: Text(shortSlot, style: const TextStyle(fontSize: 11)),
              padding: EdgeInsets.zero,
              onSelected: (_) => _toggleSlot(day, slot),
            );
          },
        ),
      ],
    );
  }
}
