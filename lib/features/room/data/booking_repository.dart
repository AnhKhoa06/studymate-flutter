import 'package:sqflite/sqflite.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/database_helper.dart';
import 'booking_state.dart';
import 'models/room_booking.dart';

/// Ngoại lệ nghiệp vụ khi thao tác đặt phòng, duyệt, hủy hoặc check-in.
class BookingException implements Exception {
  const BookingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Repository quản lý bảng `bookings` trong SQLite, chống đặt trùng và xử lý `NO_SHOW`.
class BookingRepository {
  BookingRepository({this.database});

  final Database? database;
  static int _idSequence = 0;

  Future<Database> get _db async =>
      database ?? await DatabaseHelper.instance.database;

  String _nextBookingId() {
    _idSequence += 1;
    return 'bk_${DateTime.now().microsecondsSinceEpoch}_$_idSequence';
  }

  static const String _selectWithJoins = '''
    SELECT
      b.id,
      b.room_id,
      b.group_id,
      b.booked_by,
      b.booking_date,
      b.slot,
      b.status,
      b.created_at,
      r.name AS room_name,
      r.building AS room_building,
      g.name AS group_name,
      u.full_name AS booked_by_name
    FROM bookings b
    LEFT JOIN rooms r ON r.id = b.room_id
    LEFT JOIN study_groups g ON g.id = b.group_id
    LEFT JOIN users u ON u.id = b.booked_by
  ''';

  /// Đặt phòng trong SQLite transaction, kết hợp partial unique index chống trùng.
  Future<RoomBooking> createBooking({
    required String roomId,
    required String groupId,
    required String bookedBy,
    required String bookingDate,
    required String slot,
  }) async {
    final trimmedDate = bookingDate.trim();
    final trimmedSlot = slot.trim();
    if (!AppConstants.studySlots.contains(trimmedSlot)) {
      throw const BookingException('Ca học không hợp lệ.');
    }
    try {
      BookingState.parseSlotStart(bookingDate: trimmedDate, slot: trimmedSlot);
    } on FormatException {
      throw const BookingException(
        'Ngày đặt phòng không đúng định dạng YYYY-MM-DD.',
      );
    }

    final db = await _db;
    final bookingId = _nextBookingId();
    final nowIso = DateTime.now().toIso8601String();

    try {
      await db.transaction((txn) async {
        // 1. Kiểm tra phòng tồn tại và đang hoạt động.
        final roomRows = await txn.query(
          'rooms',
          columns: ['id', 'is_active'],
          where: 'id = ?',
          whereArgs: [roomId],
          limit: 1,
        );
        if (roomRows.isEmpty) {
          throw const BookingException('Không tìm thấy phòng học.');
        }
        if (((roomRows.first['is_active'] as num?)?.toInt() ?? 0) != 1) {
          throw const BookingException('Phòng học hiện đang tạm ngưng.');
        }

        // 2. Kiểm tra sinh viên và điểm uy tín >= 50.
        final userRows = await txn.query(
          'users',
          columns: ['id', 'role', 'reputation_score'],
          where: 'id = ?',
          whereArgs: [bookedBy],
          limit: 1,
        );
        if (userRows.isEmpty) {
          throw const BookingException('Không tìm thấy tài khoản đặt phòng.');
        }
        if (userRows.first['role'] != AppConstants.roleStudent) {
          throw const BookingException('Chỉ sinh viên mới có quyền đặt phòng.');
        }
        final reputation =
            (userRows.first['reputation_score'] as num?)?.toInt() ?? 0;
        if (reputation < AppConstants.minReputationForBooking) {
          throw const BookingException(
            'Điểm uy tín dưới 50 nên tài khoản tạm thời bị khóa đặt phòng.',
          );
        }

        // 3. Kiểm tra người đặt là thành viên đã tham gia nhóm.
        final memberRows = await txn.query(
          'group_members',
          columns: ['id'],
          where: 'group_id = ? AND user_id = ? AND status = ?',
          whereArgs: [groupId, bookedBy, 'ACCEPTED'],
          limit: 1,
        );
        if (memberRows.isEmpty) {
          throw const BookingException(
            'Bạn chưa là thành viên chính thức của nhóm học này.',
          );
        }

        // 4. Kiểm tra trùng ca đang giữ chỗ (bảo vệ tầng logic trước unique index).
        final existingRows = await txn.query(
          'bookings',
          columns: ['id'],
          where:
              "room_id = ? AND booking_date = ? AND slot = ? "
              "AND status IN ('PENDING', 'APPROVED', 'CHECKED_IN')",
          whereArgs: [roomId, trimmedDate, trimmedSlot],
          limit: 1,
        );
        if (existingRows.isNotEmpty) {
          throw const BookingException(
            'Phòng đã có nhóm đặt hoặc đang chờ duyệt ở ca này.',
          );
        }

        await txn.insert('bookings', {
          'id': bookingId,
          'room_id': roomId,
          'group_id': groupId,
          'booked_by': bookedBy,
          'booking_date': trimmedDate,
          'slot': trimmedSlot,
          'status': const PendingBookingState().status,
          'created_at': nowIso,
        });
      });
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw const BookingException(
          'Phòng đã có nhóm đặt hoặc đang chờ duyệt ở ca này.',
        );
      }
      rethrow;
    }

    final created = await getBookingById(bookingId);
    if (created == null) {
      throw const BookingException('Không thể đọc lại lượt đặt phòng vừa tạo.');
    }
    return created;
  }

  /// Quản lý (`MANAGER`) duyệt yêu cầu đặt phòng từ `PENDING` sang `APPROVED`.
  Future<RoomBooking> approveBooking({
    required String bookingId,
    required String managerId,
  }) async {
    final db = await _db;
    await _requireManager(db, managerId);

    await db.transaction((txn) async {
      final booking = await _getBookingInTxn(txn, bookingId);
      final nextState = _transition(booking.state.approve);
      await txn.update(
        'bookings',
        {'status': nextState.status},
        where: 'id = ?',
        whereArgs: [bookingId],
      );
    });

    final updated = await getBookingById(bookingId);
    if (updated == null) {
      throw const BookingException('Không tìm thấy lượt đặt phòng.');
    }
    return updated;
  }

  /// Quản lý (`MANAGER`) từ chối yêu cầu đặt phòng (`PENDING` -> `REJECTED`).
  Future<RoomBooking> rejectBooking({
    required String bookingId,
    required String managerId,
  }) async {
    final db = await _db;
    await _requireManager(db, managerId);

    await db.transaction((txn) async {
      final booking = await _getBookingInTxn(txn, bookingId);
      final nextState = _transition(booking.state.reject);
      await txn.update(
        'bookings',
        {'status': nextState.status},
        where: 'id = ?',
        whereArgs: [bookingId],
      );
    });

    final updated = await getBookingById(bookingId);
    if (updated == null) {
      throw const BookingException('Không tìm thấy lượt đặt phòng.');
    }
    return updated;
  }

  /// Người đặt hoặc trưởng nhóm (`LEADER`) hủy đặt phòng (`PENDING`/`APPROVED` -> `CANCELLED`).
  Future<RoomBooking> cancelBooking({
    required String bookingId,
    required String requesterId,
  }) async {
    final db = await _db;

    await db.transaction((txn) async {
      final booking = await _getBookingInTxn(txn, bookingId);
      final isBooker = booking.bookedBy == requesterId;
      if (!isBooker) {
        final leaderRows = await txn.query(
          'group_members',
          columns: ['id'],
          where: 'group_id = ? AND user_id = ? AND role = ? AND status = ?',
          whereArgs: [
            booking.groupId,
            requesterId,
            AppConstants.groupRoleLeader,
            'ACCEPTED',
          ],
          limit: 1,
        );
        if (leaderRows.isEmpty) {
          throw const BookingException(
            'Chỉ người đặt hoặc trưởng nhóm mới có quyền hủy đặt phòng.',
          );
        }
      }

      final nextState = _transition(booking.state.cancel);
      await txn.update(
        'bookings',
        {'status': nextState.status},
        where: 'id = ?',
        whereArgs: [bookingId],
      );
    });

    final updated = await getBookingById(bookingId);
    if (updated == null) {
      throw const BookingException('Không tìm thấy lượt đặt phòng.');
    }
    return updated;
  }

  /// Thành viên nhóm check-in trong khung giờ ±15 phút quanh giờ bắt đầu ca.
  Future<RoomBooking> checkIn({
    required String bookingId,
    required String requesterId,
    DateTime? now,
  }) async {
    final db = await _db;

    await db.transaction((txn) async {
      final booking = await _getBookingInTxn(txn, bookingId);
      if (booking.bookedBy != requesterId) {
        final memberRows = await txn.query(
          'group_members',
          columns: ['id'],
          where: 'group_id = ? AND user_id = ? AND status = ?',
          whereArgs: [booking.groupId, requesterId, 'ACCEPTED'],
          limit: 1,
        );
        if (memberRows.isEmpty) {
          throw const BookingException(
            'Bạn không thuộc nhóm đặt phòng này nên không thể check-in.',
          );
        }
      }

      final nextState = _transition(
        () => booking.state.checkIn(slotStart: booking.slotStart, now: now),
      );
      await txn.update(
        'bookings',
        {'status': nextState.status},
        where: 'id = ?',
        whereArgs: [bookingId],
      );
    });

    final updated = await getBookingById(bookingId);
    if (updated == null) {
      throw const BookingException('Không tìm thấy lượt đặt phòng.');
    }
    return updated;
  }

  /// Quét các lượt đặt phòng `APPROVED` đã quá hạn check-in (`slotStart + 15 phút`),
  /// tự động chuyển sang `NO_SHOW` và trừ 10 điểm uy tín của người đặt.
  Future<List<RoomBooking>> processExpiredNoShows({DateTime? now}) async {
    final db = await _db;
    final current = now ?? DateTime.now();
    final updatedIds = <String>[];

    await db.transaction((txn) async {
      final rows = await txn.query(
        'bookings',
        where: 'status = ?',
        whereArgs: [const ApprovedBookingState().status],
      );

      for (final row in rows) {
        final booking = RoomBooking.fromMap(row);
        if (!booking.state.isNoShowAt(
          slotStart: booking.slotStart,
          now: current,
        )) {
          continue;
        }

        final nextState = _transition(
          () => booking.state.markNoShow(
            slotStart: booking.slotStart,
            now: current,
          ),
        );

        final changed = await txn.update(
          'bookings',
          {'status': nextState.status},
          where: 'id = ? AND status = ?',
          whereArgs: [booking.id, const ApprovedBookingState().status],
        );
        if (changed > 0) {
          await txn.rawUpdate(
            'UPDATE users '
            'SET reputation_score = MAX(0, reputation_score - ?) '
            'WHERE id = ?',
            [AppConstants.noShowPenalty, booking.bookedBy],
          );
          updatedIds.add(booking.id);
        }
      }
    });

    if (updatedIds.isEmpty) return const [];

    final placeholders = List.filled(updatedIds.length, '?').join(', ');
    final updatedRows = await db.rawQuery(
      '$_selectWithJoins WHERE b.id IN ($placeholders) ORDER BY b.booking_date ASC, b.slot ASC',
      updatedIds,
    );
    return updatedRows.map(RoomBooking.fromMap).toList();
  }

  /// Lấy chi tiết một lượt đặt phòng theo [bookingId].
  Future<RoomBooking?> getBookingById(String bookingId) async {
    final db = await _db;
    final rows = await db.rawQuery('$_selectWithJoins WHERE b.id = ? LIMIT 1', [
      bookingId,
    ]);
    if (rows.isEmpty) return null;
    return RoomBooking.fromMap(rows.first);
  }

  /// Lấy danh sách đặt phòng theo ngày (tùy chọn lọc thêm ca hoặc phòng).
  Future<List<RoomBooking>> getBookingsByDateAndSlot({
    required String bookingDate,
    String? slot,
    String? roomId,
  }) async {
    final db = await _db;
    final whereClauses = <String>['b.booking_date = ?'];
    final whereArgs = <Object?>[bookingDate.trim()];

    if (slot != null && slot.trim().isNotEmpty) {
      whereClauses.add('b.slot = ?');
      whereArgs.add(slot.trim());
    }
    if (roomId != null && roomId.trim().isNotEmpty) {
      whereClauses.add('b.room_id = ?');
      whereArgs.add(roomId.trim());
    }

    final rows = await db.rawQuery(
      '$_selectWithJoins WHERE ${whereClauses.join(' AND ')} '
      'ORDER BY b.slot ASC, b.created_at ASC',
      whereArgs,
    );
    return rows.map(RoomBooking.fromMap).toList();
  }

  /// Lấy danh sách đặt phòng của một nhóm học.
  Future<List<RoomBooking>> getBookingsForGroup(String groupId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '$_selectWithJoins WHERE b.group_id = ? '
      'ORDER BY b.booking_date DESC, b.slot ASC',
      [groupId],
    );
    return rows.map(RoomBooking.fromMap).toList();
  }

  /// Lấy danh sách các yêu cầu đang chờ duyệt (`PENDING`) cho `MANAGER`.
  Future<List<RoomBooking>> getPendingBookings() async {
    final db = await _db;
    final rows = await db.rawQuery(
      '$_selectWithJoins WHERE b.status = ? '
      'ORDER BY b.booking_date ASC, b.slot ASC, b.created_at ASC',
      [const PendingBookingState().status],
    );
    return rows.map(RoomBooking.fromMap).toList();
  }

  Future<void> _requireManager(Database db, String managerId) async {
    final rows = await db.query(
      'users',
      columns: ['id', 'role'],
      where: 'id = ?',
      whereArgs: [managerId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const BookingException('Không tìm thấy tài khoản quản lý.');
    }
    if (rows.first['role'] != AppConstants.roleManager) {
      throw const BookingException(
        'Chỉ quản lý (MANAGER) mới có quyền duyệt hoặc từ chối đặt phòng.',
      );
    }
  }

  Future<RoomBooking> _getBookingInTxn(
    Transaction txn,
    String bookingId,
  ) async {
    final rows = await txn.query(
      'bookings',
      where: 'id = ?',
      whereArgs: [bookingId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const BookingException('Không tìm thấy lượt đặt phòng.');
    }
    return RoomBooking.fromMap(rows.first);
  }

  BookingState _transition(BookingState Function() action) {
    try {
      return action();
    } on BookingStateException catch (e) {
      throw BookingException(e.message);
    }
  }
}
