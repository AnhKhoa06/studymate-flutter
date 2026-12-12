/// Tập hợp các hàm kiểm tra đầu vào dùng chung cho Form và ViewModel.
class Validators {
  Validators._();

  static final RegExp _emailRegex = RegExp(
    r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,}$',
  );
  static final RegExp _hasLetterRegex = RegExp(r'[A-Za-z]');
  static final RegExp _hasDigitRegex = RegExp(r'\d');

  /// Kiểm tra trường văn bản không được để trống.
  static String? requiredField(
    String? value, {
    String fieldName = 'Thông tin',
  }) {
    if (value == null || value.trim().isEmpty) {
      return 'Vui lòng nhập $fieldName.';
    }
    return null;
  }

  /// Kiểm tra định dạng email hợp lệ.
  static String? email(String? value) {
    final requiredError = requiredField(value, fieldName: 'email');
    if (requiredError != null) return requiredError;

    if (!_emailRegex.hasMatch(value!.trim())) {
      return 'Email không đúng định dạng.';
    }
    return null;
  }

  /// Kiểm tra độ mạnh mật khẩu tối thiểu (độ dài, có chữ cái và chữ số).
  static String? password(String? value, {int minLength = 8}) {
    final requiredError = requiredField(value, fieldName: 'mật khẩu');
    if (requiredError != null) return requiredError;

    final raw = value!;
    if (raw.length < minLength) {
      return 'Mật khẩu phải có ít nhất $minLength ký tự.';
    }
    if (!_hasLetterRegex.hasMatch(raw) || !_hasDigitRegex.hasMatch(raw)) {
      return 'Mật khẩu cần chứa cả chữ cái và chữ số.';
    }
    return null;
  }

  /// Kiểm tra mật khẩu nhập lại khớp với mật khẩu gốc.
  static String? confirmPassword(String? value, String password) {
    final requiredError = requiredField(value, fieldName: 'xác nhận mật khẩu');
    if (requiredError != null) return requiredError;

    if (value != password) {
      return 'Mật khẩu xác nhận không khớp.';
    }
    return null;
  }

  /// Kiểm tra số nguyên dương nằm trong khoảng cho phép (ví dụ sức chứa phòng).
  static String? positiveInt(
    String? value, {
    String fieldName = 'Giá trị',
    int min = 1,
    int? max,
  }) {
    final requiredError = requiredField(value, fieldName: fieldName);
    if (requiredError != null) return requiredError;

    final parsed = int.tryParse(value!.trim());
    if (parsed == null) {
      return '$fieldName phải là số nguyên.';
    }
    if (parsed < min) {
      return '$fieldName phải lớn hơn hoặc bằng $min.';
    }
    if (max != null && parsed > max) {
      return '$fieldName không được vượt quá $max.';
    }
    return null;
  }
}
