import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../models/models.dart';
import '../state/auth_state.dart';
import '../state/nav_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/resource_detail.dart';

/// Dashboard: greeting, quick stats, system status and the newest resources.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_HomeData> _load() async {
    final s = context.read<Services>();
    final all = await s.resources.list();
    final saved = await s.resources.list(bookmarked: true);
    final chats = await s.ai.conversations();
    Map<String, dynamic>? health;
    try { health = await s.auth.health(); } catch (_) {}
    return _HomeData(all, saved.total, chats.length, health);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthState>().user!;
    final hour = DateTime.now().hour;
    final greet = hour < 12 ? 'Good morning' : hour < 18 ? 'Good afternoon' : 'Good evening';

    return FutureBuilder<_HomeData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return StateMessage(icon: Icons.cloud_off_rounded, title: 'Could not load your dashboard', subtitle: errorText(snap.error!), onAction: _reload);
        final d = snap.data!;
        return ListView(padding: const EdgeInsets.all(32), children: [
          Text('$greet, ${user.fullName.split(' ').first} 👋', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Here is what is happening in your study space.', style: TextStyle(color: Colors.black.withAlpha(140))),
          const SizedBox(height: 24),
          Wrap(spacing: 16, runSpacing: 16, children: [
            _StatCard(Icons.folder_rounded, 'Resources available', '${d.all.total}', AppTheme.brand, () => context.read<NavState>().go(1)),
            _StatCard(Icons.bookmark_rounded, 'Saved by you', '${d.saved}', const Color(0xFFF5A524), () => context.read<NavState>().go(1)),
            _StatCard(Icons.chat_bubble_rounded, 'AI conversations', '${d.chats}', const Color(0xFF12A594), () => context.read<NavState>().go(2)),
            _StatusCard(d.health),
          ]),
          const SizedBox(height: 32),
          Row(children: [
            Text('Recently added', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const Spacer(),
            TextButton(onPressed: () => context.read<NavState>().go(1), child: const Text('Browse all')),
          ]),
          const SizedBox(height: 8),
          if (d.all.items.isEmpty)
            const AppCard(child: Padding(padding: EdgeInsets.all(28), child: Text('No resources yet. Open the Resources tab to add one.')))
          else
            AppCard(
              child: Column(children: [
                for (final (i, r) in d.all.items.take(5).indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _RecentTile(r, onChanged: _reload),
                ],
              ]),
            ),
        ]);
      },
    );
  }
}

class _HomeData {
  final PagedResources all;
  final int saved;
  final int chats;
  final Map<String, dynamic>? health;
  _HomeData(this.all, this.saved, this.chats, this.health);
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color color;
  final VoidCallback onTap;
  const _StatCard(this.icon, this.label, this.value, this.color, this.onTap);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 230,
        child: AppCard(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withAlpha(28), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color)),
                const SizedBox(height: 16),
                Text(value, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
                Text(label, style: TextStyle(color: Colors.black.withAlpha(140))),
              ]),
            ),
          ),
        ),
      );
}

/// Shows which backend parts are active - handy while following the guide's test stages.
class _StatusCard extends StatelessWidget {
  final Map<String, dynamic>? health;
  const _StatusCard(this.health);

  @override
  Widget build(BuildContext context) {
    final ok = health?['status'] == 'healthy';
    return SizedBox(
      width: 230,
      child: AppCard(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Pill(ok ? 'All systems go' : 'Degraded', ok ? Colors.green : Colors.orange, icon: Icons.circle),
            const SizedBox(height: 14),
            _row('Database', health?['database'] ?? 'unknown'),
            _row('File storage', health?['storage'] ?? 'unknown'),
            _row('AI engine', health?['ai'] ?? 'unknown'),
          ]),
        ),
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [Text(k, style: TextStyle(color: Colors.black.withAlpha(140))), const Spacer(), Text(v, style: const TextStyle(fontWeight: FontWeight.w600))]),
      );
}

class _RecentTile extends StatelessWidget {
  final StudyResource r;
  final VoidCallback onChanged;
  const _RecentTile(this.r, {required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final t = TypeStyle.of(r.type);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: t.color.withAlpha(28), borderRadius: BorderRadius.circular(12)), child: Icon(t.icon, color: t.color)),
      title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('${r.subject} · ${r.uploadedBy} · ${formatDate(r.createdAt)}'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async { await showResourceDetail(context, r.id); onChanged(); },
    );
  }
}
