import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../core/repositories.dart';
import '../core/token_store.dart';
import '../models/models.dart';

enum AuthStatus { unknown, signedOut, signedIn }

/// Holds the login session for the whole app.
class AuthState extends ChangeNotifier {
  final AuthRepository repo;
  final TokenStore tokens;
  AuthStatus status = AuthStatus.unknown;
  AppUser? user;
  String? notice; // e.g. "Session expired"

  AuthState(this.repo, this.tokens);

  /// Called at startup: if a saved token is still valid, skip the login screen.
  Future<void> restore() async {
    try {
      if (await tokens.read() != null) {
        user = await repo.me();
        status = AuthStatus.signedIn;
      } else {
        status = AuthStatus.signedOut;
      }
    } on ApiException {
      await tokens.clear();
      status = AuthStatus.signedOut;
    }
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final r = await repo.login(email.trim(), password);
    await _start(r.token, r.user);
  }

  Future<void> register(String name, String email, String password) async {
    final r = await repo.register(name.trim(), email.trim(), password);
    await _start(r.token, r.user);
  }

  Future<void> _start(String token, AppUser u) async {
    await tokens.save(token);
    user = u;
    notice = null;
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  Future<void> logout() async {
    try { await repo.logout(); } catch (_) {/* token may already be invalid; still sign out locally */}
    await _clear();
  }

  /// Wired to ApiClient.onUnauthorized - the server says our token expired.
  Future<void> sessionExpired() async {
    if (status != AuthStatus.signedIn) return;
    notice = 'Your session expired. Please sign in again.';
    await _clear();
  }

  Future<void> _clear() async {
    await tokens.clear();
    user = null;
    status = AuthStatus.signedOut;
    notifyListeners();
  }
}
