import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/viewmodels/auth_viewmodel.dart';
import '../data/models/student_match.dart';
import '../viewmodels/matching_viewmodel.dart';
import 'widgets/student_match_card.dart';

/// Màn hình "Tìm bạn": danh sách bạn học xếp theo điểm phù hợp giảm dần.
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
  MatchingViewModel? _viewModel;
  String? _userId;
  Object? _lastTrigger;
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

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _loadStarted = true);
      viewModel.loadMatches(userId);
    });
  }

  void _reload() {
    final userId = _userId;
    if (userId != null) {
      _viewModel?.loadMatches(userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = _viewModel;

    if (viewModel == null) {
      return const Center(child: Text('Tìm bạn học phù hợp'));
    }
    if (_userId == null) {
      return const Center(child: Text('Bạn cần đăng nhập để tìm bạn học.'));
    }
    if (!_loadStarted) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return switch ((viewModel.isLoading, viewModel.error)) {
          (true, _) => const Center(child: CircularProgressIndicator()),
          (false, final String message) => _ErrorView(
            message: message,
            onRetry: _reload,
          ),
          (false, null) => _MatchList(matches: viewModel.matches),
        };
      },
    );
  }
}

class _MatchList extends StatelessWidget {
  const _MatchList({required this.matches});

  final List<StudentMatch> matches;

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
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
            padding: const EdgeInsets.all(12),
            itemCount: matches.length,
            separatorBuilder: (_, _) => const SizedBox(height: 4),
            itemBuilder: (context, index) {
              return StudentMatchCard(match: matches[index]);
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
