import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'core/config/supabase_config.dart';
import 'features/app_state.dart';
import 'data/auth/secure_session_storage.dart';
import 'data/auth/supabase_home_router.dart';

bool supabaseConfigured = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: SupabaseConfig.url,
  );
  const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: SupabaseConfig.publishableKey,
  );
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
  final state = AcademyState();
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
    home: supabaseConfigured
        ? const SupabaseHomeRouter()
        : const _SupabaseConfigurationRequired(),
  );
}

class _SupabaseConfigurationRequired extends StatelessWidget {
  const _SupabaseConfigurationRequired();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SkyPro setup required')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_outlined, size: 48),
              SizedBox(height: 16),
              Text(
                'Supabase configuration is missing from this app build. Sign-in and cloud admissions are unavailable.',
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 12),
              SelectableText(
                'Check the Supabase project configuration and rebuild the app.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
