import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/features/matching/data/models/student_match.dart';
import 'package:studymate/features/matching/views/student_detail_screen.dart';
import 'package:studymate/features/matching/views/widgets/student_match_card.dart';

StudentMatch buildMatch({String? email}) {
  return StudentMatch(
    id: 'u_x',
    fullName: 'Lê Anh Khoa',
    department: 'Công nghệ thông tin',
    className: 'CNTT-K20A',
    level: 'ADVANCED',
    goal: 'DEEP_DIVE',
    subjects: const ['Flutter', 'CSDL'],
    totalScore: 70,
    email: email,
    criterionScores: const [
      CriterionScore(name: 'Môn học chung', weight: 40, score: 100),
      CriterionScore(name: 'Giờ rảnh chung', weight: 30, score: 50),
      CriterionScore(name: 'Mục tiêu học tập', weight: 15, score: 0),
      CriterionScore(name: 'Trình độ', weight: 15, score: 100),
    ],
  );
}

void main() {
  testWidgets('hiện thông tin chung và 4 tiêu chí', (tester) async {
    // ListView chỉ dựng phần nhìn thấy, nên tăng chiều cao màn hình test
    // để cả 4 thẻ tiêu chí đều được dựng.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: StudentDetailScreen(match: buildMatch())),
    );

    expect(find.text('Lê Anh Khoa'), findsOneWidget);
    expect(find.text('Điểm phù hợp: 70/100'), findsOneWidget);
    expect(find.text('Nâng cao'), findsOneWidget);
    expect(find.text('Nâng cao kiến thức'), findsOneWidget);
    expect(find.text('Flutter, CSDL'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(4));
    expect(find.text('Môn học chung'), findsOneWidget);
    expect(find.text('40.0/40'), findsOneWidget);
    expect(find.text('15.0/15'), findsOneWidget);
  });

  testWidgets('chưa cùng nhóm thì không hiện email', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: StudentDetailScreen(match: buildMatch())),
    );
    expect(find.text('Email'), findsNothing);
  });

  testWidgets('đã được phép xem thì hiện email', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: StudentDetailScreen(match: buildMatch(email: 'a@studymate.vn')),
      ),
    );
    expect(find.text('a@studymate.vn'), findsOneWidget);
  });

  testWidgets('không có điểm thành phần thì hiện thông báo', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: StudentDetailScreen(
          match: StudentMatch(
            id: 'u',
            fullName: 'A',
            level: 'BASIC',
            goal: 'EXAM_PREP',
          ),
        ),
      ),
    );
    expect(find.text('Chưa có dữ liệu điểm thành phần.'), findsOneWidget);
    expect(find.text('Chưa có môn học'), findsOneWidget);
  });

  testWidgets('bấm thẻ mở chi tiết, nút quay lại về danh sách', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: StudentMatchCard(
              match: buildMatch(),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => StudentDetailScreen(match: buildMatch()),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(StudentMatchCard));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết bạn học'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết bạn học'), findsNothing);
    expect(find.byType(StudentMatchCard), findsOneWidget);
  });
}
