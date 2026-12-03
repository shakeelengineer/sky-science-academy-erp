import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'database/database_helper.dart';
import 'features/app_state.dart';
import 'features/shell/app_shell.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'data/auth/secure_session_storage.dart';
import 'data/auth/supabase_home_router.dart';

bool supabaseConfigured = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: SecureSupabaseSessionStorage(),
      ),
    );
    supabaseConfigured = true;
  }
  final state = AcademyState(DatabaseHelper.instance);
  await state.load();
  runApp(
    ChangeNotifierProvider.value(value: state, child: const SkyAcademyApp()),
  );
}

class SkyAcademyApp extends StatelessWidget {
  const SkyAcademyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SkyPro',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: supabaseConfigured ? const SupabaseHomeRouter() : const AppShell(),
  );
}
