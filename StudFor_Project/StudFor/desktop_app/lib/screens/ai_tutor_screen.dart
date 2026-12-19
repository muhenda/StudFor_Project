import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../models/models.dart';
import '../state/nav_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// AI Tutor: conversation list on the left, chat on the right.
/// Flutter -> POST /ai/chat -> PHP -> AI service -> PHP -> Flutter (the model is never called directly).
class AiTutorScreen extends StatefulWidget {
  const AiTutorScreen({super.key});
  @override
  State<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends State<AiTutorScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Conversation> _convs = [];
  List<ChatMessage> _messages = [];
  int? _convId;
  bool _sending = false, _loadingConvs = true;
  String? _error;

  static const _suggestions = ['Explain the quadratic formula', 'Summarise the OSI model', 'Give me a quiz on Newton\'s laws', 'How do I study more effectively?'];

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    try {
      final c = await context.read<Services>().ai.conversations();
      if (mounted) setState(() { _convs = c; _loadingConvs = false; });
    } catch (e) {
      if (mounted) setState(() { _loadingConvs = false; _error = errorText(e); });
    }
  }

  Future<void> _open(Conversation c) async {
    setState(() { _convId = c.id; _messages = []; _error = null; });
    try {
      final m = await context.read<Services>().ai.messages(c.id);
      if (mounted) setState(() => _messages = m);
      _scrollDown();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  void _newChat() => setState(() { _convId = null; _messages = []; _error = null; });

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    final nav = context.read<NavState>();
    setState(() { _messages = [..._messages, ChatMessage(role: 'user', content: text)]; _sending = true; _error = null; _input.clear(); });
    _scrollDown();
    try {
      final r = await context.read<Services>().ai.chat(text, conversationId: _convId, resourceId: nav.aiFocus?.id);
      if (!mounted) return;
      final isNew = _convId == null;
      setState(() { _convId = r.conversationId; _messages = [..._messages, r.answer]; });
      if (isNew) _loadConversations();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e)); // shown with a Retry; the chat does not crash
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollDown();
    }
  }

  void _scrollDown() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent + 120, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavState>();
    return Row(children: [
      // ---- history panel ----
      SizedBox(
        width: 270,
        child: Container(
          color: Colors.white,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _newChat, icon: const Icon(Icons.add), label: const Text('New chat'))),
            ),
            Expanded(
              child: _loadingConvs
                  ? const Center(child: CircularProgressIndicator())
                  : _convs.isEmpty
                      ? Center(child: Text('No chats yet', style: TextStyle(color: Colors.black.withAlpha(120))))
                      : ListView(children: [
                          for (final c in _convs)
                            ListTile(
                              dense: true,
                              selected: c.id == _convId,
                              selectedTileColor: AppTheme.brand.withAlpha(20),
                              leading: const Icon(Icons.chat_bubble_outline, size: 18),
                              title: Text(c.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                              onTap: () => _open(c),
                            ),
                        ]),
            ),
          ]),
        ),
      ),
      const VerticalDivider(width: 1),
      // ---- chat ----
      Expanded(
        child: Column(children: [
          if (nav.aiFocus != null)
            Container(
              width: double.infinity,
              color: AppTheme.brand.withAlpha(16),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              child: Row(children: [
                const Icon(Icons.menu_book_rounded, size: 18, color: AppTheme.brand),
                const SizedBox(width: 10),
                Expanded(child: Text('Focused on: ${nav.aiFocus!.title}', style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.brand))),
                TextButton(onPressed: nav.clearFocus, child: const Text('Clear')),
              ]),
            ),
          Expanded(child: _messages.isEmpty && !_sending ? _welcome() : _chatList()),
          if (_error != null)
            Container(
              margin: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(10)),
              child: Row(children: [Icon(Icons.error_outline, color: Colors.red.shade700, size: 18), const SizedBox(width: 10), Expanded(child: Text(_error!, style: TextStyle(color: Colors.red.shade900)))]),
            ),
          _composer(),
        ]),
      ),
    ]);
  }

  Widget _welcome() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppTheme.brand, AppTheme.accent]), shape: BoxShape.circle),
                child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 34),
              ),
              const SizedBox(height: 18),
              Text('Ask your AI tutor', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('It can use your study resources to explain topics step by step.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black.withAlpha(140))),
              const SizedBox(height: 24),
              Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                for (final s in _suggestions) ActionChip(label: Text(s), onPressed: () => _send(s), backgroundColor: Colors.white),
              ]),
            ]),
          ),
        ),
      );

  Widget _chatList() => ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
        itemCount: _messages.length + (_sending ? 1 : 0),
        itemBuilder: (_, i) => i == _messages.length ? const _TypingBubble() : _Bubble(_messages[i]),
      );

  Widget _composer() => Container(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: TextField(
              controller: _input,
              minLines: 1,
              maxLines: 5,
              maxLength: 2000,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: const InputDecoration(hintText: 'Ask a question about your studies…', counterText: ''),
            ),
          ),
          const SizedBox(width: 12),
          IconButton.filled(
            iconSize: 24,
            padding: const EdgeInsets.all(14),
            onPressed: _sending ? null : _send,
            icon: _sending ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : const Icon(Icons.send_rounded),
          ),
        ]),
      );
}

class _Bubble extends StatelessWidget {
  final ChatMessage m;
  const _Bubble(this.m);

  @override
  Widget build(BuildContext context) {
    final user = m.isUser;
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 640),
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: user ? AppTheme.brand : Colors.white,
          borderRadius: BorderRadius.only(topLeft: const Radius.circular(18), topRight: const Radius.circular(18), bottomLeft: Radius.circular(user ? 18 : 4), bottomRight: Radius.circular(user ? 4 : 18)),
          border: user ? null : Border.all(color: Colors.black.withAlpha(15)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SelectableText(m.content, style: TextStyle(color: user ? Colors.white : Colors.black87, height: 1.5, fontSize: 15)),
          if (m.sources.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final s in m.sources) Pill(s, AppTheme.brand, icon: Icons.menu_book_rounded)]),
          ],
        ]),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.black.withAlpha(15))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 12),
            Text('Tutor is thinking…', style: TextStyle(color: Colors.black.withAlpha(140))),
          ]),
        ),
      );
}
