import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/database/database_helper.dart';
import 'core/repositories/sync_repository.dart';
import 'core/services/preferences_service.dart';
import 'core/services/sync_service.dart';
import 'core/theme/app_theme.dart';
import 'core/views/main_shell_screen.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/viewmodels/auth_viewmodel.dart';
import 'features/auth/viewmodels/theme_viewmodel.dart';
import 'features/auth/views/login_screen.dart';
import 'features/group/data/group_repository.dart';
import 'features/group/viewmodels/group_viewmodel.dart';
import 'features/matching/data/matching_repository.dart';
import 'features/matching/viewmodels/matching_viewmodel.dart';
import 'features/notification/data/notification_repository.dart';
import 'features/notification/viewmodels/notification_viewmodel.dart';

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
  final notificationRepository = NotificationRepository(database: database);
  final groupRepository = GroupRepository(database: database);

  runApp(
    MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: authRepository),
        Provider<NotificationRepository>.value(value: notificationRepository),
        Provider<GroupRepository>.value(value: groupRepository),
        ChangeNotifierProvider<ThemeViewModel>(
          create: (_) => ThemeViewModel(prefsService),
        ),
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) => AuthViewModel(
            authRepository: authRepository,
            syncRepository: syncRepository,
          )..initialize(),
        ),
        ChangeNotifierProvider<NotificationViewModel>(
          create: (_) => NotificationViewModel(
            notificationRepository: notificationRepository,
          ),
        ),
        ChangeNotifierProvider<GroupViewModel>(
          create: (context) => GroupViewModel(
            groupRepository: groupRepository,
            notificationViewModel: context.read<NotificationViewModel>(),
          ),
        ),
        ChangeNotifierProvider<MatchingViewModel>(
          create: (_) => MatchingViewModel(
            matchingRepository: MatchingRepository(database: database),
          ),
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

          return const MainShellScreen();
        },
      ),
    );
  }
}
