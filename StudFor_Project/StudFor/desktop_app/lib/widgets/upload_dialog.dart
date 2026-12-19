import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../models/models.dart';
import '../state/auth_state.dart';
import 'common.dart';

/// Returns true when something was added. Two modes: upload a file (multipart) or write a note (JSON).
Future<bool?> showUploadDialog(BuildContext context, List<Subject> subjects) =>
    showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => _UploadDialog(subjects: subjects));

class _UploadDialog extends StatefulWidget {
  final List<Subject> subjects;
  const _UploadDialog({required this.subjects});
  @override
  State<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends State<_UploadDialog> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _body = TextEditingController();
  bool _fileMode = true, _busy = false;
  String? _path, _fileName, _error;
  int? _subjectId;
  String _visibility = 'private';
  double? _progress;

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'mp4', 'txt']);
    final f = r?.files.single;
    if (f?.path == null) return;
    setState(() {
      _path = f!.path;
      _fileName = f.name;
      if (_title.text.isEmpty) _title.text = f.name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll('_', ' ');
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_fileMode && _path == null) { setState(() => _error = 'Please choose a file first.'); return; }
    setState(() { _busy = true; _error = null; });
    final repo = context.read<Services>().resources;
    try {
      if (_fileMode) {
        await repo.upload(
          filePath: _path!, title: _title.text.trim(), description: _desc.text.trim(),
          subjectId: _subjectId, visibility: _visibility,
          onProgress: (sent, total) { if (total > 0 && mounted) setState(() => _progress = sent / total); },
        );
      } else {
        await repo.createNote(title: _title.text.trim(), body: _body.text.trim(), description: _desc.text.trim(), subjectId: _subjectId, visibility: _visibility);
      }
      if (mounted) { Navigator.pop(context, true); showSnack(context, 'Resource added'); }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canShare = context.watch<AuthState>().user!.canShare;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Add a resource', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                segments: const [ButtonSegment(value: true, icon: Icon(Icons.upload_file), label: Text('Upload file')), ButtonSegment(value: false, icon: Icon(Icons.edit_note), label: Text('Write a note'))],
                selected: {_fileMode},
                onSelectionChanged: _busy ? null : (s) => setState(() => _fileMode = s.first),
              ),
              const SizedBox(height: 18),
              if (_error != null)
                Container(margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(10)), child: Text(_error!, style: TextStyle(color: Colors.red.shade900))),
              if (_fileMode) ...[
                OutlinedButton.icon(onPressed: _busy ? null : _pick, icon: const Icon(Icons.attach_file), label: Text(_fileName ?? 'Choose PDF, image, video or text file…')),
                const SizedBox(height: 14),
              ],
              TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Title'), validator: (v) => (v == null || v.trim().length < 3) ? 'At least 3 characters' : null),
              const SizedBox(height: 14),
              TextFormField(controller: _desc, maxLines: 2, decoration: const InputDecoration(labelText: 'Description (optional)')),
              if (!_fileMode) ...[
                const SizedBox(height: 14),
                TextFormField(controller: _body, maxLines: 7, decoration: const InputDecoration(labelText: 'Note content', alignLabelWithHint: true), validator: (v) => (v == null || v.trim().isEmpty) ? 'Write something' : null),
              ],
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _subjectId,
                    decoration: const InputDecoration(labelText: 'Subject'),
                    items: [const DropdownMenuItem(value: null, child: Text('None')), ...widget.subjects.map((s) => DropdownMenuItem(value: s.id, child: Text(s.label, overflow: TextOverflow.ellipsis)))],
                    onChanged: (v) => setState(() => _subjectId = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _visibility,
                    decoration: InputDecoration(labelText: 'Who can see it', helperText: canShare ? null : 'Students can add private items'),
                    items: [
                      const DropdownMenuItem(value: 'private', child: Text('Only me')),
                      if (canShare) const DropdownMenuItem(value: 'public', child: Text('Everyone')),
                    ],
                    onChanged: (v) => setState(() => _visibility = v ?? 'private'),
                  ),
                ),
              ]),
              if (_busy && _fileMode) Padding(padding: const EdgeInsets.only(top: 16), child: LinearProgressIndicator(value: _progress)),
              const SizedBox(height: 22),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
                const SizedBox(width: 8),
                FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save')),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
