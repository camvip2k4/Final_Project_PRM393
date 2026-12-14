import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';
import 'repository.dart';

class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage();
  static const _storage = FlutterSecureStorage();
  static const _key = 'holafood-session';
  @override
  Future<void> initialize() async {}
  @override
  Future<String?> accessToken() => _storage.read(key: _key);
  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;
  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _key, value: persistSessionString);
  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}

class SessionController extends ChangeNotifier {
  SessionController(this.repository) {
    _subscription = repository.client.auth.onAuthStateChange.listen((event) {
      if (event.event == AuthChangeEvent.passwordRecovery) recovering = true;
      unawaited(refresh());
    });
    unawaited(refresh());
  }
  final Repository repository;
  StreamSubscription<AuthState>? _subscription;
  int _generation = 0;
  bool _disposed = false;
  Json? profile;
  bool loading = true;
  bool recovering = false;
  String? error;
  bool get signedIn => repository.userId != null;
  String get role => profile?['role'] as String? ?? 'customer';
  bool get active => signedIn && profile?['is_active'] == true;
  bool get isAdmin => signedIn && active && role == 'admin';
  bool get isOwner =>
      signedIn && active && (role == 'shop_owner' || role == 'admin');
  Future<void> refresh() async {
    final requestedUser = repository.userId;
    final requestGeneration = ++_generation;
    if (_disposed) return;
    if (profile?['id'] != requestedUser) profile = null;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await repository.profile();
      if (_disposed ||
          requestGeneration != _generation ||
          requestedUser != repository.userId) {
        return;
      }
      profile = result;
    } catch (_) {
      if (!_disposed && requestGeneration == _generation) {
        error = 'Không tải được hồ sơ. Kiểm tra kết nối rồi thử lại.';
      }
    } finally {
      if (!_disposed && requestGeneration == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> signOut() async {
    await repository.client.auth.signOut();
    profile = null;
    recovering = false;
    notifyListeners();
  }

  void startRecovery() {
    if (recovering) return;
    recovering = true;
    notifyListeners();
  }

  void finishRecovery() {
    recovering = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _subscription?.cancel();
    super.dispose();
  }
}
