import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'config.dart';
import 'core/api_client.dart';
import 'core/repositories.dart';
import 'core/token_store.dart';
import 'screens/app_shell.dart';
import 'screens/login_screen.dart';
import 'state/auth_state.dart';
import 'state/nav_state.dart';
import 'theme.dart';

/// Bundles the single ApiClient and the repositories built on it, so any widget can
/// reach them with `context.read<Services>()`. The UI only talks to the PHP API through these.
class Services {
  final ApiClient api;
  final AuthRepository auth;
  final ResourceRepository resources;
  final AiRepository ai;

  Services(this.api)
      : auth = AuthRepository(api),
        resources = ResourceRepository(api),
        ai = AiRepository(api);
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StudForApp());
}

class StudForApp extends StatefulWidget {
  const StudForApp({super.key});
  @override
  State<StudForApp> createState() => _StudForAppState();
}

class _StudForAppState extends State<StudForApp> {
  late final TokenStore _tokens;
  late final ApiClient _api;
  late final Services _services;
  late final AuthState _auth;

  @override
  void initState() {
    super.initState();
    _tokens = TokenStore();
    _api = ApiClient(_tokens);
    _services = Services(_api);
    _auth = AuthState(_services.auth, _tokens);
    _api.onUnauthorized = _auth.sessionExpired; // expired token => back to the login screen
    _auth.restore();                            // auto sign-in if a valid token is saved
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<Services>.value(value: _services),
        ChangeNotifierProvider<AuthState>.value(value: _auth),
        ChangeNotifierProvider<NavState>(create: (_) => NavState()),
      ],
      child: MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: Consumer<AuthState>(
          builder: (context, auth, _) {
            switch (auth.status) {
              case AuthStatus.unknown:
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              case AuthStatus.signedOut:
                return const LoginScreen();
              case AuthStatus.signedIn:
                return const AppShell();
            }
          },
        ),
      ),
    );
  }
}
