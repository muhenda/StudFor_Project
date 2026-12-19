import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart';
import '../models/models.dart';
import '../state/nav_state.dart';
import '../theme.dart';
import 'common.dart';

/// Opens the resource detail dialog. Loads fresh data from GET /resources/{id}
/// (so the server's permission check runs every time).
Future<void> showResourceDetail(BuildContext context, int id) =>
    showDialog(context: context, builder: (_) => _ResourceDetail(id: id, services: context.read<Services>(), nav: context.read<NavState>()));

class _ResourceDetail extends StatefulWidget {
  final int id;
  final Services services;
  final NavState nav;
  const _ResourceDetail({required this.id, required this.services, required this.nav});
  @override
  State<_ResourceDetail> createState() => _ResourceDetailState();
}

class _ResourceDetailState extends State<_ResourceDetail> {
  StudyResource? _r;
  String? _error;
  bool _downloading = false;
  double? _progress;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _error = null; _r = null; });
    try {
      final r = await widget.services.resources.detail(widget.id);
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _toggleBookmark() async {
    final r = _r!;
    setState(() => _r = r.copyWith(bookmarked: !r.bookmarked)); // optimistic update
    try {
      await widget.services.resources.setBookmark(r.id, !r.bookmarked);
    } catch (e) {
      if (mounted) { setState(() => _r = r); showSnack(context, errorText(e), error: true); }
    }
  }

  Future<void> _download() async {
    setState(() { _downloading = true; _progress = null; });
    try {
      final path = await widget.services.resources.download(_r!, onProgress: (got, total) {
        if (total > 0 && mounted) setState(() => _progress = got / total);
      });
      if (!mounted) return;
      if (kIsWeb) {
        showSnack(context, path);
        final uri = Uri.tryParse(path);
        if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      } else {
        showSnack(context, 'Saved to $path');
        await launchUrl(Uri.file(path)); // open with the default app
      }
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 640),
        child: _error != null
            ? Padding(padding: const EdgeInsets.all(24), child: StateMessage(icon: Icons.lock_outline, title: 'Cannot open this resource', subtitle: _error, actionLabel: 'Try again', onAction: _load))
            : _r == null
                ? const SizedBox(height: 240, child: Center(child: CircularProgressIndicator()))
                : _content(_r!),
      ),
    );
  }

  Widget _content(StudyResource r) {
    final t = TypeStyle.of(r.type);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 24, 12, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: t.color.withAlpha(28), borderRadius: BorderRadius.circular(14)), child: Icon(t.icon, color: t.color, size: 28)),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, children: [
              Pill(t.label, t.color),
              Pill(r.subject, AppTheme.brand),
              if (r.level.isNotEmpty) Pill(r.level, Colors.blueGrey),
              Pill(r.visibility, r.visibility == 'public' ? Colors.green : Colors.orange, icon: r.visibility == 'public' ? Icons.public : Icons.lock_outline),
            ]),
          ])),
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ]),
      ),
      const SizedBox(height: 14),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Added by ${r.uploadedBy} on ${formatDate(r.createdAt)}${r.hasFile ? '  ·  ${r.originalName} (${formatBytes(r.sizeBytes)})' : ''}', style: TextStyle(color: Colors.black.withAlpha(130))),
            if (r.description.isNotEmpty) ...[const SizedBox(height: 14), Text(r.description, style: const TextStyle(fontSize: 15, height: 1.5))],
            if (r.bodyText != null && r.bodyText!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(width: double.infinity, padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: const Color(0xFFF7F8FC), borderRadius: BorderRadius.circular(14)), child: SelectableText(r.bodyText!, style: const TextStyle(height: 1.6, fontSize: 15))),
            ],
          ]),
        ),
      ),
      if (_downloading) Padding(padding: const EdgeInsets.fromLTRB(28, 14, 28, 0), child: LinearProgressIndicator(value: _progress)),
      Padding(
        padding: const EdgeInsets.all(24),
        child: Row(children: [
          OutlinedButton.icon(onPressed: _toggleBookmark, icon: Icon(r.bookmarked ? Icons.bookmark : Icons.bookmark_border), label: Text(r.bookmarked ? 'Saved' : 'Save')),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: () { Navigator.pop(context); widget.nav.askAiAbout(r); },
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Ask AI tutor'),
          ),
          const Spacer(),
          if (r.hasFile) FilledButton.icon(onPressed: _downloading ? null : _download, icon: const Icon(Icons.download_rounded), label: Text(kIsWeb ? 'Open file' : 'Download & open')),
        ]),
      ),
    ]);
  }
}
