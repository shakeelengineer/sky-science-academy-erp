import 'package:supabase_flutter/supabase_flutter.dart';

class AcademyInfo {
  const AcademyInfo({required this.id, required this.name, this.logoUrl});
  final String id;
  final String name;
  final String? logoUrl;
}

abstract interface class AcademyRepository {
  Future<AcademyInfo?> findByCode(String code);
  Future<void> signIn(String email, String password);
  Future<Map<String, dynamic>> currentProfile();
  Future<void> signOut();
}

class SupabaseAcademyRepository implements AcademyRepository {
  SupabaseAcademyRepository(this.client);
  final SupabaseClient client;

  @override
  Future<AcademyInfo?> findByCode(String code) async {
    final row = await client.rpc('get_academy_by_code', params: {'p_code': code})
        .maybeSingle();
    if (row == null) return null;
    return AcademyInfo(
      id: row['id'] as String,
      name: row['name'] as String,
      logoUrl: row['logo_url'] as String?,
    );
  }

  @override
  Future<void> signIn(String email, String password) async {
    await client.auth.signInWithPassword(email: email, password: password);
  }

  @override
  Future<Map<String, dynamic>> currentProfile() async {
    final user = client.auth.currentUser;
    if (user == null) throw const AuthException('Please sign in again.');
    final row = await client.from('profiles').select('academy_id, role, full_name, is_active').eq('id', user.id).single();
    if (row['is_active'] != true) {
      await signOut();
      throw const AuthException('This account is inactive.');
    }
    return row;
  }

  @override
  Future<void> signOut() => client.auth.signOut();
}
