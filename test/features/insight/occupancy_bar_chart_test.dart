import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/features/insight/data/insight_repository.dart';
import 'package:studymate/features/insight/views/widgets/occupancy_bar_chart.dart';

void main() {
  group('OccupancyBarChart', () {
    testWidgets('vẽ đúng tỷ lệ chiều rộng cột theo phần trăm (0%, 40%, 100%)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: OccupancyBarChart(
                occupancies: [
                  RoomOccupancy(
                    roomId: 'r1',
                    roomName: 'B101',
                    occupiedSlots: 4,
                    totalSlots: 10,
                  ),
                  RoomOccupancy(
                    roomId: 'r2',
                    roomName: 'C201',
                    occupiedSlots: 10,
                    totalSlots: 10,
                  ),
                  RoomOccupancy(
                    roomId: 'r3',
                    roomName: 'D301',
                    occupiedSlots: 0,
                    totalSlots: 10,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final track1 = tester.getSize(
        find.byKey(const ValueKey('occupancy-track-r1')),
      );
      final bar1 = tester.getSize(
        find.byKey(const ValueKey('occupancy-bar-r1')),
      );
      final track2 = tester.getSize(
        find.byKey(const ValueKey('occupancy-track-r2')),
      );
      final bar2 = tester.getSize(
        find.byKey(const ValueKey('occupancy-bar-r2')),
      );
      final bar3 = tester.getSize(
        find.byKey(const ValueKey('occupancy-bar-r3')),
      );

      expect(track1.width, greaterThan(0));
      expect(bar1.width / track1.width, closeTo(0.4, 1e-6));
      expect(bar2.width / track2.width, closeTo(1.0, 1e-6));
      expect(bar3.width, 0);
      expect(find.text('40.0%'), findsOneWidget);
      expect(find.text('100.0%'), findsOneWidget);
      expect(find.text('0.0%'), findsOneWidget);
    });

    testWidgets(
      'kẹp tỷ lệ vượt 100% không tràn khung và xử lý danh sách rỗng',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: OccupancyBarChart(
                occupancies: [
                  RoomOccupancy(
                    roomId: 'over',
                    roomName: 'A101',
                    occupiedSlots: 15,
                    totalSlots: 10,
                  ),
                ],
              ),
            ),
          ),
        );

        final track = tester.getSize(
          find.byKey(const ValueKey('occupancy-track-over')),
        );
        final bar = tester.getSize(
          find.byKey(const ValueKey('occupancy-bar-over')),
        );
        expect(bar.width, closeTo(track.width, 1e-6));
        expect(find.text('100.0%'), findsOneWidget);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: OccupancyBarChart(occupancies: [])),
          ),
        );
        expect(
          find.text('Chưa có phòng đang hoạt động để thống kê.'),
          findsOneWidget,
        );
      },
    );
  });

  group('PeakSlotBarChart', () {
    testWidgets('vẽ đúng chiều cao cột theo lượt đặt và gắn nhãn ca cao điểm', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: PeakSlotBarChart(
                maxBarHeight: 120,
                slotDemands: [
                  SlotDemand(slot: '09:00-11:00', bookingCount: 4),
                  SlotDemand(slot: '13:00-15:00', bookingCount: 2),
                  SlotDemand(slot: '07:00-09:00', bookingCount: 0),
                  SlotDemand(slot: '15:00-17:00', bookingCount: 0),
                  SlotDemand(slot: '18:00-20:00', bookingCount: 0),
                ],
              ),
            ),
          ),
        ),
      );

      expect(
        tester
            .getSize(find.byKey(const ValueKey('slot-bar-09:00-11:00')))
            .height,
        closeTo(120, 1e-6),
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('slot-bar-13:00-15:00')))
            .height,
        closeTo(60, 1e-6),
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('slot-bar-07:00-09:00')))
            .height,
        0,
      );
      expect(find.text('Ca cao điểm'), findsOneWidget);
    });

    testWidgets(
      'tất cả ca 0 lượt thì chiều cao cột bằng 0 và không có cao điểm',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PeakSlotBarChart(
                slotDemands: [
                  for (final slot in AppConstants.studySlots)
                    SlotDemand(slot: slot, bookingCount: 0),
                ],
              ),
            ),
          ),
        );

        for (final slot in AppConstants.studySlots) {
          expect(
            tester.getSize(find.byKey(ValueKey('slot-bar-$slot'))).height,
            0,
          );
        }
        expect(find.text('Ca cao điểm'), findsNothing);
        expect(
          find.text('Chưa có lượt đặt nào trong khoảng ngày này.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('đánh dấu đủ các ca đồng hạng cao điểm', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PeakSlotBarChart(
                maxBarHeight: 100,
                slotDemands: [
                  SlotDemand(slot: '07:00-09:00', bookingCount: 3),
                  SlotDemand(slot: '13:00-15:00', bookingCount: 3),
                  SlotDemand(slot: '09:00-11:00', bookingCount: 1),
                ],
              ),
            ),
          ),
        ),
      );

      expect(
        tester
            .getSize(find.byKey(const ValueKey('slot-bar-07:00-09:00')))
            .height,
        closeTo(100, 1e-6),
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('slot-bar-13:00-15:00')))
            .height,
        closeTo(100, 1e-6),
      );
      expect(find.text('Ca cao điểm'), findsNWidgets(2));
    });
  });

  testWidgets('hai biểu đồ không overflow trên màn hình hẹp 320px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: const [
              OccupancyBarChart(
                occupancies: [
                  RoomOccupancy(
                    roomId: 'r1',
                    roomName:
                        'Phòng học nhóm có tên rất dài để kiểm tra xuống dòng',
                    occupiedSlots: 8,
                    totalSlots: 10,
                  ),
                ],
              ),
              SizedBox(height: 16),
              PeakSlotBarChart(
                slotDemands: [
                  SlotDemand(slot: '09:00-11:00', bookingCount: 12),
                  SlotDemand(slot: '13:00-15:00', bookingCount: 8),
                  SlotDemand(slot: '07:00-09:00', bookingCount: 5),
                  SlotDemand(slot: '15:00-17:00', bookingCount: 3),
                  SlotDemand(slot: '18:00-20:00', bookingCount: 0),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
