import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../state/auth_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Sign-in / create-account screen. Talks to POST /auth/login and /auth/register.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _register = false, _busy = false, _hide = true;
  String? _error;
  String? _serverStatus; // null = checking

  @override
  void initState() {
    super.initState();
    _checkServer();
  }

  Future<void> _checkServer() async {
    setState(() => _serverStatus = null);
    try {
      final h = await context.read<Services>().auth.health();
      if (mounted) setState(() => _serverStatus = h['status'] == 'healthy' ? 'online' : 'degraded');
    } catch (_) {
      if (mounted) setState(() => _serverStatus = 'offline');
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    final auth = context.read<AuthState>();
    try {
      _register ? await auth.register(_name.text, _email.text, _pass.text) : await auth.login(_email.text, _pass.text);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notice = context.watch<AuthState>().notice;
    return Scaffold(
      body: Row(children: [
        // ---- brand panel (hidden on narrow windows) ----
        if (MediaQuery.of(context).size.width > 900)
          Expanded(
            flex: 5,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3730A3), AppTheme.brand, Color(0xFF0891B2)]),
              ),
              padding: const EdgeInsets.all(56),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white.withAlpha(40), borderRadius: BorderRadius.circular(18)),
                  child: const Icon(Icons.school_rounded, color: Colors.white, size: 38),
                ),
                const SizedBox(height: 28),
                const Text('StudFor', style: TextStyle(color: Colors.white, fontSize: 46, fontWeight: FontWeight.w800, letterSpacing: -1)),
                const SizedBox(height: 10),
                Text('Your study library and AI tutor,\nall in one place.', style: TextStyle(color: Colors.white.withAlpha(220), fontSize: 20, height: 1.4)),
                const SizedBox(height: 40),
                for (final f in const [
                  (Icons.folder_copy_rounded, 'Notes, PDFs, images and videos'),
                  (Icons.auto_awesome_rounded, 'AI tutor that reads your materials'),
                  (Icons.lock_rounded, 'Private files, protected by permissions'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(children: [Icon(f.$1, color: Colors.white.withAlpha(230), size: 20), const SizedBox(width: 12), Text(f.$2, style: TextStyle(color: Colors.white.withAlpha(230), fontSize: 15))]),
                  ),
              ]),
            ),
          ),
        // ---- form ----
        Expanded(
          flex: 4,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Form(
                  key: _form,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(_register ? 'Create your account' : 'Welcome back', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(_register ? 'Join StudFor as a student.' : 'Sign in to continue studying.', style: TextStyle(color: Colors.black.withAlpha(140))),
                    const SizedBox(height: 22),
                    if (notice != null) _Banner(notice, Colors.orange),
                    if (_error != null) _Banner(_error!, Colors.red),
                    if (_register) ...[
                      TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline)),
                          validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your name' : null),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                        validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _pass,
                      obscureText: _hide,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        helperText: _register ? 'At least 8 characters with a letter and a digit' : null,
                        suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setState(() => _hide = !_hide)),
                      ),
                      validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                    ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : Text(_register ? 'Create account' : 'Sign in'),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => setState(() { _register = !_register; _error = null; }),
                      child: Text(_register ? 'I already have an account' : 'New here? Create an account'),
                    ),
                    if (!_register)
                      TextButton.icon(
                        icon: const Icon(Icons.bolt, size: 18),
                        label: const Text('Fill demo student login'),
                        onPressed: () => setState(() { _email.text = 'student@studfor.test'; _pass.text = 'Passw0rd!'; }),
                      ),
                    const SizedBox(height: 16),
                    _ServerChip(status: _serverStatus, onRetry: _checkServer),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Banner extends StatelessWidget {
  final String text;
  final MaterialColor color;
  const _Banner(this.text, this.color);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color.shade50, borderRadius: BorderRadius.circular(10), border: Border.all(color: color.shade200)),
        child: Row(children: [Icon(Icons.info_outline, size: 18, color: color.shade700), const SizedBox(width: 10), Expanded(child: Text(text, style: TextStyle(color: color.shade900)))]),
      );
}

class _ServerChip extends StatelessWidget {
  final String? status;
  final VoidCallback onRetry;
  const _ServerChip({required this.status, required this.onRetry});
  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      null => ('Checking server…', Colors.grey),
      'online' => ('Server online', Colors.green),
      'degraded' => ('Server up, database unavailable', Colors.orange),
      _ => ('Server unreachable', Colors.red),
    };
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Pill(label, color, icon: Icons.circle),
      if (status == 'offline' || status == 'degraded') TextButton(onPressed: onRetry, child: const Text('Retry')),
    ]);
  }
}
