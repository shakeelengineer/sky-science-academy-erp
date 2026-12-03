import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'academy_code_gate.dart';
import 'academy_repository.dart';

class SupabaseHomeRouter extends StatefulWidget {
  const SupabaseHomeRouter({super.key});

  @override
  State<SupabaseHomeRouter> createState() => _SupabaseHomeRouterState();
}

class _SupabaseHomeRouterState extends State<SupabaseHomeRouter> {
  late final Future<Widget> initialRoute = _resolveInitialRoute();

  Future<Widget> _resolveInitialRoute() async {
    final client = Supabase.instance.client;
    if (client.auth.currentSession == null) return const AcademyCodeGate();
    try {
      final profile = await SupabaseAcademyRepository(client).currentProfile();
      return RoleHome(
        role: profile['role'] as String,
        academyId: profile['academy_id'] as String,
      );
    } catch (_) {
      await client.auth.signOut();
      return const AcademyCodeGate();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Widget>(
    future: initialRoute,
    builder: (context, snapshot) => snapshot.hasData
        ? snapshot.data!
        : const Scaffold(body: Center(child: CircularProgressIndicator())),
  );
}
