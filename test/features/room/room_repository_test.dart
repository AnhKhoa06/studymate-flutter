import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/constants/app_constants.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/features/room/data/room_repository.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late RoomRepository roomRepo;

  Future<void> seedUser({
    required String id,
    required String email,
    required String fullName,
    String role = AppConstants.roleStudent,
  }) async {
    await db.insert('users', {
      'id': id,
      'email': email,
      'password_hash': 'hash',
      'password_salt': 'salt',
      'full_name': fullName,
      'role': role,
      'created_at': DateTime(2026, 12, 15).toIso8601String(),
    });
  }

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    roomRepo = RoomRepository(database: db);

    await seedUser(
      id: 'u_manager',
      email: 'manager@studymate.edu.vn',
      fullName: 'Quản lý phòng',
      role: AppConstants.roleManager,
    );
    await seedUser(
      id: 'u_student',
      email: 'student@studymate.edu.vn',
      fullName: 'Sinh viên',
      role: AppConstants.roleStudent,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('RoomRepository - đọc và tìm kiếm phòng', () {
    test('lấy danh sách phòng kèm thiết bị và lọc theo điều kiện', () async {
      await roomRepo.createRoom(
        managerId: 'u_manager',
        name: 'B101',
        building: 'Tòa B',
        capacity: 6,
        equipment: ['Máy chiếu', 'Bảng trắng', 'Ổ cắm điện'],
      );
      await roomRepo.createRoom(
        managerId: 'u_manager',
        name: 'C202',
        building: 'Tòa C',
        capacity: 12,
        equipment: ['TV', 'Điều hòa'],
      );
      await roomRepo.createRoom(
        managerId: 'u_manager',
        name: 'A105',
        building: 'Tòa A',
        capacity: 4,
        isActive: false,
        equipment: ['Bảng trắng'],
      );

      final activeRooms = await roomRepo.getRooms();
      expect(activeRooms.length, 2);
      expect(activeRooms.map((r) => r.name), ['B101', 'C202']);
      expect(activeRooms.first.equipment, [
        'Bảng trắng',
        'Máy chiếu',
        'Ổ cắm điện',
      ]);

      final allRooms = await roomRepo.getRooms(activeOnly: false);
      expect(allRooms.length, 3);

      final byEquipment = await roomRepo.getRooms(query: 'máy chiếu');
      expect(byEquipment.length, 1);
      expect(byEquipment.first.name, 'B101');

      final byCapacity = await roomRepo.getRooms(minCapacity: 10);
      expect(byCapacity.length, 1);
      expect(byCapacity.first.name, 'C202');

      final byBuilding = await roomRepo.getRooms(building: 'tòa b');
      expect(byBuilding.length, 1);
      expect(byBuilding.first.name, 'B101');

      final equipmentNames = await roomRepo.getAllEquipmentNames();
      expect(equipmentNames, [
        'Bảng trắng',
        'Máy chiếu',
        'TV',
        'Điều hòa',
        'Ổ cắm điện',
      ]);
    });
  });

  group('RoomRepository - thêm, sửa và phân quyền MANAGER', () {
    test('MANAGER tạo phòng, đọc lại và cập nhật thành công', () async {
      final created = await roomRepo.createRoom(
        managerId: 'u_manager',
        name: '  D301  ',
        building: 'Tòa D',
        capacity: 8,
        equipment: ['Máy chiếu', 'máy chiếu', '  Bảng trắng  ', ''],
      );

      expect(created.name, 'D301');
      expect(created.building, 'Tòa D');
      expect(created.capacity, 8);
      expect(created.isActive, isTrue);
      expect(created.equipment, ['Bảng trắng', 'Máy chiếu']);

      final updated = await roomRepo.updateRoom(
        managerId: 'u_manager',
        roomId: created.id,
        name: 'D301-VIP',
        building: 'Tòa D',
        capacity: 10,
        isActive: false,
        equipment: ['TV', 'Điều hòa'],
      );

      expect(updated.name, 'D301-VIP');
      expect(updated.capacity, 10);
      expect(updated.isActive, isFalse);
      expect(updated.equipment, ['TV', 'Điều hòa']);

      final fetched = await roomRepo.getRoomById(created.id);
      expect(fetched, updated);
    });

    test('chặn STUDENT thêm hoặc sửa phòng', () async {
      final created = await roomRepo.createRoom(
        managerId: 'u_manager',
        name: 'B101',
        building: 'Tòa B',
        capacity: 6,
      );

      await expectLater(
        () => roomRepo.createRoom(
          managerId: 'u_student',
          name: 'B102',
          capacity: 4,
        ),
        throwsA(isA<RoomException>()),
      );

      await expectLater(
        () => roomRepo.updateRoom(
          managerId: 'u_student',
          roomId: created.id,
          name: 'B101-Edit',
          capacity: 8,
        ),
        throwsA(isA<RoomException>()),
      );
    });

    test('chặn tên rỗng, sức chứa <= 0 và trùng tên phòng', () async {
      await roomRepo.createRoom(
        managerId: 'u_manager',
        name: 'B101',
        capacity: 6,
      );

      await expectLater(
        () => roomRepo.createRoom(
          managerId: 'u_manager',
          name: '   ',
          capacity: 6,
        ),
        throwsA(isA<RoomException>()),
      );

      await expectLater(
        () => roomRepo.createRoom(
          managerId: 'u_manager',
          name: 'B102',
          capacity: 0,
        ),
        throwsA(isA<RoomException>()),
      );

      await expectLater(
        () => roomRepo.createRoom(
          managerId: 'u_manager',
          name: 'b101',
          capacity: 8,
        ),
        throwsA(isA<RoomException>()),
      );
    });
  });
}
