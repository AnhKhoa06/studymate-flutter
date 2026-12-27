import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/viewmodels/auth_viewmodel.dart';
import '../data/models/study_group.dart';
import '../viewmodels/group_viewmodel.dart';
import 'create_group_screen.dart';

/// Màn hình danh sách nhóm học đã tham gia và lời mời đang chờ.
class GroupListScreen extends StatefulWidget {
  const GroupListScreen({super.key});

  @override
  State<GroupListScreen> createState() => _GroupListScreenState();
}

class _GroupListScreenState extends State<GroupListScreen> {
  String? _loadedUserId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = context.read<AuthViewModel>().currentUser?.id;
    final groupVm = _maybeReadGroupVm(context);
    if (userId != null && groupVm != null && _loadedUserId != userId) {
      _loadedUserId = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          groupVm.loadGroups(userId);
        }
      });
    }
  }

  GroupViewModel? _maybeReadGroupVm(BuildContext context) {
    try {
      return Provider.of<GroupViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _openCreateGroup() async {
    final created = await Navigator.of(context).push<StudyGroup>(
      MaterialPageRoute(builder: (_) => const CreateGroupScreen()),
    );
    if (created != null && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Đã tạo nhóm "${created.name}".')));
    }
  }

  Future<void> _acceptInvite(
    GroupViewModel groupVm,
    StudyGroup group,
    String userId,
  ) async {
    final ok = await groupVm.acceptInvitation(
      groupId: group.id,
      userId: userId,
    );
    if (!mounted) return;
    final message = ok
        ? 'Đã tham gia nhóm "${group.name}".'
        : (groupVm.error ?? 'Không thể chấp nhận lời mời.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _declineInvite(
    GroupViewModel groupVm,
    StudyGroup group,
    String userId,
  ) async {
    final ok = await groupVm.declineInvitation(
      groupId: group.id,
      userId: userId,
    );
    if (!mounted) return;
    final message = ok
        ? 'Đã từ chối lời mời vào nhóm "${group.name}".'
        : (groupVm.error ?? 'Không thể từ chối lời mời.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().currentUser;
    final groupVm = _maybeReadGroupVm(context);

    if (user == null || groupVm == null) {
      return const Center(child: Text('Vui lòng đăng nhập để xem nhóm học.'));
    }

    return Scaffold(
      floatingActionButton: user.isStudent
          ? FloatingActionButton.extended(
              onPressed: _openCreateGroup,
              icon: const Icon(Icons.group_add),
              label: const Text('Tạo nhóm'),
            )
          : null,
      body: ListenableBuilder(
        listenable: groupVm,
        builder: (context, _) {
          final hasNoData =
              groupVm.groups.isEmpty && groupVm.pendingInvitations.isEmpty;
          return switch ((groupVm.isLoading, groupVm.error, hasNoData)) {
            (true, _, true) => const Center(child: CircularProgressIndicator()),
            (false, final String errorMessage, true) => _GroupErrorView(
              message: errorMessage,
              onRetry: () => groupVm.loadGroups(user.id),
            ),
            (_, _, true) => _GroupEmptyView(
              onRefresh: () => groupVm.loadGroups(user.id),
              onCreate: user.isStudent ? _openCreateGroup : null,
            ),
            (_, _, false) => RefreshIndicator(
              onRefresh: () => groupVm.loadGroups(user.id),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                children: [
                  if (groupVm.pendingInvitations.isNotEmpty) ...[
                    Text(
                      'Lời mời đang chờ (${groupVm.pendingInvitations.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    ...groupVm.pendingInvitations.map(
                      (invite) => _InvitationCard(
                        group: invite,
                        isSubmitting: groupVm.isSubmitting,
                        onAccept: () => _acceptInvite(groupVm, invite, user.id),
                        onDecline: () =>
                            _declineInvite(groupVm, invite, user.id),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    'Nhóm của tôi (${groupVm.groups.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (groupVm.groups.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Bạn chưa tham gia nhóm học nào.'),
                      ),
                    )
                  else
                    ...groupVm.groups.map(
                      (group) => _GroupCard(
                        group: group,
                        isLeader: group.isLeader(user.id),
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Chi tiết nhóm "${group.name}" sẽ mở ở bước tiếp theo.',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          };
        },
      ),
    );
  }
}

class _InvitationCard extends StatelessWidget {
  const _InvitationCard({
    required this.group,
    required this.isSubmitting,
    required this.onAccept,
    required this.onDecline,
  });

  final StudyGroup group;
  final bool isSubmitting;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: colorScheme.secondaryContainer.withValues(alpha: 0.35),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.mail_outline, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    group.name,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            if (group.subject.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Môn: ${group.subject}', style: textTheme.bodyMedium),
            ],
            const SizedBox(height: 4),
            Text(
              'Thành viên hiện tại: ${group.acceptedMembers.length}',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: isSubmitting ? null : onDecline,
                  child: const Text('Từ chối'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: isSubmitting ? null : onAccept,
                  child: const Text('Chấp nhận'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.group,
    required this.isLeader,
    required this.onTap,
  });

  final StudyGroup group;
  final bool isLeader;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: colorScheme.primaryContainer,
                foregroundColor: colorScheme.onPrimaryContainer,
                child: const Icon(Icons.groups),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (group.subject.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(group.subject, style: textTheme.bodyMedium),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      '${group.acceptedMembers.length} thành viên',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Chip(
                label: Text(isLeader ? 'Trưởng nhóm' : 'Thành viên'),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupErrorView extends StatelessWidget {
  const _GroupErrorView({required this.message, required this.onRetry});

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

class _GroupEmptyView extends StatelessWidget {
  const _GroupEmptyView({required this.onRefresh, this.onCreate});

  final VoidCallback onRefresh;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.groups_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            const Text(
              'Bạn chưa có nhóm học hoặc lời mời nào.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              children: [
                OutlinedButton.icon(
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Làm mới'),
                ),
                if (onCreate != null)
                  FilledButton.icon(
                    onPressed: onCreate,
                    icon: const Icon(Icons.add),
                    label: const Text('Tạo nhóm mới'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
