import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/core/repositories/sync_repository.dart';
import 'package:studymate/core/services/preferences_service.dart';
import 'package:studymate/core/services/sync_service.dart';
import 'package:studymate/features/auth/data/auth_repository.dart';
import 'package:studymate/features/auth/data/models/user_profile.dart';
import 'package:studymate/features/auth/viewmodels/auth_viewmodel.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late PreferencesService prefs;
  late AuthRepository authRepo;

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    SharedPreferences.setMockInitialValues({});
    prefs = await PreferencesService.create();
    authRepo = AuthRepository(database: db, preferencesService: prefs);
  });

  tearDown(() async {
    await db.close();
  });

  test('đăng ký tài khoản mới, băm mật khẩu và giữ phiên', () async {
    final user = await authRepo.register(
      email: 'Khoa@studymate.edu.vn',
      password: 'StudyMate@2026',
      fullName: 'Lê Anh Khoa',
      department: 'CNTT',
      className: 'CNTT-K20A',
    );

    expect(user.email, 'khoa@studymate.edu.vn');
    expect(prefs.getCurrentUserId(), user.id);

    final restored = await authRepo.getCurrentUser();
    expect(restored?.id, user.id);
    expect(restored?.isStudent, isTrue);
  });

  test('đăng ký trùng email bị từ chối', () async {
    await authRepo.register(
      email: 'khoa@studymate.edu.vn',
      password: 'StudyMate@2026',
      fullName: 'Lê Anh Khoa',
    );

    await expectLater(
      authRepo.register(
        email: 'KHOA@studymate.edu.vn',
        password: 'StudyMate@2026',
        fullName: 'Người khác',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test(
    'đăng nhập tài khoản mẫu từ SyncRepository với mật khẩu StudyMate@2026',
    () async {
      final sampleJson = {
        'rooms': <Map<String, dynamic>>[],
        'students': [
          {
            'id': 'u_khoa',
            'email': 'khoa.la@studymate.edu.vn',
            'full_name': 'Lê Anh Khoa',
            'role': 'STUDENT',
            'subjects': ['Lập trình Flutter'],
            'availabilities': [
              {'day_of_week': 2, 'slot': '07:00-09:00'},
            ],
          },
        ],
      };

      final syncRepo = SyncRepository(
        database: db,
        syncService: SyncService(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode(sampleJson),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            ),
          ),
        ),
        preferencesService: prefs,
      );

      await syncRepo.syncCatalog();

      final loggedIn = await authRepo.login(
        email: 'khoa.la@studymate.edu.vn',
        password: AppConstants.demoDefaultPassword,
      );
      expect(loggedIn.id, 'u_khoa');
      expect(loggedIn.subjects, ['Lập trình Flutter']);
      expect(loggedIn.availabilities.length, 1);
    },
  );

  test(
    'sai email hoặc sai mật khẩu đều báo thông báo lỗi chung giống nhau',
    () async {
      await authRepo.register(
        email: 'khoa@studymate.edu.vn',
        password: 'StudyMate@2026',
        fullName: 'Lê Anh Khoa',
      );
      await authRepo.logout();

      AuthException? wrongPassError;
      try {
        await authRepo.login(
          email: 'khoa@studymate.edu.vn',
          password: 'WrongPassword1',
        );
      } on AuthException catch (e) {
        wrongPassError = e;
      }

      AuthException? wrongEmailError;
      try {
        await authRepo.login(
          email: 'khongtontai@studymate.edu.vn',
          password: 'StudyMate@2026',
        );
      } on AuthException catch (e) {
        wrongEmailError = e;
      }

      expect(wrongPassError, isNotNull);
      expect(wrongEmailError, isNotNull);
      expect(wrongPassError!.message, wrongEmailError!.message);
    },
  );

  test('chỉ chủ sở hữu phiên mới được cập nhật hồ sơ', () async {
    final user1 = await authRepo.register(
      email: 'u1@studymate.edu.vn',
      password: 'StudyMate@2026',
      fullName: 'User 1',
    );
    final user2 = await authRepo.register(
      email: 'u2@studymate.edu.vn',
      password: 'StudyMate@2026',
      fullName: 'User 2',
    );

    // Đang đăng nhập bằng user2 nên không thể sửa hồ sơ user1.
    await expectLater(
      authRepo.updateProfile(
        userId: user1.id,
        fullName: 'Hack',
        department: 'CNTT',
        className: 'A',
        level: 'BASIC',
        goal: 'EXAM_PREP',
        subjects: const [],
        availabilities: const [],
      ),
      throwsA(isA<AuthException>()),
    );

    final updated = await authRepo.updateProfile(
      userId: user2.id,
      fullName: 'User 2 Mới',
      department: 'KTPM',
      className: 'KTPM-01',
      level: 'ADVANCED',
      goal: 'GROUP_PROJECT',
      subjects: const ['Flutter'],
      availabilities: const [
        AvailabilitySlot(dayOfWeek: 2, slot: '09:00-11:00'),
      ],
    );
    expect(updated.fullName, 'User 2 Mới');
    expect(updated.subjects, ['Flutter']);
  });

  test('AuthViewModel kiểm tra đầu vào và cập nhật trạng thái', () async {
    final vm = AuthViewModel(authRepository: authRepo);

    final invalidLogin = await vm.login(email: 'sai-email', password: '');
    expect(invalidLogin, isFalse);
    expect(vm.error, isNotNull);
    expect(vm.isAuthenticated, isFalse);

    final okRegister = await vm.register(
      email: 'vm@studymate.edu.vn',
      password: 'StudyMate@2026',
      confirmPassword: 'StudyMate@2026',
      fullName: 'VM Test',
    );
    expect(okRegister, isTrue);
    expect(vm.isAuthenticated, isTrue);
    expect(vm.isStudent, isTrue);

    await vm.logout();
    expect(vm.isAuthenticated, isFalse);
  });
}
