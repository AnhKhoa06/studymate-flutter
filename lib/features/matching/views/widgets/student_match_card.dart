import 'package:flutter/material.dart';

import '../../data/models/student_match.dart';

/// Thẻ hiển thị một bạn học cùng điểm phù hợp (match score).
/// Không hiển thị email: email chỉ xem được ở màn hình chi tiết khi đã cùng nhóm.
class StudentMatchCard extends StatelessWidget {
  const StudentMatchCard({super.key, required this.match, this.onTap});

  final StudentMatch match;
  final VoidCallback? onTap;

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

  String get _initials {
    final words = match.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) return _firstLetter(words.first);
    return '${_firstLetter(words.first)}${_firstLetter(words.last)}';
  }

  String _firstLetter(String word) {
    return String.fromCharCode(word.runes.first).toUpperCase();
  }

  String get _classLine {
    return [
      match.className,
      match.department,
    ].where((text) => text.trim().isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final level = _levelLabels[match.level] ?? match.level;
    final goal = _goalLabels[match.goal] ?? match.goal;
    final subjects = match.subjects.isEmpty
        ? 'Chưa có môn học'
        : match.subjects.join(', ');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: colorScheme.primaryContainer,
                foregroundColor: colorScheme.onPrimaryContainer,
                child: Text(_initials),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      match.fullName,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (_classLine.isNotEmpty)
                      Text(
                        _classLine,
                        style: textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 6),
                    Text(
                      'Trình độ: $level · Mục tiêu: $goal',
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Môn: $subjects',
                      style: textTheme.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _ScoreBadge(score: match.totalScore),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = switch (score) {
      >= 70 => colorScheme.primary,
      >= 40 => colorScheme.tertiary,
      _ => colorScheme.outline,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$score',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: color, fontWeight: FontWeight.bold),
          ),
          Text(
            'điểm',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
