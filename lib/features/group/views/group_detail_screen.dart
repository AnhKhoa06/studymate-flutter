import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/viewmodels/auth_viewmodel.dart';
import '../../matching/data/models/student_match.dart';
import '../../matching/viewmodels/matching_viewmodel.dart';
import '../../matching/views/select_student_screen.dart';
import '../data/models/study_group.dart';
import '../viewmodels/group_viewmodel.dart';
import 'group_notes_screen.dart';

/// Màn hình chi tiết nhóm học: thành viên, giờ rảnh chung và thao tác theo vai trò.
class GroupDetailScreen extends StatefulWidget {
  const GroupDetailScreen({
    super.key,
    required this.groupId,
    this.inviteCandidatesOverride,
  });

  final String groupId;
  final List<StudentMatch>? inviteCandidatesOverride;

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  static const Map<int, String> _dayLabels = {
    2: 'Thứ 2',
    3: 'Thứ 3',
    4: 'Thứ 4',
    5: 'Thứ 5',
    6: 'Thứ 6',
    7: 'Thứ 7',
    8: 'Chủ nhật',
    1: 'Chủ nhật',
  };

  String? _loadedKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = context.read<AuthViewModel>().currentUser?.id;
    final groupVm = _maybeReadGroupVm(context);
    final key = userId == null ? null : '${widget.groupId}::$userId';
    if (userId != null && groupVm != null && _loadedKey != key) {
      _loadedKey = key;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          groupVm.loadGroupDetail(widget.groupId, requesterId: userId);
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

  MatchingViewModel? _maybeReadMatchingVm(BuildContext context) {
    try {
      return Provider.of<MatchingViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _inviteMember(
    GroupViewModel groupVm,
    StudyGroup group,
    String actorUserId,
  ) async {
    List<StudentMatch> rawCandidates =
        widget.inviteCandidatesOverride ?? const [];
    if (widget.inviteCandidatesOverride == null) {
      final matchingVm = _maybeReadMatchingVm(context);
      if (matchingVm != null) {
        if (matchingVm.matches.isEmpty && !matchingVm.isLoading) {
          await matchingVm.loadMatches(actorUserId);
        }
        rawCandidates = matchingVm.matches;
      }
    }

    if (!mounted) return;

    final candidates = rawCandidates
        .where((student) {
          final existing = group.findMember(student.id);
          return existing == null || existing.isRejected;
        })
        .toList(growable: false);

    final selected = await Navigator.of(context).push<StudentMatch>(
      MaterialPageRoute(
        builder: (_) => SelectStudentScreen(
          candidates: candidates,
          title: 'Mời thành viên vào nhóm',
        ),
      ),
    );

    if (selected == null || !mounted) return;

    final ok = await groupVm.inviteMember(
      groupId: group.id,
      actorUserId: actorUserId,
      targetUserId: selected.id,
    );
    if (!mounted) return;

    final message = ok
        ? 'Đã gửi lời mời đến ${selected.fullName}.'
        : (groupVm.error ?? 'Không thể gửi lời mời.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmRemoveMember(
    GroupViewModel groupVm,
    StudyGroup group,
    String actorUserId,
    GroupMember member,
  ) async {
    final displayName = member.fullName ?? member.userId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa thành viên'),
        content: Text('Bạn có chắc muốn xóa $displayName khỏi nhóm?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final ok = await groupVm.removeMember(
      groupId: group.id,
      actorUserId: actorUserId,
      targetUserId: member.userId,
    );
    if (!mounted) return;

    final message = ok
        ? 'Đã xóa $displayName khỏi nhóm.'
        : (groupVm.error ?? 'Không thể xóa thành viên.');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmLeaveGroup(
    GroupViewModel groupVm,
    StudyGroup group,
    String userId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rời nhóm'),
        content: Text('Bạn có chắc muốn rời khỏi nhóm "${group.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Rời nhóm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final ok = await groupVm.leaveGroup(groupId: group.id, userId: userId);
    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop();
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(groupVm.error ?? 'Không thể rời nhóm.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().currentUser;
    final groupVm = _maybeReadGroupVm(context);

    if (user == null || groupVm == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết nhóm')),
        body: const Center(child: Text('Không thể tải thông tin nhóm.')),
      );
    }

    return ListenableBuilder(
      listenable: groupVm,
      builder: (context, _) {
        final selected = groupVm.selectedGroup?.id == widget.groupId
            ? groupVm.selectedGroup
            : null;
        final isLeader = selected?.isLeader(user.id) ?? false;

        return Scaffold(
          appBar: AppBar(
            title: Text(selected?.name ?? 'Chi tiết nhóm'),
            actions: [
              if (selected != null && selected.isAcceptedMember(user.id))
                IconButton(
                  tooltip: 'Ghi chú buổi học',
                  onPressed: () {
                    Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => GroupNotesScreen(
                          groupId: selected.id,
                          groupName: selected.name,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.note_alt_outlined),
                ),
            ],
          ),
          body: switch ((groupVm.isDetailLoading, groupVm.error, selected)) {
            (true, _, null) => const Center(child: CircularProgressIndicator()),
            (false, final String errorMessage, null) => _GroupDetailErrorView(
              message: errorMessage,
              onRetry: () =>
                  groupVm.loadGroupDetail(widget.groupId, requesterId: user.id),
            ),
            (_, _, null) => const Center(
              child: Text('Không tìm thấy thông tin nhóm.'),
            ),
            (_, _, final StudyGroup group) => RefreshIndicator(
              onRefresh: () =>
                  groupVm.loadGroupDetail(widget.groupId, requesterId: user.id),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _GroupOverviewCard(
                    group: group,
                    isLeader: isLeader,
                    isSubmitting: groupVm.isSubmitting,
                    onInvite: isLeader
                        ? () => _inviteMember(groupVm, group, user.id)
                        : null,
                    onLeave: !isLeader && group.isAcceptedMember(user.id)
                        ? () => _confirmLeaveGroup(groupVm, group, user.id)
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Thành viên (${group.members.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  ...group.members.map(
                    (member) => _MemberTile(
                      member: member,
                      canRemove:
                          isLeader &&
                          member.userId != group.leaderId &&
                          !member.isRejected &&
                          !groupVm.isSubmitting,
                      onRemove: () =>
                          _confirmRemoveMember(groupVm, group, user.id, member),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Giờ rảnh chung của nhóm',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  _CommonAvailabilityCard(
                    availabilitiesByDay: groupVm.commonAvailabilitiesByDay,
                    dayLabels: _dayLabels,
                  ),
                ],
              ),
            ),
          },
        );
      },
    );
  }
}

class _GroupOverviewCard extends StatelessWidget {
  const _GroupOverviewCard({
    required this.group,
    required this.isLeader,
    required this.isSubmitting,
    this.onInvite,
    this.onLeave,
  });

  final StudyGroup group;
  final bool isLeader;
  final bool isSubmitting;
  final VoidCallback? onInvite;
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    group.name,
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Chip(label: Text(isLeader ? 'Trưởng nhóm' : 'Thành viên')),
              ],
            ),
            if (group.subject.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Môn học: ${group.subject}', style: textTheme.bodyMedium),
            ],
            const SizedBox(height: 6),
            Text(
              'Số thành viên đã tham gia: ${group.acceptedMembers.length}',
              style: textTheme.bodySmall,
            ),
            if (onInvite != null || onLeave != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onInvite != null)
                    FilledButton.icon(
                      onPressed: isSubmitting ? null : onInvite,
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('Mời thành viên'),
                    ),
                  if (onLeave != null)
                    OutlinedButton.icon(
                      onPressed: isSubmitting ? null : onLeave,
                      icon: const Icon(Icons.exit_to_app),
                      label: const Text('Rời nhóm'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.canRemove,
    required this.onRemove,
  });

  final GroupMember member;
  final bool canRemove;
  final VoidCallback onRemove;

  String _statusLabel(String status) {
    return switch (status) {
      GroupMemberStatus.accepted => 'Đã tham gia',
      GroupMemberStatus.pending => 'Đang chờ',
      GroupMemberStatus.rejected => 'Đã từ chối',
      _ => status,
    };
  }

  @override
  Widget build(BuildContext context) {
    final displayName = member.fullName ?? member.userId;
    final subtitleParts = <String>[
      member.isLeader ? 'Trưởng nhóm' : 'Thành viên',
      _statusLabel(member.status),
      if (member.email != null && member.email!.isNotEmpty) member.email!,
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          child: Icon(member.isLeader ? Icons.star : Icons.person),
        ),
        title: Text(displayName),
        subtitle: Text(subtitleParts.join(' · ')),
        trailing: canRemove
            ? IconButton(
                tooltip: 'Xóa thành viên',
                onPressed: onRemove,
                icon: const Icon(Icons.person_remove_outlined),
              )
            : null,
      ),
    );
  }
}

class _CommonAvailabilityCard extends StatelessWidget {
  const _CommonAvailabilityCard({
    required this.availabilitiesByDay,
    required this.dayLabels,
  });

  final Map<int, List<String>> availabilitiesByDay;
  final Map<int, String> dayLabels;

  @override
  Widget build(BuildContext context) {
    if (availabilitiesByDay.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Chưa có khung giờ rảnh chung giữa các thành viên.'),
        ),
      );
    }

    final sortedDays = availabilitiesByDay.keys.toList()..sort();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: sortedDays
              .map((day) {
                final slots = availabilitiesByDay[day] ?? const [];
                final dayName = dayLabels[day] ?? 'Ngày $day';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dayName,
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: slots
                            .map((slot) => Chip(label: Text(slot)))
                            .toList(growable: false),
                      ),
                    ],
                  ),
                );
              })
              .toList(growable: false),
        ),
      ),
    );
  }
}

class _GroupDetailErrorView extends StatelessWidget {
  const _GroupDetailErrorView({required this.message, required this.onRetry});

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
