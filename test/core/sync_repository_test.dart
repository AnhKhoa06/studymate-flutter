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

void main() {
  sqfliteFfiInit();

  late Database db;
  late PreferencesService prefs;

  const sampleJson = {
    'rooms': [
      {
        'id': 'r1',
        'name': 'B101',
        'building': 'Tòa B',
        'capacity': 6,
        'is_active': true,
        'equipment': ['Máy chiếu', 'Bảng trắng'],
      },
    ],
    'students': [
      {
        'id': 'u1',
        'email': 'khoa@studymate.edu.vn',
        'full_name': 'Lê Anh Khoa',
        'role': 'STUDENT',
        'department': 'CNTT',
        'class_name': 'CNTT-K20A',
        'level': 'ADVANCED',
        'goal': 'GROUP_PROJECT',
        'reputation_score': 100,
        'subjects': ['Lập trình Flutter'],
        'availabilities': [
          {'day_of_week': 2, 'slot': '07:00-09:00'},
        ],
      },
    ],
  };

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    SharedPreferences.setMockInitialValues({});
    prefs = await PreferencesService.create();
  });

  tearDown(() async {
    await db.close();
  });

  test('SyncService ném SyncException khi HTTP trả về mã lỗi', () async {
    final service = SyncService(
      client: MockClient((_) async => http.Response('Not Found', 404)),
    );

    await expectLater(service.fetchCatalog(), throwsA(isA<SyncException>()));
  });

  test(
    'SyncRepository lưu dữ liệu mẫu, băm mật khẩu và ghi lastSyncAt',
    () async {
      final service = SyncService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(sampleJson),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      final repo = SyncRepository(
        database: db,
        syncService: service,
        preferencesService: prefs,
      );

      final result = await repo.syncCatalog();
      expect(result.syncedFromNetwork, isTrue);
      expect(result.insertedRooms, 1);
      expect(result.insertedUsers, 1);
      expect(prefs.getLastSyncAt(), isNotNull);

      final users = await db.query('users', where: 'id = ?', whereArgs: ['u1']);
      expect(users.length, 1);
      expect(
        users.first['password_hash'],
        isNot(AppConstants.demoDefaultPassword),
      );
      expect((users.first['password_salt'] as String), isNotEmpty);

      final equipment = await db.query(
        'room_equipment',
        where: 'room_id = ?',
        whereArgs: ['r1'],
      );
      expect(equipment.length, 2);
    },
  );

  test('giữ nguyên bản ghi đã có theo id khi đồng bộ lại', () async {
    final service = SyncService(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode(sampleJson),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );
    final repo = SyncRepository(
      database: db,
      syncService: service,
      preferencesService: prefs,
    );

    await repo.syncCatalog();
    await db.update(
      'users',
      {'full_name': 'Tên đã chỉnh sửa'},
      where: 'id = ?',
      whereArgs: ['u1'],
    );

    final secondResult = await repo.syncCatalog();
    expect(secondResult.insertedRooms, 0);
    expect(secondResult.insertedUsers, 0);

    final users = await db.query('users', where: 'id = ?', whereArgs: ['u1']);
    expect(users.first['full_name'], 'Tên đã chỉnh sửa');
  });

  test('mất mạng nhưng đã có dữ liệu thì dùng dữ liệu đã lưu', () async {
    final okService = SyncService(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode(sampleJson),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );
    final okRepo = SyncRepository(
      database: db,
      syncService: okService,
      preferencesService: prefs,
    );
    await okRepo.syncCatalog();

    final offlineService = SyncService(
      client: MockClient((_) async => throw http.ClientException('Offline')),
    );
    final offlineRepo = SyncRepository(
      database: db,
      syncService: offlineService,
      preferencesService: prefs,
    );

    final result = await offlineRepo.syncCatalog();
    expect(result.syncedFromNetwork, isFalse);
    expect(result.usedCachedData, isTrue);
    expect(result.warningMessage, isNotNull);
  });

  test('mất mạng và chưa có dữ liệu thì ném SyncException', () async {
    final offlineService = SyncService(
      client: MockClient((_) async => throw http.ClientException('Offline')),
    );
    final offlineRepo = SyncRepository(
      database: db,
      syncService: offlineService,
      preferencesService: prefs,
    );

    await expectLater(offlineRepo.syncCatalog(), throwsA(isA<SyncException>()));
  });
}
