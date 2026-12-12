import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/core/utils/password_hasher.dart';
import 'package:studymate/core/utils/validators.dart';

void main() {
  group('PasswordHasher', () {
    test('tạo salt ngẫu nhiên khác nhau cho cùng một mật khẩu', () {
      final first = PasswordHasher.hashPassword('StudyMate@2026');
      final second = PasswordHasher.hashPassword('StudyMate@2026');

      expect(first.salt, isNotEmpty);
      expect(second.salt, isNotEmpty);
      expect(first.salt, isNot(second.salt));
      expect(first.hash, isNot(second.hash));
      expect(first.hash, isNot('StudyMate@2026'));
    });

    test('xác minh đúng mật khẩu và từ chối mật khẩu sai', () {
      final hashed = PasswordHasher.hashPassword('StudyMate@2026');

      expect(
        PasswordHasher.verifyPassword(
          'StudyMate@2026',
          salt: hashed.salt,
          expectedHash: hashed.hash,
        ),
        isTrue,
      );
      expect(
        PasswordHasher.verifyPassword(
          'WrongPass@2026',
          salt: hashed.salt,
          expectedHash: hashed.hash,
        ),
        isFalse,
      );
    });
  });

  group('Validators', () {
    test('requiredField báo lỗi khi rỗng hoặc toàn khoảng trắng', () {
      expect(Validators.requiredField(null, fieldName: 'tên'), isNotNull);
      expect(Validators.requiredField('   ', fieldName: 'tên'), isNotNull);
      expect(Validators.requiredField('Khoa', fieldName: 'tên'), isNull);
    });

    test('email kiểm tra đúng định dạng', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('khong-hop-le'), isNotNull);
      expect(Validators.email('khoa@studymate.edu.vn'), isNull);
    });

    test('password yêu cầu tối thiểu 8 ký tự, có chữ và số', () {
      expect(Validators.password('1234567'), isNotNull);
      expect(Validators.password('abcdefgh'), isNotNull);
      expect(Validators.password('12345678'), isNotNull);
      expect(Validators.password('StudyMate@2026'), isNull);
    });

    test('confirmPassword kiểm tra khớp với mật khẩu gốc', () {
      expect(
        Validators.confirmPassword('KhacMatKhau1', 'StudyMate@2026'),
        isNotNull,
      );
      expect(
        Validators.confirmPassword('StudyMate@2026', 'StudyMate@2026'),
        isNull,
      );
    });

    test('positiveInt kiểm tra số nguyên và khoảng hợp lệ', () {
      expect(Validators.positiveInt('abc', min: 2, max: 50), isNotNull);
      expect(Validators.positiveInt('1', min: 2, max: 50), isNotNull);
      expect(Validators.positiveInt('51', min: 2, max: 50), isNotNull);
      expect(Validators.positiveInt('10', min: 2, max: 50), isNull);
    });
  });
}
