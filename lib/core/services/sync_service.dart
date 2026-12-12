import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../constants/api_config.dart';

/// Lỗi phát sinh khi tải hoặc phân tích dữ liệu danh mục mẫu qua HTTP.
class SyncException implements Exception {
  const SyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Dữ liệu danh mục mẫu đã được giải mã từ mock_api/db.json.
class CatalogPayload {
  const CatalogPayload({required this.rooms, required this.students});

  final List<Map<String, dynamic>> rooms;
  final List<Map<String, dynamic>> students;
}

/// Dịch vụ gọi HTTP GET để tải danh mục phòng và sinh viên mẫu.
class SyncService {
  SyncService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Tải và kiểm tra cấu trúc JSON từ URL cấu hình trong ApiConfig.
  Future<CatalogPayload> fetchCatalog({String? url}) async {
    final targetUrl = url ?? ApiConfig.mockApiUrl;

    try {
      final response = await _client
          .get(Uri.parse(targetUrl))
          .timeout(ApiConfig.requestTimeout);

      if (response.statusCode != 200) {
        throw SyncException(
          'Không thể tải dữ liệu mẫu (mã lỗi ${response.statusCode}).',
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const SyncException('Định dạng dữ liệu mẫu không hợp lệ.');
      }

      final rawRooms = decoded['rooms'];
      final rawStudents = decoded['students'];
      if (rawRooms is! List || rawStudents is! List) {
        throw const SyncException(
          'Dữ liệu mẫu thiếu danh sách phòng hoặc sinh viên.',
        );
      }

      return CatalogPayload(
        rooms: rawRooms.whereType<Map<String, dynamic>>().toList(),
        students: rawStudents.whereType<Map<String, dynamic>>().toList(),
      );
    } on SyncException {
      rethrow;
    } on TimeoutException {
      throw const SyncException('Quá thời gian chờ kết nối. Vui lòng thử lại.');
    } on http.ClientException {
      throw const SyncException(
        'Không có kết nối mạng hoặc không thể truy cập máy chủ dữ liệu mẫu.',
      );
    } on FormatException {
      throw const SyncException('Dữ liệu JSON trả về bị lỗi định dạng.');
    } catch (_) {
      throw const SyncException('Đã xảy ra lỗi khi tải dữ liệu mẫu.');
    }
  }
}
