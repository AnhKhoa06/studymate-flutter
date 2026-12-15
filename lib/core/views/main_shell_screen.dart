import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/auth/viewmodels/auth_viewmodel.dart';
import '../../features/auth/viewmodels/theme_viewmodel.dart';
import '../../features/auth/views/login_screen.dart';
import '../../features/auth/views/profile_screen.dart';
import '../../features/insight/data/insight_repository.dart';
import '../../features/insight/viewmodels/dashboard_viewmodel.dart';
import '../../features/insight/viewmodels/room_suggestion_viewmodel.dart';
import '../../features/insight/views/dashboard_screen.dart';
import '../../features/insight/views/room_suggestion_screen.dart';
import '../../features/matching/views/matching_screen.dart';
import '../../features/notification/viewmodels/notification_viewmodel.dart';
import '../../features/notification/views/notification_screen.dart';
import '../../features/room/views/room_list_screen.dart';

/// Khung điều hướng chính sau khi đăng nhập, phân nhánh tab theo vai trò.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key, this.insightRepository});

  final InsightRepository? insightRepository;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;
  String? _loadedNotificationUserId;
  DashboardViewModel? _dashboardViewModel;

  DashboardViewModel _ensureDashboardViewModel() {
    return _dashboardViewModel ??= DashboardViewModel(
      insightRepository: widget.insightRepository ?? InsightRepository(),
    );
  }

  @override
  void didUpdateWidget(MainShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.insightRepository != widget.insightRepository) {
      _dashboardViewModel?.dispose();
      _dashboardViewModel = null;
    }
  }

  @override
  void dispose() {
    _dashboardViewModel?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = context.read<AuthViewModel>().currentUser?.id;
    final notificationVm = _maybeReadNotificationVm(context);
    if (userId != null &&
        notificationVm != null &&
        _loadedNotificationUserId != userId) {
      _loadedNotificationUserId = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          notificationVm.loadNotifications(userId);
        }
      });
    }
  }

  NotificationViewModel? _maybeReadNotificationVm(BuildContext context) {
    try {
      return Provider.of<NotificationViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _openRoomSuggestions() async {
    if (!context.read<AuthViewModel>().isStudent) return;
    final viewModel = RoomSuggestionViewModel(
      insightRepository: widget.insightRepository ?? InsightRepository(),
    );
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => RoomSuggestionScreen(viewModel: viewModel),
        ),
      );
    } finally {
      viewModel.dispose();
    }
  }

  List<_ShellTab> _buildTabs({required bool isManager}) {
    if (isManager) {
      return [
        const _ShellTab(
          label: 'Yêu cầu',
          icon: Icons.fact_check_outlined,
          activeIcon: Icons.fact_check,
          page: _ModulePlaceholderView(
            title: 'Duyệt yêu cầu đặt phòng',
            subtitle: 'Module 4 — Phòng và đặt phòng',
            icon: Icons.fact_check_outlined,
          ),
        ),
        const _ShellTab(
          label: 'Phòng',
          icon: Icons.meeting_room_outlined,
          activeIcon: Icons.meeting_room,
          page: RoomListScreen(),
        ),
        _ShellTab(
          label: 'Thống kê',
          icon: Icons.bar_chart_outlined,
          activeIcon: Icons.bar_chart,
          page: DashboardScreen(viewModel: _ensureDashboardViewModel()),
        ),
        const _ShellTab(
          label: 'Cá nhân',
          icon: Icons.person_outline,
          activeIcon: Icons.person,
          page: ProfileScreen(),
        ),
      ];
    }

    return const [
      _ShellTab(
        label: 'Tìm bạn',
        icon: Icons.people_outline,
        activeIcon: Icons.people,
        page: MatchingScreen(),
      ),
      _ShellTab(
        label: 'Nhóm',
        icon: Icons.groups_outlined,
        activeIcon: Icons.groups,
        page: _ModulePlaceholderView(
          title: 'Nhóm học tập',
          subtitle: 'Module 3 — Nhóm và thông báo',
          icon: Icons.groups_outlined,
        ),
      ),
      _ShellTab(
        label: 'Phòng',
        icon: Icons.meeting_room_outlined,
        activeIcon: Icons.meeting_room,
        page: RoomListScreen(),
      ),
      _ShellTab(
        label: 'Thông báo',
        icon: Icons.notifications_outlined,
        activeIcon: Icons.notifications,
        showNotificationBadge: true,
        page: NotificationScreen(),
      ),
      _ShellTab(
        label: 'Cá nhân',
        icon: Icons.person_outline,
        activeIcon: Icons.person,
        page: ProfileScreen(),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final authVm = context.watch<AuthViewModel>();
    final themeVm = context.watch<ThemeViewModel>();

    // Mọi màn hình chính đều yêu cầu phiên hợp lệ.
    if (!authVm.isAuthenticated || authVm.currentUser == null) {
      return const LoginScreen();
    }

    final tabs = _buildTabs(isManager: authVm.isManager);
    final safeIndex = _selectedIndex < tabs.length ? _selectedIndex : 0;
    final currentTab = tabs[safeIndex];
    final notificationVm = _maybeReadNotificationVm(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(currentTab.label),
        actions: [
          if (authVm.isStudent && safeIndex == 2)
            IconButton(
              tooltip: 'Gợi ý phòng',
              onPressed: _openRoomSuggestions,
              icon: const Icon(Icons.auto_awesome_outlined),
            ),
          IconButton(
            tooltip: themeVm.isDarkMode ? 'Giao diện sáng' : 'Giao diện tối',
            onPressed: themeVm.toggleTheme,
            icon: Icon(themeVm.isDarkMode ? Icons.light_mode : Icons.dark_mode),
          ),
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: () {
              notificationVm?.clear();
              _dashboardViewModel?.clear();
              authVm.logout();
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(
        index: safeIndex,
        children: tabs.map((tab) => tab.page).toList(growable: false),
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: safeIndex,
        onTap: (index) {
          final previousIndex = _selectedIndex;
          setState(() {
            _selectedIndex = index;
          });
          if (authVm.isManager && index == 2 && previousIndex != 2) {
            _dashboardViewModel?.refresh();
          }
        },
        items: tabs
            .map(
              (tab) => BottomNavigationBarItem(
                icon: _buildTabIcon(
                  tab: tab,
                  isActive: false,
                  notificationVm: notificationVm,
                ),
                activeIcon: _buildTabIcon(
                  tab: tab,
                  isActive: true,
                  notificationVm: notificationVm,
                ),
                label: tab.label,
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  Widget _buildTabIcon({
    required _ShellTab tab,
    required bool isActive,
    required NotificationViewModel? notificationVm,
  }) {
    final iconData = isActive ? tab.activeIcon : tab.icon;
    if (!tab.showNotificationBadge || notificationVm == null) {
      return Icon(iconData);
    }

    return ListenableBuilder(
      listenable: notificationVm,
      builder: (context, _) {
        return _NotificationTabIcon(
          icon: iconData,
          unreadCount: notificationVm.unreadCount,
        );
      },
    );
  }
}

class _NotificationTabIcon extends StatelessWidget {
  const _NotificationTabIcon({required this.icon, required this.unreadCount});

  final IconData icon;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon),
        if (unreadCount > 0)
          Positioned(
            right: -6,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error,
                borderRadius: BorderRadius.circular(10),
              ),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: Text(
                unreadCount > 99 ? '99+' : '$unreadCount',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onError,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}

class _ShellTab {
  const _ShellTab({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.page,
    this.showNotificationBadge = false,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Widget page;
  final bool showNotificationBadge;
}

class _ModulePlaceholderView extends StatelessWidget {
  const _ModulePlaceholderView({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48, color: colorScheme.primary),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
