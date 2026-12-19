import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/resource_detail.dart';
import '../widgets/upload_dialog.dart';

/// Resource library: search, filters, responsive grid, pagination.
/// Shows loading, empty, success and error states (guide 7.3 step 21).
class ResourcesScreen extends StatefulWidget {
  const ResourcesScreen({super.key});
  @override
  State<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends State<ResourcesScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<Subject> _subjects = [];
  int? _subjectId;
  String? _type;
  bool _savedOnly = false;
  int _page = 1;

  bool _loading = true;
  String? _error;
  PagedResources? _data;

  @override
  void initState() {
    super.initState();
    _loadSubjects();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadSubjects() async {
    try {
      final s = await context.read<Services>().resources.subjects();
      if (mounted) setState(() => _subjects = s);
    } catch (_) {/* filter just stays empty; the list itself shows errors */}
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final d = await context.read<Services>().resources.list(
            q: _search.text.trim(), subjectId: _subjectId, type: _type, bookmarked: _savedOnly, page: _page);
      if (mounted) setState(() => _data = d);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _refilter(VoidCallback change) {
    setState(() { change(); _page = 1; });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Resources', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800))),
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Add resource'),
            onPressed: () async {
              final added = await showUploadDialog(context, _subjects);
              if (added == true) _refilter(() {});
            },
          ),
        ]),
        const SizedBox(height: 18),
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 340,
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'Search by title or description',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: () { _search.clear(); _refilter(() {}); }),
              ),
              onChanged: (_) {
                _debounce?.cancel(); // wait until the user stops typing
                _debounce = Timer(const Duration(milliseconds: 400), () => _refilter(() {}));
              },
            ),
          ),
          _dropdown<int?>('Subject', _subjectId, [const DropdownMenuItem(value: null, child: Text('All subjects')), ..._subjects.map((s) => DropdownMenuItem(value: s.id, child: Text(s.label)))], (v) => _refilter(() => _subjectId = v)),
          _dropdown<String?>('Type', _type, const [
            DropdownMenuItem(value: null, child: Text('All types')),
            DropdownMenuItem(value: 'pdf', child: Text('PDF')),
            DropdownMenuItem(value: 'note', child: Text('Notes')),
            DropdownMenuItem(value: 'image', child: Text('Images')),
            DropdownMenuItem(value: 'video', child: Text('Videos')),
          ], (v) => _refilter(() => _type = v)),
          FilterChip(
            avatar: Icon(_savedOnly ? Icons.bookmark : Icons.bookmark_border, size: 18),
            label: const Text('Saved only'),
            selected: _savedOnly,
            onSelected: (v) => _refilter(() => _savedOnly = v),
          ),
        ]),
        const SizedBox(height: 20),
        Expanded(child: _body()),
        if (_data != null && _data!.pages > 1) _pager(),
      ]),
    );
  }

  Widget _dropdown<T>(String hint, T value, List<DropdownMenuItem<T>> items, ValueChanged<T?> onChanged) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.black.withAlpha(20))),
        child: DropdownButtonHideUnderline(child: DropdownButton<T>(value: value, hint: Text(hint), items: items, onChanged: onChanged, borderRadius: BorderRadius.circular(12))),
      );

  Widget _body() {
    if (_loading && _data == null) return const Center(child: CircularProgressIndicator());
    if (_error != null) return StateMessage(icon: Icons.cloud_off_rounded, title: 'Could not load resources', subtitle: _error, onAction: _load);
    final items = _data?.items ?? [];
    if (items.isEmpty) {
      return StateMessage(
        icon: Icons.search_off_rounded,
        title: 'No resources found',
        subtitle: _savedOnly ? 'You have not saved anything yet.' : 'Try a different search or filter, or add a new resource.',
      );
    }
    return Stack(children: [
      GridView.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 360, mainAxisExtent: 196, crossAxisSpacing: 16, mainAxisSpacing: 16),
        itemCount: items.length,
        itemBuilder: (_, i) => _ResourceCard(items[i], onClosed: _load),
      ),
      if (_loading) const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator()),
    ]);
  }

  Widget _pager() => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(onPressed: _page > 1 ? () { setState(() => _page--); _load(); } : null, icon: const Icon(Icons.chevron_left)),
          Text('Page ${_data!.page} of ${_data!.pages}  ·  ${_data!.total} resources'),
          IconButton(onPressed: _page < _data!.pages ? () { setState(() => _page++); _load(); } : null, icon: const Icon(Icons.chevron_right)),
        ]),
      );
}

class _ResourceCard extends StatelessWidget {
  final StudyResource r;
  final VoidCallback onClosed;
  const _ResourceCard(this.r, {required this.onClosed});

  @override
  Widget build(BuildContext context) {
    final t = TypeStyle.of(r.type);
    return AppCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async { await showResourceDetail(context, r.id); onClosed(); },
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: t.color.withAlpha(28), borderRadius: BorderRadius.circular(12)), child: Icon(t.icon, color: t.color, size: 22)),
              const Spacer(),
              if (r.bookmarked) const Icon(Icons.bookmark, color: Color(0xFFF5A524), size: 22),
              if (r.visibility != 'public') Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.lock_outline, size: 18, color: Colors.black.withAlpha(110))),
            ]),
            const SizedBox(height: 12),
            Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.25)),
            const SizedBox(height: 4),
            Expanded(child: Text(r.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.black.withAlpha(130), height: 1.35))),
            Row(children: [
              Pill(r.subject, AppTheme.brand),
              const Spacer(),
              Text(formatDate(r.createdAt), style: TextStyle(fontSize: 12, color: Colors.black.withAlpha(110))),
            ]),
          ]),
        ),
      ),
    );
  }
}
