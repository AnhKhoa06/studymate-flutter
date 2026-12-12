import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studymate/core/services/preferences_service.dart';

void main() {
  late PreferencesService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    service = await PreferencesService.create();
  });

  test('lưu, đọc và xóa phiên đăng nhập (currentUserId)', () async {
    expect(service.getCurrentUserId(), isNull);

    await service.setCurrentUserId('student_01');
    expect(service.getCurrentUserId(), 'student_01');

    await service.clearCurrentUserId();
    expect(service.getCurrentUserId(), isNull);
  });

  test('lưu và đọc chế độ sáng tối (mặc định false)', () async {
    expect(service.isDarkMode(), isFalse);

    await service.setDarkMode(true);
    expect(service.isDarkMode(), isTrue);

    await service.setDarkMode(false);
    expect(service.isDarkMode(), isFalse);
  });

  test('lưu, đọc và xóa thời điểm đồng bộ gần nhất', () async {
    expect(service.getLastSyncAt(), isNull);

    final syncTime = DateTime.utc(2026, 12, 12, 10, 30, 0);
    await service.setLastSyncAt(syncTime);
    expect(service.getLastSyncAt(), syncTime);

    await service.clearLastSyncAt();
    expect(service.getLastSyncAt(), isNull);
  });
}
