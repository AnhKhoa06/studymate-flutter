import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studymate/features/auth/data/auth_repository.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/auth/viewmodels/auth_viewmodel.dart';
import 'package:studymate/features/matching/data/matching_repository.dart';
import 'package:studymate/features/matching/data/models/student_match.dart';
import 'package:studymate/features/matching/viewmodels/matching_viewmodel.dart';
import 'package:studymate/features/matching/views/matching_screen.dart';
import 'package:studymate/features/matching/views/widgets/student_match_card.dart';

UserProfile buildProfile(
  String id, {
  String fullName = 'Người dùng',
  String level = 'MEDIUM',
  String goal = 'EXAM_PREP',
  List<String> subjects = const ['Flutter'],
}) {
  return UserProfile(
    id: id,
    email: '$id@studymate.edu.vn',
    fullName: fullName,
    role: 'STUDENT',
    department: 'Công nghệ thông tin',
    className: 'CNTT-K20A',
    level: level,
    goal: goal,
    reputationScore: 100,
    subjects: subjects,
    availabilities: const [],
  );
}

class FakeMatchingRepository extends MatchingRepository {
  FakeMatchingRepository({this.candidates = const [], this.error, this.gate});

  List<MatchCandidate> candidates;
  Object? error;
  Completer<void>? gate;
  int loadCount = 0;
  String? lastUserId;

  @override
  Future<UserProfile> getStudentProfile(String userId) async {
    loadCount++;
    lastUserId = userId;
    await gate?.future;
    final failure = error;
    if (failure != null) throw failure;
    return buildProfile(userId, fullName: 'Tôi');
  }

  @override
  Future<List<MatchCandidate>> getCandidates(String currentUserId) async {
    return candidates;
  }
}

class FakeAuthRepository implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MatchCandidate candidate(UserProfile profile) {
  return MatchCandidate(profile: profile, emailRevealed: false);
}

void main() {
  final friendA = buildProfile('u_a', fullName: 'Bạn An');
  final friendB = buildProfile(
    'u_b',
    fullName: 'Bạn Bình',
    level: 'ADVANCED',
    goal: 'DEEP_DIVE',
    subjects: const ['Mạng máy tính'],
  );

  late FakeMatchingRepository repository;
  late MatchingViewModel viewModel;

  setUp(() {
    repository = FakeMatchingRepository(
      candidates: [candidate(friendB), candidate(friendA)],
    );
    viewModel = MatchingViewModel(matchingRepository: repository);
  });

  tearDown(() {
    viewModel.dispose();
  });

  Future<void> pumpScreen(WidgetTester tester) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MatchingScreen(viewModel: viewModel, currentUserId: 'u_me'),
        ),
      ),
    );
  }

  group('MatchingScreen', () {
    testWidgets('đang tải thì hiện vòng xoay, xong thì hiện danh sách', (
      tester,
    ) async {
      repository.gate = Completer<void>();
      await pumpScreen(tester);
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(StudentMatchCard), findsNothing);

      repository.gate!.complete();
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(StudentMatchCard), findsNWidgets(2));
    });

    testWidgets('danh sách xếp theo điểm giảm dần và hiện điểm', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.pumpAndSettle();

      expect(find.text('70'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);

      final topOfA = tester.getTopLeft(find.text('Bạn An')).dy;
      final topOfB = tester.getTopLeft(find.text('Bạn Bình')).dy;
      expect(topOfA, lessThan(topOfB));
    });

    testWidgets('thẻ hiện lớp, trình độ, mục tiêu và môn học', (tester) async {
      await pumpScreen(tester);
      await tester.pumpAndSettle();

      expect(find.textContaining('CNTT-K20A'), findsNWidgets(2));
      expect(
        find.text('Trình độ: Nâng cao · Mục tiêu: Nâng cao kiến thức'),
        findsOneWidget,
      );
      expect(find.text('Môn: Mạng máy tính'), findsOneWidget);
    });

    testWidgets('không có bạn học thì hiện thông báo rỗng', (tester) async {
      repository.candidates = [];
      await pumpScreen(tester);
      await tester.pumpAndSettle();

      expect(find.textContaining('Chưa có bạn học phù hợp'), findsOneWidget);
      expect(find.byType(StudentMatchCard), findsNothing);
    });

    testWidgets('lỗi thì hiện thông báo và nút Thử lại tải được lại', (
      tester,
    ) async {
      repository.error = const MatchingException('Lỗi thử nghiệm');
      await pumpScreen(tester);
      await tester.pumpAndSettle();

      expect(find.text('Lỗi thử nghiệm'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
      expect(find.byType(StudentMatchCard), findsNothing);

      repository.error = null;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();

      expect(find.text('Lỗi thử nghiệm'), findsNothing);
      expect(find.byType(StudentMatchCard), findsNWidgets(2));
      expect(repository.loadCount, 2);
    });

    testWidgets('lọc ở ViewModel thì giao diện cập nhật ngay', (tester) async {
      await pumpScreen(tester);
      await tester.pumpAndSettle();

      viewModel.setSearchQuery('Bình');
      await tester.pump();

      expect(find.text('Bạn Bình'), findsOneWidget);
      expect(find.text('Bạn An'), findsNothing);
    });

    testWidgets('chưa được cấp ViewModel thì hiện nội dung dự phòng', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: MatchingScreen())),
      );

      expect(find.text('Tìm bạn học phù hợp'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('chưa có phiên đăng nhập thì nhắc đăng nhập, không tải', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: MatchingScreen(viewModel: viewModel)),
        ),
      );
      await tester.pump();

      expect(find.textContaining('đăng nhập'), findsOneWidget);
      expect(repository.loadCount, 0);
    });

    testWidgets('lấy người dùng từ AuthViewModel và tải lại khi hồ sơ đổi', (
      tester,
    ) async {
      final authVm = AuthViewModel(authRepository: FakeAuthRepository());
      authVm.setCurrentUser(buildProfile('u_me'));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
            ChangeNotifierProvider<MatchingViewModel>.value(value: viewModel),
          ],
          child: const MaterialApp(home: Scaffold(body: MatchingScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.lastUserId, 'u_me');
      expect(repository.loadCount, 1);
      expect(find.byType(StudentMatchCard), findsNWidgets(2));

      authVm.setCurrentUser(buildProfile('u_me', level: 'ADVANCED'));
      await tester.pumpAndSettle();

      expect(repository.loadCount, 2);
    });

    group('tìm kiếm và lọc', () {
      Finder chip(String subject) => find.widgetWithText(FilterChip, subject);

      TextField searchField(WidgetTester tester) {
        return tester.widget<TextField>(find.byType(TextField));
      }

      Future<void> pumpLoaded(WidgetTester tester) async {
        await pumpScreen(tester);
        await tester.pumpAndSettle();
      }

      testWidgets('có ô tìm kiếm và chip theo từng môn sau khi tải', (
        tester,
      ) async {
        await pumpLoaded(tester);

        expect(find.byType(TextField), findsOneWidget);
        expect(chip('Flutter'), findsOneWidget);
        expect(chip('Mạng máy tính'), findsOneWidget);
      });

      testWidgets('gõ từ khóa lọc ngay danh sách, bấm X thì xóa và focus lại', (
        tester,
      ) async {
        await pumpLoaded(tester);

        await tester.enterText(find.byType(TextField), 'Bình');
        await tester.pump();
        expect(find.text('Bạn Bình'), findsOneWidget);
        expect(find.text('Bạn An'), findsNothing);

        await tester.tap(find.byIcon(Icons.clear));
        await tester.pump();

        expect(searchField(tester).controller!.text, isEmpty);
        expect(searchField(tester).focusNode!.hasFocus, isTrue);
        expect(find.byType(StudentMatchCard), findsNWidgets(2));
        // Hết chữ thì nút X biến mất.
        expect(find.byIcon(Icons.clear), findsNothing);
      });

      testWidgets('gõ không dấu và không viết hoa vẫn tìm được', (
        tester,
      ) async {
        await pumpLoaded(tester);

        await tester.enterText(find.byType(TextField), 'BINH');
        await tester.pump();

        expect(find.text('Bạn Bình'), findsOneWidget);
        expect(find.text('Bạn An'), findsNothing);
      });

      testWidgets('chọn chip môn thì lọc, bấm lại thì bỏ lọc', (tester) async {
        await pumpLoaded(tester);

        await tester.tap(chip('Mạng máy tính'));
        await tester.pump();

        expect(find.text('Bạn Bình'), findsOneWidget);
        expect(find.text('Bạn An'), findsNothing);
        expect(
          tester.widget<FilterChip>(chip('Mạng máy tính')).selected,
          isTrue,
        );

        await tester.tap(chip('Mạng máy tính'));
        await tester.pump();

        expect(find.byType(StudentMatchCard), findsNWidgets(2));
        expect(
          tester.widget<FilterChip>(chip('Mạng máy tính')).selected,
          isFalse,
        );
      });

      testWidgets('không có kết quả thì hiện thông báo và nút Xóa bộ lọc', (
        tester,
      ) async {
        await pumpLoaded(tester);

        await tester.enterText(find.byType(TextField), 'zzz');
        await tester.pump();

        expect(
          find.text('Không tìm thấy bạn học phù hợp với bộ lọc.'),
          findsOneWidget,
        );
        expect(find.byType(StudentMatchCard), findsNothing);

        await tester.tap(find.text('Xóa bộ lọc'));
        await tester.pump();

        expect(searchField(tester).controller!.text, isEmpty);
        expect(find.byType(StudentMatchCard), findsNWidgets(2));
      });

      testWidgets('Xóa bộ lọc cũng bỏ chọn chip môn', (tester) async {
        await pumpLoaded(tester);

        await tester.tap(chip('Flutter'));
        await tester.pump();
        await tester.enterText(find.byType(TextField), 'zzz');
        await tester.pump();

        await tester.tap(find.text('Xóa bộ lọc'));
        await tester.pump();

        expect(tester.widget<FilterChip>(chip('Flutter')).selected, isFalse);
        expect(find.byType(StudentMatchCard), findsNWidgets(2));
      });

      testWidgets('bấm Tìm trên bàn phím thì ô tìm kiếm bỏ focus', (
        tester,
      ) async {
        await pumpLoaded(tester);

        await tester.tap(find.byType(TextField));
        await tester.pump();
        expect(searchField(tester).focusNode!.hasFocus, isTrue);

        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();

        expect(searchField(tester).focusNode!.hasFocus, isFalse);
      });

      testWidgets('đổi sang người dùng khác thì xóa bộ lọc của người trước', (
        tester,
      ) async {
        final authVm = AuthViewModel(authRepository: FakeAuthRepository());
        authVm.setCurrentUser(buildProfile('u_me'));
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
              ChangeNotifierProvider<MatchingViewModel>.value(value: viewModel),
            ],
            child: const MaterialApp(home: Scaffold(body: MatchingScreen())),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'Bình');
        await tester.pump();
        expect(find.byType(StudentMatchCard), findsNWidgets(1));

        authVm.setCurrentUser(buildProfile('u_other'));
        await tester.pumpAndSettle();

        expect(repository.lastUserId, 'u_other');
        expect(searchField(tester).controller!.text, isEmpty);
        expect(viewModel.searchQuery, isEmpty);
        expect(find.byType(StudentMatchCard), findsNWidgets(2));
      });

      testWidgets('sửa hồ sơ của chính mình thì giữ nguyên bộ lọc', (
        tester,
      ) async {
        final authVm = AuthViewModel(authRepository: FakeAuthRepository());
        authVm.setCurrentUser(buildProfile('u_me'));
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
              ChangeNotifierProvider<MatchingViewModel>.value(value: viewModel),
            ],
            child: const MaterialApp(home: Scaffold(body: MatchingScreen())),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'Bình');
        await tester.pump();

        authVm.setCurrentUser(buildProfile('u_me', level: 'ADVANCED'));
        await tester.pumpAndSettle();

        expect(repository.loadCount, 2);
        expect(searchField(tester).controller!.text, 'Bình');
        expect(find.byType(StudentMatchCard), findsNWidgets(1));
        expect(find.text('Bạn Bình'), findsOneWidget);
      });
    });
  });

  group('StudentMatchCard', () {
    StudentMatch buildMatch({String? email}) {
      return StudentMatch(
        id: 'u_x',
        fullName: 'Lê Anh Khoa',
        department: 'Công nghệ thông tin',
        className: 'CNTT-K20A',
        level: 'BASIC',
        goal: 'EXAM_PREP',
        subjects: const [],
        availabilities: const [],
        totalScore: 55,
        criterionScores: const [],
        email: email,
      );
    }

    testWidgets('hiện chữ cái đầu, điểm và nhắc chưa có môn học', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: StudentMatchCard(match: buildMatch())),
        ),
      );

      expect(find.text('LK'), findsOneWidget);
      expect(find.text('55'), findsOneWidget);
      expect(find.text('Môn: Chưa có môn học'), findsOneWidget);
    });

    testWidgets('không hiện email dù dữ liệu có email', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentMatchCard(match: buildMatch(email: 'x@studymate.vn')),
          ),
        ),
      );

      expect(find.textContaining('x@studymate.vn'), findsNothing);
    });

    testWidgets('bấm vào thẻ thì gọi onTap', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentMatchCard(match: buildMatch(), onTap: () => tapped++),
          ),
        ),
      );

      await tester.tap(find.byType(StudentMatchCard));
      expect(tapped, 1);
    });
  });
}
