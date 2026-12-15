import 'package:flutter/material.dart';

import '../../data/insight_repository.dart';

/// Biểu đồ cột ngang thể hiện tỷ lệ lấp đầy (0–100%) của từng phòng bằng Container, Row, Column.
class OccupancyBarChart extends StatelessWidget {
  const OccupancyBarChart({
    super.key,
    required this.occupancies,
    this.barHeight = 14,
  });

  final List<RoomOccupancy> occupancies;
  final double barHeight;

  @override
  Widget build(BuildContext context) {
    if (occupancies.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Chưa có phòng đang hoạt động để thống kê.'),
        ),
      );
    }

    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < occupancies.length; i++) ...[
              _RoomOccupancyBarItem(
                item: occupancies[i],
                barHeight: barHeight,
                theme: theme,
              ),
              if (i < occupancies.length - 1) const SizedBox(height: 16),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoomOccupancyBarItem extends StatelessWidget {
  const _RoomOccupancyBarItem({
    required this.item,
    required this.barHeight,
    required this.theme,
  });

  final RoomOccupancy item;
  final double barHeight;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final percent = item.occupancyPercent.clamp(0.0, 100.0);
    final ratio = percent / 100;
    final barColor = percent >= 80
        ? theme.colorScheme.error
        : percent >= 50
        ? theme.colorScheme.primary
        : theme.colorScheme.secondary;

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
              '${percent.toStringAsFixed(1)}%',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: percent > 0 ? barColor : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final trackWidth = constraints.maxWidth;
            final fillWidth = trackWidth * ratio;
            return Container(
              key: ValueKey('occupancy-track-${item.roomId}'),
              width: trackWidth,
              height: barHeight,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(barHeight / 2),
              ),
              child: Row(
                children: [
                  Container(
                    key: ValueKey('occupancy-bar-${item.roomId}'),
                    width: fillWidth,
                    height: barHeight,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(barHeight / 2),
                    ),
                  ),
                ],
              ),
            );
          },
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

/// Biểu đồ cột dọc thể hiện phân bố lượt đặt theo từng ca học bằng Container, Row, Column.
class PeakSlotBarChart extends StatelessWidget {
  const PeakSlotBarChart({
    super.key,
    required this.slotDemands,
    this.maxBarHeight = 120,
  });

  final List<SlotDemand> slotDemands;
  final double maxBarHeight;

  @override
  Widget build(BuildContext context) {
    if (slotDemands.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Chưa có dữ liệu phân bố ca học.'),
        ),
      );
    }

    final theme = Theme.of(context);
    // Sắp xếp theo thứ tự thời gian trong ngày để biểu đồ cột dễ đọc từ sáng đến tối.
    final ordered = [...slotDemands]..sort((a, b) => a.slot.compareTo(b.slot));
    var maxCount = 0;
    for (final demand in ordered) {
      if (demand.bookingCount > maxCount) {
        maxCount = demand.bookingCount;
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < ordered.length; i++) ...[
                  Expanded(
                    child: _SlotBarColumn(
                      demand: ordered[i],
                      maxCount: maxCount,
                      maxBarHeight: maxBarHeight,
                      theme: theme,
                    ),
                  ),
                  if (i < ordered.length - 1) const SizedBox(width: 6),
                ],
              ],
            ),
            const Divider(height: 24),
            if (maxCount == 0)
              Text(
                'Chưa có lượt đặt nào trong khoảng ngày này.',
                style: theme.textTheme.bodySmall,
              )
            else
              Column(
                children: [
                  for (var i = 0; i < slotDemands.length; i++) ...[
                    _SlotDemandLegendRow(
                      demand: slotDemands[i],
                      isPeak: slotDemands[i].bookingCount == maxCount,
                      theme: theme,
                    ),
                    if (i < slotDemands.length - 1) const SizedBox(height: 6),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _SlotBarColumn extends StatelessWidget {
  const _SlotBarColumn({
    required this.demand,
    required this.maxCount,
    required this.maxBarHeight,
    required this.theme,
  });

  final SlotDemand demand;
  final int maxCount;
  final double maxBarHeight;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final safeCount = demand.bookingCount < 0 ? 0 : demand.bookingCount;
    final ratio = maxCount <= 0 ? 0.0 : (safeCount / maxCount).clamp(0.0, 1.0);
    final barHeight = maxBarHeight * ratio;
    final isPeak = maxCount > 0 && safeCount == maxCount;
    final barColor = isPeak
        ? theme.colorScheme.primary
        : theme.colorScheme.primary.withValues(alpha: 0.45);
    final shortLabel = demand.slot.split('-').first;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$safeCount lượt',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: isPeak ? FontWeight.bold : FontWeight.normal,
              color: isPeak ? theme.colorScheme.primary : null,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          key: ValueKey('slot-track-${demand.slot}'),
          width: 24,
          height: maxBarHeight,
          alignment: Alignment.bottomCenter,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Container(
            key: ValueKey('slot-bar-${demand.slot}'),
            width: 24,
            height: barHeight,
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            shortLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: isPeak ? FontWeight.bold : FontWeight.normal,
              color: isPeak ? theme.colorScheme.primary : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _SlotDemandLegendRow extends StatelessWidget {
  const _SlotDemandLegendRow({
    required this.demand,
    required this.isPeak,
    required this.theme,
  });

  final SlotDemand demand;
  final bool isPeak;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: isPeak
                  ? theme.colorScheme.primary
                  : theme.colorScheme.primary.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(demand.slot, style: theme.textTheme.bodyMedium),
              if (isPeak)
                Text(
                  'Ca cao điểm',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${demand.bookingCount} lượt',
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: isPeak ? FontWeight.bold : FontWeight.normal,
            color: isPeak ? theme.colorScheme.primary : null,
          ),
        ),
      ],
    );
  }
}
