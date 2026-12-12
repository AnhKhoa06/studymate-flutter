import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studymate/core/database/database_helper.dart';
import 'package:studymate/core/services/preferences_service.dart';
import 'package:studymate/features/auth/data/auth_repository.dart';
import 'package:studymate/features/auth/viewmodels/auth_viewmodel.dart';
import 'package:studymate/features/auth/views/login_screen.dart';
import 'package:studymate/features/auth/views/register_screen.dart';

void main() {
  sqfliteFfiInit();

  late Database db;
  late AuthViewModel authVm;

  setUp(() async {
    db = await DatabaseHelper.openInMemoryForTest(databaseFactoryFfi);
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    final repo = AuthRepository(database: db, preferencesService: prefs);
    authVm = AuthViewModel(authRepository: repo);
  });

  tearDown(() async {
    await db.close();
  });

  Widget wrapWithProvider(Widget child) {
    return ChangeNotifierProvider<AuthViewModel>.value(
      value: authVm,
      child: MaterialApp(home: child),
    );
  }

  testWidgets(
    'LoginScreen hiển thị lỗi validation khi bỏ trống email/mật khẩu',
    (tester) async {
      await tester.pumpWidget(wrapWithProvider(const LoginScreen()));

      await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
      await tester.pump();

      expect(find.text('Vui lòng nhập email.'), findsOneWidget);
      expect(find.text('Vui lòng nhập mật khẩu.'), findsOneWidget);
    },
  );

  testWidgets('LoginScreen bật tắt ẩn/hiện mật khẩu khi bấm icon', (
    tester,
  ) async {
    await tester.pumpWidget(wrapWithProvider(const LoginScreen()));

    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
  });

  testWidgets('RegisterScreen kiểm tra mật khẩu yếu và xác nhận không khớp', (
    tester,
  ) async {
    await tester.pumpWidget(wrapWithProvider(const RegisterScreen()));

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Họ và tên'),
      'Lê Anh Khoa',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'khoa@studymate.edu.vn',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mật khẩu'),
      '123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Xác nhận mật khẩu'),
      '456',
    );

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.pump();

    expect(find.text('Mật khẩu phải có ít nhất 8 ký tự.'), findsOneWidget);
    expect(find.text('Mật khẩu xác nhận không khớp.'), findsOneWidget);
  });
}
