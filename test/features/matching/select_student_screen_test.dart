import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/features/matching/data/models/student_match.dart';
import 'package:studymate/features/matching/views/select_student_screen.dart';

const _an = StudentMatch(
  id: 'u_a',
  fullName: 'Bạn An',
  level: 'BASIC',
  goal: 'EXAM_PREP',
  className: 'CNTT-K20A',
  totalScore: 70,
);
const _binh = StudentMatch(
  id: 'u_b',
  fullName: 'Bạn Bình',
  level: 'BASIC',
  goal: 'EXAM_PREP',
  totalScore: 40,
);

/// Màn hình giả đóng vai nơi gọi: mở màn hình chọn rồi hiện kết quả nhận về.
class _Caller extends StatefulWidget {
  const _Caller({required this.candidates});

  final List<StudentMatch> candidates;

  @override
  State<_Caller> createState() => _CallerState();
}

class _CallerState extends State<_Caller> {
  String _result = 'chưa chọn';

  Future<void> _open() async {
    final picked = await Navigator.push<StudentMatch>(
      context,
      MaterialPageRoute(
        builder: (_) => SelectStudentScreen(candidates: widget.candidates),
      ),
    );
    if (!mounted) return;
    setState(() => _result = picked?.id ?? 'null');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Text('Kết quả: $_result'),
          TextButton(onPressed: _open, child: const Text('Mở')),
        ],
      ),
    );
  }
}

void main() {
  Future<void> openScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: _Caller(candidates: [_an, _binh])),
    );
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
  }

  FilledButton confirmButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('hiện danh sách bạn và nút Xác nhận bị khóa lúc đầu', (
    tester,
  ) async {
    await openScreen(tester);

    expect(find.text('Bạn An'), findsOneWidget);
    expect(find.text('Bạn Bình'), findsOneWidget);
    expect(confirmButton(tester).onPressed, isNull);
  });

  testWidgets('chọn một bạn rồi xác nhận thì trả đúng dữ liệu về', (
    tester,
  ) async {
    await openScreen(tester);

    await tester.tap(find.text('Bạn Bình'));
    await tester.pump();
    expect(confirmButton(tester).onPressed, isNotNull);

    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();

    expect(find.text('Kết quả: u_b'), findsOneWidget);
  });

  testWidgets('đổi lựa chọn thì chỉ trả bạn chọn sau cùng', (tester) async {
    await openScreen(tester);

    await tester.tap(find.text('Bạn An'));
    await tester.pump();
    await tester.tap(find.text('Bạn Bình'));
    await tester.pump();
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();

    expect(find.text('Kết quả: u_b'), findsOneWidget);
  });

  testWidgets('bấm quay lại thì trả về null', (tester) async {
    await openScreen(tester);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Kết quả: null'), findsOneWidget);
  });

  testWidgets('danh sách rỗng thì hiện thông báo', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SelectStudentScreen(candidates: [])),
    );

    expect(find.text('Không có bạn học nào để chọn.'), findsOneWidget);
    expect(confirmButton(tester).onPressed, isNull);
  });
}
