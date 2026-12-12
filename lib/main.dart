import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/database/database_helper.dart';
import 'core/repositories/sync_repository.dart';
import 'core/services/preferences_service.dart';
import 'core/services/sync_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/viewmodels/auth_viewmodel.dart';
import 'features/auth/viewmodels/theme_viewmodel.dart';
import 'features/auth/views/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefsService = await PreferencesService.create();
  final database = await DatabaseHelper.instance.database;

  final syncRepository = SyncRepository(
    database: database,
    syncService: SyncService(),
    preferencesService: prefsService,
  );
  final authRepository = AuthRepository(
    database: database,
    preferencesService: prefsService,
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeViewModel>(
          create: (_) => ThemeViewModel(prefsService),
        ),
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) => AuthViewModel(
            authRepository: authRepository,
            syncRepository: syncRepository,
          )..initialize(),
        ),
      ],
      child: const StudyMateApp(),
    ),
  );
}

class StudyMateApp extends StatelessWidget {
  const StudyMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeVm = context.watch<ThemeViewModel>();
    final authVm = context.read<AuthViewModel>();

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeVm.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: ListenableBuilder(
        listenable: authVm,
        builder: (context, _) {
          if (authVm.isLoading && !authVm.isAuthenticated) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          if (!authVm.isAuthenticated) {
            return const LoginScreen();
          }

          final user = authVm.currentUser!;
          return Scaffold(
            appBar: AppBar(
              title: const Text(AppConstants.appName),
              actions: [
                IconButton(
                  tooltip: themeVm.isDarkMode
                      ? 'Giao diện sáng'
                      : 'Giao diện tối',
                  onPressed: themeVm.toggleTheme,
                  icon: Icon(
                    themeVm.isDarkMode ? Icons.light_mode : Icons.dark_mode,
                  ),
                ),
                IconButton(
                  tooltip: 'Đăng xuất',
                  onPressed: authVm.logout,
                  icon: const Icon(Icons.logout),
                ),
              ],
            ),
            body: Center(
              child: Text(
                'Xin chào ${user.fullName} (${user.role})',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          );
        },
      ),
    );
  }
}
