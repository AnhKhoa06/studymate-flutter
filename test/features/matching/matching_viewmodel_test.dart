import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/group/data/models/study_group.dart';
import 'package:studymate/features/matching/data/matching_repository.dart';
import 'package:studymate/features/matching/viewmodels/matching_viewmodel.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late MatchingViewModel viewModel;

  Future<void> seedUser(
    String id, {
    String role = AppConstants.roleStudent,
    String level = 'MEDIUM',
    String goal = 'EXAM_PREP',
    List<String> subjects = const [],
    List<List<Object>> slots = const [],
  }) async {
    await db.insert('users', {
      'id': id,
      'email': '$id@studymate.edu.vn',
      'password_hash': 'hash',
      'password_salt': 'salt',
      'full_name': 'Tên $id',
      'role': role,
      'department': 'Công nghệ thông tin',
      'class_name': 'CNTT-$id',
      'level': level,
      'goal': goal,
      'created_at': DateTime(2026, 12, 14).toIso8601String(),
    });
    for (final subject in subjects) {
      await db.insert('user_subjects', {
        'user_id': id,
        'subject_name': subject,
      });
    }
    for (final item in slots) {
      await db.insert('availabilities', {
        'user_id': id,
        'day_of_week': item[0],
        'slot': item[1],
      });
    }
  }

  List<String> ids() => viewModel.matches.map((m) => m.id).toList();

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    viewModel = MatchingViewModel(
      matchingRepository: MatchingRepository(database: db),
    );

    await seedUser(
      'u_me',
      subjects: ['Flutter', 'CSDL'],
      slots: [
        [2, '07:00-09:00'],
        [2, '09:00-11:00'],
      ],
    );
    await seedUser(
      'u_a',
      subjects: ['Flutter', 'CSDL'],
      slots: [
        [2, '07:00-09:00'],
        [2, '09:00-11:00'],
      ],
    );
    await seedUser(
      'u_b',
      level: 'BASIC',
      goal: 'GROUP_PROJECT',
      subjects: ['Flutter', 'Mạng'],
      slots: [
        [2, '07:00-09:00'],
      ],
    );
    await seedUser(
      'u_c',
      level: 'ADVANCED',
      goal: 'DEEP_DIVE',
      subjects: ['Mạng'],
    );
    await seedUser('u_manager', role: AppConstants.roleManager);
  });

  tearDown(() async {
    viewModel.dispose();
    await db.close();
  });

  test('trạng thái ban đầu: không tải, không lỗi, danh sách rỗng', () {
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.error, isNull);
    expect(viewModel.matches, isEmpty);
  });

  test('tải xong: điểm đúng và sắp giảm dần theo match score', () async {
    await viewModel.loadMatches('u_me');

    expect(viewModel.error, isNull);
    expect(ids(), ['u_a', 'u_b', 'u_c']);
    expect(viewModel.matches.map((m) => m.totalScore), [100, 58, 8]);
  });

  test('không có chính mình và MANAGER trong danh sách', () async {
    await viewModel.loadMatches('u_me');
    expect(ids(), isNot(contains('u_me')));
    expect(ids(), isNot(contains('u_manager')));
  });

  test('bằng điểm thì xếp theo tên để thứ tự ổn định', () async {
    await seedUser(
      'u_a2',
      subjects: ['Flutter', 'CSDL'],
      slots: [
        [2, '07:00-09:00'],
        [2, '09:00-11:00'],
      ],
    );
    await viewModel.loadMatches('u_me');
    expect(ids().take(2), ['u_a', 'u_a2']);
  });

  test('notifyListeners: bật isLoading rồi tắt khi tải xong', () async {
    final states = <bool>[];
    viewModel.addListener(() => states.add(viewModel.isLoading));

    await viewModel.loadMatches('u_me');

    expect(states.first, isTrue);
    expect(states.last, isFalse);
  });

  test('gọi tải chồng khi đang tải thì bỏ qua lần sau', () async {
    final first = viewModel.loadMatches('u_me');
    final second = viewModel.loadMatches('u_me');
    await Future.wait([first, second]);

    expect(viewModel.error, isNull);
    expect(viewModel.matches, hasLength(3));
  });

  test('lọc theo môn học, không phân biệt hoa thường', () async {
    await viewModel.loadMatches('u_me');

    viewModel.setSubjectFilter('Flutter');
    expect(ids(), ['u_a', 'u_b']);

    viewModel.setSubjectFilter('mạng');
    expect(ids(), ['u_b', 'u_c']);
  });

  test('tìm theo từ khóa: tên, lớp và môn học', () async {
    await viewModel.loadMatches('u_me');

    viewModel.setSearchQuery('Tên u_c');
    expect(ids(), ['u_c']);

    viewModel.setSearchQuery('cntt-u_b');
    expect(ids(), ['u_b']);

    viewModel.setSearchQuery('  csdl ');
    expect(ids(), ['u_a']);
  });

  test('từ khóa rỗng thì hiện đủ danh sách', () async {
    await viewModel.loadMatches('u_me');
    viewModel.setSearchQuery('u_c');
    viewModel.setSearchQuery('');
    expect(ids(), ['u_a', 'u_b', 'u_c']);
  });

  test('tìm không dấu và không phân biệt hoa thường', () async {
    await db.update(
      'users',
      {'full_name': 'Đinh Lê Anh'},
      where: 'id = ?',
      whereArgs: ['u_c'],
    );
    await viewModel.loadMatches('u_me');

    viewModel.setSearchQuery('dinh le');
    expect(ids(), ['u_c']);

    viewModel.setSearchQuery('LÊ ANH');
    expect(ids(), ['u_c']);

    viewModel.setSearchQuery('đinh');
    expect(ids(), ['u_c']);
  });

  test('tìm môn học không dấu', () async {
    await viewModel.loadMatches('u_me');
    viewModel.setSearchQuery('mang');
    expect(ids(), ['u_b', 'u_c']);
  });

  test('kết hợp lọc môn và từ khóa, vẫn giữ thứ tự điểm', () async {
    await viewModel.loadMatches('u_me');

    viewModel.setSubjectFilter('Flutter');
    viewModel.setSearchQuery('u_b');
    expect(ids(), ['u_b']);

    viewModel.setSearchQuery('Tên');
    expect(ids(), ['u_a', 'u_b']);
  });

  test('không có ai khớp bộ lọc thì danh sách rỗng, không lỗi', () async {
    await viewModel.loadMatches('u_me');
    viewModel.setSearchQuery('không ai tên thế này');
    expect(viewModel.matches, isEmpty);
    expect(viewModel.error, isNull);
  });

  test('clearFilters bỏ cả lọc môn và từ khóa', () async {
    await viewModel.loadMatches('u_me');
    viewModel.setSubjectFilter('Mạng');
    viewModel.setSearchQuery('u_c');

    viewModel.clearFilters();

    expect(viewModel.selectedSubject, isNull);
    expect(viewModel.searchQuery, isEmpty);
    expect(ids(), ['u_a', 'u_b', 'u_c']);
  });

  test('đổi bộ lọc phát thông báo cho View vẽ lại', () async {
    await viewModel.loadMatches('u_me');
    var notified = 0;
    viewModel.addListener(() => notified++);

    viewModel.setSubjectFilter('Flutter');
    viewModel.setSearchQuery('a');
    viewModel.clearFilters();

    expect(notified, 3);
  });

  test('availableSubjects không trùng và sắp theo thứ tự chữ cái', () async {
    await viewModel.loadMatches('u_me');
    expect(viewModel.availableSubjects, ['CSDL', 'Flutter', 'Mạng']);
  });

  test('email chỉ hiện với bạn đã cùng nhóm', () async {
    final now = DateTime(2026, 12, 14).toIso8601String();
    await db.insert('study_groups', {
      'id': 'g1',
      'name': 'Nhóm 1',
      'subject': '',
      'leader_id': 'u_me',
      'created_at': now,
    });
    for (final userId in ['u_me', 'u_a']) {
      await db.insert('group_members', {
        'group_id': 'g1',
        'user_id': userId,
        'role': userId == 'u_me'
            ? AppConstants.groupRoleLeader
            : AppConstants.groupRoleMember,
        'status': GroupMemberStatus.accepted,
        'joined_at': now,
      });
    }

    await viewModel.loadMatches('u_me');

    final a = viewModel.matches.firstWhere((m) => m.id == 'u_a');
    final b = viewModel.matches.firstWhere((m) => m.id == 'u_b');
    expect(a.email, 'u_a@studymate.edu.vn');
    expect(b.email, isNull);
  });

  test('MANAGER tải danh sách thì báo lỗi, danh sách rỗng', () async {
    await viewModel.loadMatches('u_manager');

    expect(viewModel.isLoading, isFalse);
    expect(viewModel.error, isNotNull);
    expect(viewModel.matches, isEmpty);
  });

  test('tải lại thành công thì xóa lỗi cũ', () async {
    await viewModel.loadMatches('u_manager');
    expect(viewModel.error, isNotNull);

    await viewModel.loadMatches('u_me');

    expect(viewModel.error, isNull);
    expect(viewModel.matches, isNotEmpty);
  });

  test('lỗi cơ sở dữ liệu: báo lỗi chung, không lộ SQL', () async {
    final brokenDb = await DatabaseHelper.openInMemoryForTest(
      databaseFactoryFfi,
    );
    await brokenDb.close();
    final brokenViewModel = MatchingViewModel(
      matchingRepository: MatchingRepository(database: brokenDb),
    );

    await brokenViewModel.loadMatches('u_me');

    expect(brokenViewModel.error, isNotNull);
    expect(brokenViewModel.error, isNot(contains('SELECT')));
    expect(brokenViewModel.isLoading, isFalse);
    brokenViewModel.dispose();
  });

  test('dispose khi đang tải thì không ném lỗi', () async {
    final localViewModel = MatchingViewModel(
      matchingRepository: MatchingRepository(database: db),
    );

    final loading = localViewModel.loadMatches('u_me');
    localViewModel.dispose();

    await expectLater(loading, completes);
  });
}
