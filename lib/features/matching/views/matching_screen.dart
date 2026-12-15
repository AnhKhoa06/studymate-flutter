import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/viewmodels/auth_viewmodel.dart';
import '../data/models/student_match.dart';
import '../viewmodels/matching_viewmodel.dart';
import 'student_detail_screen.dart';
import 'widgets/student_match_card.dart';

/// Màn hình "Tìm bạn": danh sách bạn học xếp theo điểm phù hợp giảm dần,
/// có ô tìm kiếm và chip lọc theo môn học.
///
/// [viewModel] và [currentUserId] chỉ cần truyền khi kiểm thử. Khi chạy thật,
/// màn hình lấy `MatchingViewModel` và người dùng đăng nhập từ Provider.
class MatchingScreen extends StatefulWidget {
  const MatchingScreen({super.key, this.viewModel, this.currentUserId});

  final MatchingViewModel? viewModel;
  final String? currentUserId;

  @override
  State<MatchingScreen> createState() => _MatchingScreenState();
}

class _MatchingScreenState extends State<MatchingScreen> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();

  MatchingViewModel? _viewModel;
  String? _userId;

  // Người dùng đã tải gần nhất: đổi sang người khác thì phải xóa bộ lọc cũ.
  String? _loadedUserId;

  // Khi giá trị này đổi (đăng nhập người khác, sửa hồ sơ) thì tải lại danh sách.
  Object? _lastTrigger;

  // Chưa bắt đầu tải thì hiện vòng xoay, tránh nháy "danh sách rỗng" một khung hình.
  bool _loadStarted = false;

  T? _maybeRead<T>({bool listen = false}) {
    try {
      return Provider.of<T>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final viewModel = widget.viewModel ?? _maybeRead<MatchingViewModel>();
    final authUser = widget.currentUserId == null
        ? _maybeRead<AuthViewModel>(listen: true)?.currentUser
        : null;
    final userId = widget.currentUserId ?? authUser?.id;
    final trigger = widget.currentUserId ?? authUser;

    _viewModel = viewModel;
    _userId = userId;

    if (viewModel == null || userId == null || trigger == _lastTrigger) {
      return;
    }
    _lastTrigger = trigger;

    // Tải sau khung hình hiện tại để không gọi notifyListeners lúc đang build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // ViewModel nằm ở gốc ứng dụng nên còn giữ bộ lọc của người dùng trước.
      // Chỉ xóa khi đổi người dùng, sửa hồ sơ của chính mình thì giữ nguyên.
      if (_loadedUserId != userId) {
        _clearFilters();
      }
      _loadedUserId = userId;
      setState(() => _loadStarted = true);
      viewModel.loadMatches(userId);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _reload() {
    final userId = _userId;
    if (userId != null) {
      _viewModel?.loadMatches(userId);
    }
  }

  // Xóa cả ô nhập lẫn bộ lọc môn trong ViewModel.
  void _clearFilters() {
    _searchController.clear();
    _viewModel?.clearFilters();
  }

  // Nút X trong ô tìm kiếm: xóa chữ rồi đưa con trỏ về ô để gõ tiếp.
  void _clearSearch() {
    _searchController.clear();
    _viewModel?.setSearchQuery('');
    _searchFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = _viewModel;

    // Chưa được cấp ViewModel (chỉ xảy ra khi chạy test khung điều hướng).
    if (viewModel == null) {
      return const Center(child: Text('Tìm bạn học phù hợp'));
    }
    if (_userId == null) {
      return const Center(child: Text('Bạn cần đăng nhập để tìm bạn học.'));
    }
    if (!_loadStarted) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        // Đặt ngoài ListenableBuilder chính để ô nhập không mất chữ và
        // focus mỗi khi danh sách chuyển sang trạng thái đang tải.
        _FilterHeader(
          viewModel: viewModel,
          searchController: _searchController,
          focusNode: _searchFocusNode,
          onClearSearch: _clearSearch,
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) {
              return switch ((viewModel.isLoading, viewModel.error)) {
                (true, _) => const Center(child: CircularProgressIndicator()),
                (false, final String message) => _ErrorView(
                  message: message,
                  onRetry: _reload,
                ),
                (false, null) => _MatchList(
                  matches: viewModel.matches,
                  hasFilters:
                      viewModel.selectedSubject != null ||
                      viewModel.searchQuery.trim().isNotEmpty,
                  onClearFilters: _clearFilters,
                ),
              };
            },
          ),
        ),
      ],
    );
  }
}

/// Ô tìm kiếm và hàng chip lọc môn học phía trên danh sách.
class _FilterHeader extends StatelessWidget {
  const _FilterHeader({
    required this.viewModel,
    required this.searchController,
    required this.focusNode,
    required this.onClearSearch,
  });

  final MatchingViewModel viewModel;
  final TextEditingController searchController;
  final FocusNode focusNode;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Column(
        children: [
          TextField(
            controller: searchController,
            focusNode: focusNode,
            textInputAction: TextInputAction.search,
            // Mỗi lần gõ, ViewModel lọc lại ngay trong bộ nhớ (không truy vấn lại).
            onChanged: viewModel.setSearchQuery,
            // Bấm "Tìm" trên bàn phím thì bỏ focus để ẩn bàn phím.
            onSubmitted: (_) => focusNode.unfocus(),
            decoration: InputDecoration(
              hintText: 'Tìm theo tên, lớp hoặc môn học',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: searchController,
                builder: (context, value, _) {
                  if (value.text.isEmpty) return const SizedBox.shrink();
                  return IconButton(
                    tooltip: 'Xóa từ khóa',
                    icon: const Icon(Icons.clear),
                    onPressed: onClearSearch,
                  );
                },
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              isDense: true,
            ),
          ),
          ListenableBuilder(
            listenable: viewModel,
            builder: (context, _) {
              final subjects = viewModel.availableSubjects;
              if (subjects.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _SubjectFilterBar(
                  subjects: subjects,
                  selected: viewModel.selectedSubject,
                  onChanged: viewModel.setSubjectFilter,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Hàng chip chọn môn học. Chip nào đang chọn là trạng thái cục bộ (setState),
/// còn việc lọc thật do ViewModel đảm nhận.
class _SubjectFilterBar extends StatefulWidget {
  const _SubjectFilterBar({
    required this.subjects,
    required this.selected,
    required this.onChanged,
  });

  final List<String> subjects;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  State<_SubjectFilterBar> createState() => _SubjectFilterBarState();
}

class _SubjectFilterBarState extends State<_SubjectFilterBar> {
  String? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.selected;
  }

  @override
  void didUpdateWidget(covariant _SubjectFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Bộ lọc bị xóa từ nơi khác (nút "Xóa bộ lọc") thì bỏ chọn chip theo.
    if (oldWidget.selected != widget.selected) {
      _selected = widget.selected;
    }
  }

  void _onSelected(String subject, bool isSelected) {
    final next = isSelected ? subject : null;
    setState(() => _selected = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final subject in widget.subjects)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(subject),
                selected: _selected == subject,
                onSelected: (value) => _onSelected(subject, value),
              ),
            ),
        ],
      ),
    );
  }
}

class _MatchList extends StatelessWidget {
  const _MatchList({
    required this.matches,
    required this.hasFilters,
    required this.onClearFilters,
  });

  final List<StudentMatch> matches;
  final bool hasFilters;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: hasFilters
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Không tìm thấy bạn học phù hợp với bộ lọc.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: onClearFilters,
                      child: const Text('Xóa bộ lọc'),
                    ),
                  ],
                )
              : const Text(
                  'Chưa có bạn học phù hợp.\n'
                  'Hãy cập nhật môn học và giờ rảnh trong hồ sơ.',
                  textAlign: TextAlign.center,
                ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${matches.length} bạn học, xếp theo điểm phù hợp giảm dần',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            // Kéo danh sách thì ẩn bàn phím.
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(12),
            itemCount: matches.length,
            separatorBuilder: (_, _) => const SizedBox(height: 4),
            itemBuilder: (context, index) {
              final match = matches[index];
              return StudentMatchCard(
                match: match,
                // Truyền StudentMatch qua constructor sang màn hình chi tiết.
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StudentDetailScreen(match: match),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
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
