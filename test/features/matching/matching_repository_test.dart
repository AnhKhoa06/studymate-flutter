import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/group/data/models/study_group.dart';
import 'package:studymate/features/matching/data/matching_repository.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late MatchingRepository repo;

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
      'class_name': 'CNTT-K20A',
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

  Future<void> seedGroup(
    String groupId,
    String leaderId,
    Map<String, String> statusByUser,
  ) async {
    await db.insert('study_groups', {
      'id': groupId,
      'name': 'Nhóm $groupId',
      'subject': '',
      'leader_id': leaderId,
      'created_at': DateTime(2026, 12, 14).toIso8601String(),
    });
    for (final entry in statusByUser.entries) {
      await db.insert('group_members', {
        'group_id': groupId,
        'user_id': entry.key,
        'role': entry.key == leaderId
            ? AppConstants.groupRoleLeader
            : AppConstants.groupRoleMember,
        'status': entry.value,
        'joined_at': DateTime(2026, 12, 14).toIso8601String(),
      });
    }
  }

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    repo = MatchingRepository(database: db);

    await seedUser(
      'u_me',
      subjects: ['Flutter', 'CSDL'],
      slots: [
        [2, '07:00-09:00'],
      ],
    );
    await seedUser(
      'u_a',
      level: 'ADVANCED',
      goal: 'GROUP_PROJECT',
      subjects: ['Mạng', 'Flutter'],
      slots: [
        [4, '13:00-15:00'],
        [2, '09:00-11:00'],
        [2, '07:00-09:00'],
      ],
    );
    await seedUser('u_b');
    await seedUser('u_manager', role: AppConstants.roleManager);
  });

  tearDown(() async {
    await db.close();
  });

  group('getCandidates', () {
    test('không trả về chính người dùng hiện tại', () async {
      final result = await repo.getCandidates('u_me');
      expect(result.map((c) => c.profile.id), isNot(contains('u_me')));
    });

    test('không trả về tài khoản MANAGER', () async {
      final result = await repo.getCandidates('u_me');
      expect(result.map((c) => c.profile.id), ['u_a', 'u_b']);
    });

    test('trả đúng thông tin, môn học và giờ rảnh đã sắp thứ tự', () async {
      final result = await repo.getCandidates('u_me');
      final a = result.firstWhere((c) => c.profile.id == 'u_a').profile;

      expect(a.level, 'ADVANCED');
      expect(a.goal, 'GROUP_PROJECT');
      expect(a.subjects, ['Flutter', 'Mạng']);
      expect(a.availabilities.map((s) => '${s.dayOfWeek} ${s.slot}'), [
        '2 07:00-09:00',
        '2 09:00-11:00',
        '4 13:00-15:00',
      ]);
    });

    test('sinh viên chưa có môn hay giờ rảnh thì trả danh sách rỗng', () async {
      final result = await repo.getCandidates('u_me');
      final b = result.firstWhere((c) => c.profile.id == 'u_b').profile;
      expect(b.subjects, isEmpty);
      expect(b.availabilities, isEmpty);
    });

    test('ẩn email khi chưa cùng nhóm', () async {
      final result = await repo.getCandidates('u_me');
      for (final candidate in result) {
        expect(candidate.emailRevealed, isFalse);
        expect(candidate.profile.email, isEmpty);
      }
    });

    test('hiện email khi đã cùng nhóm và cả hai đều ACCEPTED', () async {
      await seedGroup('g1', 'u_me', {
        'u_me': GroupMemberStatus.accepted,
        'u_a': GroupMemberStatus.accepted,
      });

      final result = await repo.getCandidates('u_me');
      final a = result.firstWhere((c) => c.profile.id == 'u_a');
      final b = result.firstWhere((c) => c.profile.id == 'u_b');

      expect(a.emailRevealed, isTrue);
      expect(a.profile.email, 'u_a@studymate.edu.vn');
      expect(b.emailRevealed, isFalse);
      expect(b.profile.email, isEmpty);
    });

    test('lời mời còn PENDING thì vẫn ẩn email', () async {
      await seedGroup('g1', 'u_me', {
        'u_me': GroupMemberStatus.accepted,
        'u_a': GroupMemberStatus.pending,
      });

      final result = await repo.getCandidates('u_me');
      final a = result.firstWhere((c) => c.profile.id == 'u_a');
      expect(a.emailRevealed, isFalse);
      expect(a.profile.email, isEmpty);
    });

    test('lời mời bị từ chối thì vẫn ẩn email', () async {
      await seedGroup('g1', 'u_me', {
        'u_me': GroupMemberStatus.accepted,
        'u_a': GroupMemberStatus.rejected,
      });

      final result = await repo.getCandidates('u_me');
      final a = result.firstWhere((c) => c.profile.id == 'u_a');
      expect(a.profile.email, isEmpty);
    });

    test(
      'người dùng hiện tại chưa chấp nhận lời mời thì chưa thấy email',
      () async {
        await seedGroup('g1', 'u_a', {
          'u_a': GroupMemberStatus.accepted,
          'u_me': GroupMemberStatus.pending,
        });

        final result = await repo.getCandidates('u_me');
        final a = result.firstWhere((c) => c.profile.id == 'u_a');
        expect(a.emailRevealed, isFalse);
      },
    );

    test('MANAGER không được xem danh sách bạn học', () async {
      expect(
        () => repo.getCandidates('u_manager'),
        throwsA(isA<MatchingException>()),
      );
    });

    test('tài khoản không tồn tại thì báo lỗi', () async {
      expect(
        () => repo.getCandidates('khong_ton_tai'),
        throwsA(isA<MatchingException>()),
      );
    });

    test('id có ký tự đặc biệt không phá truy vấn (whereArgs)', () async {
      const evilId = "x'; DROP TABLE users; --";
      expect(
        () => repo.getCandidates(evilId),
        throwsA(isA<MatchingException>()),
      );

      // Bảng users vẫn còn nguyên dữ liệu.
      final rows = await db.query('users');
      expect(rows, isNotEmpty);
    });

    test('chỉ có một sinh viên thì danh sách bạn học rỗng', () async {
      await db.delete('users', where: 'id <> ?', whereArgs: ['u_me']);
      final result = await repo.getCandidates('u_me');
      expect(result, isEmpty);
    });
  });

  group('getStudentProfile', () {
    test('trả hồ sơ đầy đủ của chính mình kể cả email', () async {
      final me = await repo.getStudentProfile('u_me');
      expect(me.email, 'u_me@studymate.edu.vn');
      expect(me.subjects, ['CSDL', 'Flutter']);
      expect(me.availabilities, hasLength(1));
    });

    test('không tìm thấy hoặc không phải sinh viên thì báo lỗi', () async {
      expect(
        () => repo.getStudentProfile('khong_ton_tai'),
        throwsA(isA<MatchingException>()),
      );
      expect(
        () => repo.getStudentProfile('u_manager'),
        throwsA(isA<MatchingException>()),
      );
    });
  });

  test(
    'lỗi cơ sở dữ liệu được đổi thành thông báo an toàn, không lộ SQL',
    () async {
      final brokenDb = await DatabaseHelper.openInMemoryForTest(
        databaseFactoryFfi,
      );
      await brokenDb.close();
      final brokenRepo = MatchingRepository(database: brokenDb);

      try {
        await brokenRepo.getStudentProfile('u_me');
        fail('Phải ném MatchingException');
      } on MatchingException catch (e) {
        expect(e.message, isNot(contains('SELECT')));
        expect(e.message, isNot(contains('users')));
      }
    },
  );
}
