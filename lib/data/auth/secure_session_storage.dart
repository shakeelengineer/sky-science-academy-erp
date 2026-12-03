import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase's default Flutter session adapter stores tokens in preferences.
/// Keep mobile refresh/access tokens in the platform secure storage instead.
class SecureSupabaseSessionStorage extends LocalStorage {
  SecureSupabaseSessionStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'skypro.supabase.session.v1';
  final FlutterSecureStorage _storage;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => (await accessToken()) != null;

  @override
  Future<String?> accessToken() async {
    final session = await _storage.read(key: _key);
    if (session == null) return null;
    try {
      final decoded = jsonDecode(session) as Map<String, dynamic>;
      return decoded['access_token'] as String?;
    } on FormatException {
      await removePersistedSession();
      return null;
    } on TypeError {
      await removePersistedSession();
      return null;
    }
  }

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}
