import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/features/room/data/booking_state.dart';

void main() {
  final slotStart = DateTime(2026, 12, 15, 9, 0);

  group('BookingState.fromStatus & parseSlotStart', () {
    test('khởi tạo đúng lớp trạng thái cho cả 6 mã hợp lệ', () {
      expect(BookingState.fromStatus('PENDING'), const PendingBookingState());
      expect(BookingState.fromStatus('approved'), const ApprovedBookingState());
      expect(
        BookingState.fromStatus(' CHECKED_IN '),
        const CheckedInBookingState(),
      );
      expect(BookingState.fromStatus('NO_SHOW'), const NoShowBookingState());
      expect(BookingState.fromStatus('REJECTED'), const RejectedBookingState());
      expect(
        BookingState.fromStatus('CANCELLED'),
        const CancelledBookingState(),
      );
    });

    test('ném ArgumentError khi mã trạng thái không hợp lệ', () {
      expect(() => BookingState.fromStatus('UNKNOWN'), throwsArgumentError);
      expect(() => BookingState.fromStatus(''), throwsArgumentError);
    });

    test('parseSlotStart phân tích đúng ngày và ca học', () {
      final parsed = BookingState.parseSlotStart(
        bookingDate: '2026-12-15',
        slot: '09:00-11:00',
      );
      expect(parsed, DateTime(2026, 12, 15, 9, 0));

      expect(
        () => BookingState.parseSlotStart(
          bookingDate: '15/12/2026',
          slot: '09:00-11:00',
        ),
        throwsFormatException,
      );
      expect(
        () => BookingState.parseSlotStart(
          bookingDate: '2026-12-15',
          slot: 'invalid',
        ),
        throwsFormatException,
      );
    });
  });

  group('Chuyển đổi từ PendingBookingState', () {
    const pending = PendingBookingState();

    test('cho phép approve, reject và cancel', () {
      expect(pending.approve(), const ApprovedBookingState());
      expect(pending.reject(), const RejectedBookingState());
      expect(pending.cancel(), const CancelledBookingState());
    });

    test('không cho phép checkIn hoặc markNoShow', () {
      expect(
        () => pending.checkIn(slotStart: slotStart, now: slotStart),
        throwsA(isA<BookingStateException>()),
      );
      expect(
        () => pending.markNoShow(
          slotStart: slotStart,
          now: slotStart.add(const Duration(minutes: 20)),
        ),
        throwsA(isA<BookingStateException>()),
      );
    });
  });

  group('Chuyển đổi và cửa sổ check-in từ ApprovedBookingState', () {
    const approved = ApprovedBookingState();

    test('cho phép cancel nhưng không cho approve/reject lại', () {
      expect(approved.cancel(), const CancelledBookingState());
      expect(approved.approve, throwsA(isA<BookingStateException>()));
      expect(approved.reject, throwsA(isA<BookingStateException>()));
    });

    test('check-in hợp lệ tại biên -15 phút, đúng giờ và +15 phút', () {
      final atMinus15 = slotStart.subtract(const Duration(minutes: 15));
      final atPlus15 = slotStart.add(const Duration(minutes: 15));

      expect(
        approved.canCheckInAt(slotStart: slotStart, now: atMinus15),
        isTrue,
      );
      expect(
        approved.canCheckInAt(slotStart: slotStart, now: slotStart),
        isTrue,
      );
      expect(
        approved.canCheckInAt(slotStart: slotStart, now: atPlus15),
        isTrue,
      );

      expect(
        approved.checkIn(slotStart: slotStart, now: atMinus15),
        const CheckedInBookingState(),
      );
      expect(
        approved.checkIn(slotStart: slotStart, now: slotStart),
        const CheckedInBookingState(),
      );
      expect(
        approved.checkIn(slotStart: slotStart, now: atPlus15),
        const CheckedInBookingState(),
      );
    });

    test('chặn check-in khi sớm hơn 15 phút hoặc trễ quá 15 phút', () {
      final tooEarly = slotStart.subtract(
        const Duration(minutes: 15, seconds: 1),
      );
      final tooLate = slotStart.add(const Duration(minutes: 15, seconds: 1));

      expect(
        approved.canCheckInAt(slotStart: slotStart, now: tooEarly),
        isFalse,
      );
      expect(
        approved.canCheckInAt(slotStart: slotStart, now: tooLate),
        isFalse,
      );

      expect(
        () => approved.checkIn(slotStart: slotStart, now: tooEarly),
        throwsA(isA<BookingStateException>()),
      );
      expect(
        () => approved.checkIn(slotStart: slotStart, now: tooLate),
        throwsA(isA<BookingStateException>()),
      );
    });

    test('chỉ chuyển NO_SHOW khi đã quá hạn slotStart + 15 phút', () {
      final atDeadline = slotStart.add(const Duration(minutes: 15));
      final afterDeadline = slotStart.add(
        const Duration(minutes: 15, seconds: 1),
      );

      expect(
        approved.isNoShowAt(slotStart: slotStart, now: atDeadline),
        isFalse,
      );
      expect(
        () => approved.markNoShow(slotStart: slotStart, now: atDeadline),
        throwsA(isA<BookingStateException>()),
      );

      expect(
        approved.isNoShowAt(slotStart: slotStart, now: afterDeadline),
        isTrue,
      );
      expect(
        approved.markNoShow(slotStart: slotStart, now: afterDeadline),
        const NoShowBookingState(),
      );
    });
  });

  group('Các trạng thái kết thúc và cờ isActiveSlot', () {
    final terminalStates = <BookingState>[
      const CheckedInBookingState(),
      const NoShowBookingState(),
      const RejectedBookingState(),
      const CancelledBookingState(),
    ];

    test('mọi trạng thái kết thúc đều chặn tất cả chuyển đổi', () {
      for (final state in terminalStates) {
        expect(state.isTerminal, isTrue);
        expect(state.approve, throwsA(isA<BookingStateException>()));
        expect(state.reject, throwsA(isA<BookingStateException>()));
        expect(state.cancel, throwsA(isA<BookingStateException>()));
        expect(
          () => state.checkIn(slotStart: slotStart, now: slotStart),
          throwsA(isA<BookingStateException>()),
        );
        expect(
          () => state.markNoShow(
            slotStart: slotStart,
            now: slotStart.add(const Duration(minutes: 20)),
          ),
          throwsA(isA<BookingStateException>()),
        );
      }
    });

    test('isActiveSlot khớp với các trạng thái giữ chỗ phòng', () {
      expect(const PendingBookingState().isActiveSlot, isTrue);
      expect(const ApprovedBookingState().isActiveSlot, isTrue);
      expect(const CheckedInBookingState().isActiveSlot, isTrue);

      expect(const NoShowBookingState().isActiveSlot, isFalse);
      expect(const RejectedBookingState().isActiveSlot, isFalse);
      expect(const CancelledBookingState().isActiveSlot, isFalse);
    });
  });
}
