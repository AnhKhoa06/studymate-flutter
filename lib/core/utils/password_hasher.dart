import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Kết quả băm mật khẩu gồm chuỗi băm SHA-256 và salt ngẫu nhiên.
class PasswordHash {
  const PasswordHash({required this.hash, required this.salt});

  final String hash;
  final String salt;
}

/// Tiện ích băm và kiểm tra mật khẩu bằng SHA-256 kèm salt ngẫu nhiên.
class PasswordHasher {
  PasswordHasher._();

  static final Random _random = Random.secure();

  /// Tạo salt ngẫu nhiên dạng base64url cho từng tài khoản.
  static String generateSalt({int byteLength = 16}) {
    final bytes = List<int>.generate(byteLength, (_) => _random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  /// Băm mật khẩu với salt cho trước bằng thuật toán SHA-256.
  static String hashWithSalt(String password, String salt) {
    final bytes = utf8.encode('$salt:$password');
    return sha256.convert(bytes).toString();
  }

  /// Sinh salt mới và trả về cặp (hash, salt) để lưu xuống cơ sở dữ liệu.
  static PasswordHash hashPassword(String password) {
    final salt = generateSalt();
    return PasswordHash(hash: hashWithSalt(password, salt), salt: salt);
  }

  /// Kiểm tra mật khẩu thô có khớp với hash và salt đã lưu hay không.
  static bool verifyPassword(
    String password, {
    required String salt,
    required String expectedHash,
  }) {
    if (salt.isEmpty || expectedHash.isEmpty) {
      return false;
    }
    return hashWithSalt(password, salt) == expectedHash;
  }
}
