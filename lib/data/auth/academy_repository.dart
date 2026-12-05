import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class AcademyRepository {
  Future<void> signIn(String email, String password);
  Future<Map<String, dynamic>> currentProfile();
  Future<void> signOut();
}

class SupabaseAcademyRepository implements AcademyRepository {
  SupabaseAcademyRepository(this.client);
  final SupabaseClient client;

  @override
  Future<void> signIn(String email, String password) async {
    await client.auth.signInWithPassword(email: email, password: password);
  }

  @override
  Future<Map<String, dynamic>> currentProfile() async {
    final user = client.auth.currentUser;
    if (user == null) throw const AuthException('Please sign in again.');
    final row = await client
        .from('profiles')
        .select(
          'academy_id, role, full_name, email, is_active, academy:academies(name,logo_url)',
        )
        .eq('id', user.id)
        .single();
    if (row['is_active'] != true) {
      await signOut();
      throw const AuthException('This account is inactive.');
    }
    return row;
  }

  @override
  Future<void> signOut() => client.auth.signOut();
}
