import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/auth_state.dart';
import '../state/nav_state.dart';
import '../theme.dart';
import 'ai_tutor_screen.dart';
import 'home_screen.dart';
import 'resources_screen.dart';

/// Main window after login: navigation rail on the left, active screen on the right.
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavState>();
    final user = context.watch<AuthState>().user!;
    final wide = MediaQuery.of(context).size.width > 1100;

    return Scaffold(
      body: Row(children: [
        NavigationRail(
          extended: wide,
          selectedIndex: nav.index,
          onDestinationSelected: nav.go,
          leading: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppTheme.brand, AppTheme.accent]), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.school_rounded, color: Colors.white),
              ),
              if (wide) ...[const SizedBox(width: 12), const Text('StudFor', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))],
            ]),
          ),
          destinations: const [
            NavigationRailDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard_rounded), label: Text('Home')),
            NavigationRailDestination(icon: Icon(Icons.folder_open_outlined), selectedIcon: Icon(Icons.folder_rounded), label: Text('Resources')),
            NavigationRailDestination(icon: Icon(Icons.auto_awesome_outlined), selectedIcon: Icon(Icons.auto_awesome_rounded), label: Text('AI Tutor')),
          ],
          trailing: Expanded(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: PopupMenuButton<String>(
                  tooltip: user.fullName,
                  offset: const Offset(60, -60),
                  onSelected: (v) { if (v == 'logout') context.read<AuthState>().logout(); },
                  itemBuilder: (_) => [
                    PopupMenuItem(enabled: false, child: Text('${user.fullName}\n${user.email}', style: const TextStyle(color: Colors.black87))),
                    const PopupMenuDivider(),
                    const PopupMenuItem(value: 'logout', child: Row(children: [Icon(Icons.logout, size: 18), SizedBox(width: 10), Text('Sign out')])),
                  ],
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    CircleAvatar(backgroundColor: AppTheme.brand.withAlpha(30), foregroundColor: AppTheme.brand, child: Text(user.initials, style: const TextStyle(fontWeight: FontWeight.w700))),
                    if (wide) ...[const SizedBox(width: 10), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(user.fullName.split(' ').first, style: const TextStyle(fontWeight: FontWeight.w600)), Text(user.primaryRole, style: TextStyle(fontSize: 12, color: Colors.black.withAlpha(120)))]), const SizedBox(width: 8)],
                  ]),
                ),
              ),
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        // IndexedStack keeps each screen's state (e.g. the open chat) when switching tabs.
        Expanded(child: IndexedStack(index: nav.index, children: const [HomeScreen(), ResourcesScreen(), AiTutorScreen()])),
      ]),
    );
  }
}
