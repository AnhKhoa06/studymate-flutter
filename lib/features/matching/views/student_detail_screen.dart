import 'package:flutter/material.dart';

import '../data/models/student_match.dart';

/// Màn hình chi tiết một bạn học: thông tin chung và điểm từng tiêu chí.
///
/// Nhận [StudentMatch] qua constructor (không gọi Repository). Email chỉ hiện
/// khi `match.email` khác null, tức là đã cùng nhóm hoặc đã chấp nhận lời mời.
class StudentDetailScreen extends StatelessWidget {
  const StudentDetailScreen({super.key, required this.match});

  final StudentMatch match;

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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final email = match.email;
    final level = _levelLabels[match.level] ?? match.level;
    final goal = _goalLabels[match.goal] ?? match.goal;
    final classLine = [
      match.className,
      match.department,
    ].where((text) => text.trim().isNotEmpty).join(' · ');

    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết bạn học')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            match.fullName,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          if (classLine.isNotEmpty) Text(classLine),
          const SizedBox(height: 12),
          Text(
            'Điểm phù hợp: ${match.totalScore}/100',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          _InfoRow(label: 'Trình độ', value: level),
          _InfoRow(label: 'Mục tiêu', value: goal),
          _InfoRow(
            label: 'Môn học',
            value: match.subjects.isEmpty
                ? 'Chưa có môn học'
                : match.subjects.join(', '),
          ),
          if (email != null) _InfoRow(label: 'Email', value: email),
          const SizedBox(height: 16),
          Text('Phân tích điểm từng tiêu chí', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          if (match.criterionScores.isEmpty)
            const Text('Chưa có dữ liệu điểm thành phần.')
          else
            for (final criterion in match.criterionScores)
              _CriterionTile(criterion: criterion),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _CriterionTile extends StatelessWidget {
  const _CriterionTile({required this.criterion});

  final CriterionScore criterion;

  @override
  Widget build(BuildContext context) {
    final points = criterion.weightedPoints.toStringAsFixed(1);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    criterion.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Text('$points/${criterion.weight}'),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (criterion.score / 100).clamp(0.0, 1.0),
            ),
            const SizedBox(height: 4),
            Text(
              'Điểm thô: ${criterion.score.round()}/100 · '
              'Trọng số: ${criterion.weight}%',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
