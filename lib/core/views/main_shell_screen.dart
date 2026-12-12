import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/auth/viewmodels/auth_viewmodel.dart';
import '../../features/auth/viewmodels/theme_viewmodel.dart';
import '../../features/auth/views/login_screen.dart';

/// Khung điều hướng chính sau khi đăng nhập, phân nhánh tab theo vai trò.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;

  List<_ShellTab> _buildTabs({required bool isManager}) {
    if (isManager) {
      return const [
        _ShellTab(
          label: 'Yêu cầu',
          icon: Icons.fact_check_outlined,
          activeIcon: Icons.fact_check,
          page: _ModulePlaceholderView(
            title: 'Duyệt yêu cầu đặt phòng',
            subtitle: 'Module 4 — Phòng và đặt phòng',
            icon: Icons.fact_check_outlined,
          ),
        ),
        _ShellTab(
          label: 'Phòng',
          icon: Icons.meeting_room_outlined,
          activeIcon: Icons.meeting_room,
          page: _ModulePlaceholderView(
            title: 'Quản lý phòng học',
            subtitle: 'Module 4 — Phòng và đặt phòng',
            icon: Icons.meeting_room_outlined,
          ),
        ),
        _ShellTab(
          label: 'Thống kê',
          icon: Icons.bar_chart_outlined,
          activeIcon: Icons.bar_chart,
          page: _ModulePlaceholderView(
            title: 'Dashboard thống kê',
            subtitle: 'Module 5 — Gợi ý và thống kê',
            icon: Icons.bar_chart_outlined,
          ),
        ),
        _ShellTab(
          label: 'Cá nhân',
          icon: Icons.person_outline,
          activeIcon: Icons.person,
          page: _ModulePlaceholderView(
            title: 'Hồ sơ cá nhân',
            subtitle: 'Module 1 — Nền tảng và bảo mật (M1-10)',
            icon: Icons.person_outline,
          ),
        ),
      ];
    }

    return const [
      _ShellTab(
        label: 'Tìm bạn',
        icon: Icons.people_outline,
        activeIcon: Icons.people,
        page: _ModulePlaceholderView(
          title: 'Tìm bạn học phù hợp',
          subtitle: 'Module 2 — Matching',
          icon: Icons.people_outline,
        ),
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
        page: _ModulePlaceholderView(
          title: 'Phòng học và đặt phòng',
          subtitle: 'Module 4 — Phòng và đặt phòng',
          icon: Icons.meeting_room_outlined,
        ),
      ),
      _ShellTab(
        label: 'Thông báo',
        icon: Icons.notifications_outlined,
        activeIcon: Icons.notifications,
        page: _ModulePlaceholderView(
          title: 'Thông báo trong ứng dụng',
          subtitle: 'Module 3 — Nhóm và thông báo',
          icon: Icons.notifications_outlined,
        ),
      ),
      _ShellTab(
        label: 'Cá nhân',
        icon: Icons.person_outline,
        activeIcon: Icons.person,
        page: _ModulePlaceholderView(
          title: 'Hồ sơ học tập & giờ rảnh',
          subtitle: 'Module 1 — Nền tảng và bảo mật (M1-10)',
          icon: Icons.person_outline,
        ),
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

    return Scaffold(
      appBar: AppBar(
        title: Text(currentTab.label),
        actions: [
          IconButton(
            tooltip: themeVm.isDarkMode ? 'Giao diện sáng' : 'Giao diện tối',
            onPressed: themeVm.toggleTheme,
            icon: Icon(themeVm.isDarkMode ? Icons.light_mode : Icons.dark_mode),
          ),
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: authVm.logout,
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
          setState(() {
            _selectedIndex = index;
          });
        },
        items: tabs
            .map(
              (tab) => BottomNavigationBarItem(
                icon: Icon(tab.icon),
                activeIcon: Icon(tab.activeIcon),
                label: tab.label,
              ),
            )
            .toList(growable: false),
      ),
    );
  }
}

class _ShellTab {
  const _ShellTab({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.page,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Widget page;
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
