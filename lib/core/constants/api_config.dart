/// Cấu hình đường dẫn và timeout cho mock API tĩnh trên GitHub.
class ApiConfig {
  ApiConfig._();

  static const String mockApiUrl =
      'https://raw.githubusercontent.com/AnhKhoa06/studymate-flutter/main/mock_api/db.json';

  static const Duration requestTimeout = Duration(seconds: 10);
}
