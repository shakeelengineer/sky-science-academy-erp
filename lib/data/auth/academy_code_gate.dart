import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/app_state.dart';
import '../../features/students/students_screen.dart';
import '../../features/staff/staff_admin_screen.dart';
import '../../features/attendance/supabase_attendance_screen.dart';
import '../../widgets/section_title.dart';
import '../students/supabase_student_repository.dart';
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

class AcademyCodeGate extends StatefulWidget {
  const AcademyCodeGate({super.key});
  @override
  State<AcademyCodeGate> createState() => _AcademyCodeGateState();
}

class _AcademyCodeGateState extends State<AcademyCodeGate> {
  final repo = SupabaseAcademyRepository(Supabase.instance.client);
  final code = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  AcademyInfo? academy;
  String? error;
  bool busy = false;

  @override
  void dispose() {
    code.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> lookup() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final found = await repo.findByCode(code.text.trim().toUpperCase());
      if (!mounted) return;
      setState(() {
        academy = found;
        if (found == null) error = 'Academy code not found or inactive.';
      });
    } on PostgrestException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not connect. Check your internet and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> login() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await repo.signIn(email.text.trim(), password.text);
      final profile = await repo.currentProfile();
      if (profile['academy_id'] != academy!.id) {
        await repo.signOut();
        throw const AuthException(
          'This account belongs to a different academy.',
        );
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => RoleHome(
            role: profile['role'] as String,
            academyId: profile['academy_id'] as String,
          ),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) {
        setState(
          () => error = e.message.contains('Invalid login credentials')
              ? 'Email or password is incorrect.'
              : e.message,
        );
      }
    } on PostgrestException catch (e) {
      await repo.signOut();
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      await repo.signOut();
      if (mounted) {
        setState(
          () => error = 'Sign in failed. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SkyPro sign in')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (academy == null) ...[
                TextField(
                  controller: code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(labelText: 'Academy code'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy ? null : lookup,
                  child: Text(busy ? 'Checking…' : 'Continue'),
                ),
              ] else ...[
                Text(
                  academy!.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                TextField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy ? null : login,
                  child: Text(busy ? 'Signing in…' : 'Sign in'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    academy = null;
                    error = null;
                  }),
                  child: const Text('Change academy'),
                ),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class RoleHome extends StatelessWidget {
  const RoleHome({required this.role, required this.academyId, super.key});
  final String role;
  final String academyId;

  @override
  Widget build(BuildContext context) =>
      _RoleHomeBody(role: role, academyId: academyId);
}

class _RoleHomeBody extends StatefulWidget {
  const _RoleHomeBody({required this.role, required this.academyId});
  final String role;
  final String academyId;

  @override
  State<_RoleHomeBody> createState() => _RoleHomeBodyState();
}

class _RoleHomeBodyState extends State<_RoleHomeBody> {
  late final Future<void> ready;
  int index = 0;

  @override
  void initState() {
    super.initState();
    ready = context.read<AcademyState>().useSupabaseStudents(
      SupabaseStudentRepository(
        client: Supabase.instance.client,
        academyId: widget.academyId,
      ),
      role: widget.role,
    );
  }

  bool get isAccountant => widget.role == 'accountant';
  bool get isTeacher => widget.role == 'teacher';
  List<String> get labels => isAccountant
      ? const ['Fees']
      : isTeacher
      ? const ['Attendance', 'Students']
      : const ['Home', 'Attendance', 'Students', 'Staff'];
  List<Widget> get pages => isAccountant
      ? [_RemoteFeesHome()]
      : isTeacher
      ? [
          SupabaseAttendanceScreen(academyId: widget.academyId),
          const StudentsScreen(),
        ]
      : [
          _RoleOverview(role: widget.role),
          SupabaseAttendanceScreen(academyId: widget.academyId),
          const StudentsScreen(),
          StaffAdminScreen(academyId: widget.academyId),
        ];

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AcademyCodeGate()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: ready,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Text('Could not load academy data: ${snapshot.error}'),
          ),
        );
      }
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return Scaffold(
        appBar: AppBar(
          title: Text(
            'SkyPro · ${widget.role[0].toUpperCase()}${widget.role.substring(1)}',
          ),
          actions: [
            IconButton(
              onPressed: _signOut,
              icon: const Icon(Icons.logout),
              tooltip: 'Sign out',
            ),
          ],
        ),
        body: IndexedStack(index: index, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (value) => setState(() => index = value),
          destinations: [
            for (final label in labels)
              NavigationDestination(
                icon: Icon(
                  label == 'Fees'
                      ? Icons.account_balance_wallet_outlined
                      : label == 'Students'
                      ? Icons.school_outlined
                      : label == 'Attendance'
                      ? Icons.event_available_outlined
                      : label == 'Staff'
                      ? Icons.people_outline
                      : Icons.home_outlined,
                ),
                label: label,
              ),
          ],
        ),
      );
    },
  );
}

class _RoleOverview extends StatelessWidget {
  const _RoleOverview({required this.role});
  final String role;

  @override
  Widget build(BuildContext context) => PagePad(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          'Academy workspace',
          subtitle: '${role[0].toUpperCase()}${role.substring(1)} access',
        ),
        const Card(
          child: ListTile(
            leading: Icon(Icons.cloud_done_outlined),
            title: Text('Connected to Supabase'),
            subtitle: Text(
              'Student records use this academy’s secure cloud database.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Use Students to review records or register a new admission.',
        ),
      ],
    ),
  );
}

class _RemoteFeesHome extends StatefulWidget {
  @override
  State<_RemoteFeesHome> createState() => _RemoteFeesHomeState();
}

class _RemoteFeesHomeState extends State<_RemoteFeesHome> {
  late final Future<List<dynamic>> balances = _loadBalances();

  Future<List<dynamic>> _loadBalances() async {
    final now = DateTime.now();
    final month = '${now.year}-${now.month.toString().padLeft(2, '0')}-01';
    final response = await Supabase.instance.client.rpc(
      'fee_balances',
      params: {'p_month': month},
    );
    return response as List<dynamic>;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
    future: balances,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(
          child: Text('Could not load fee records: ${snapshot.error}'),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final rows = snapshot.data!;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionTitle(
            'Fee balances',
            subtitle: '${rows.length} enrolled students',
          ),
          for (final item in rows)
            Card(
              child: ListTile(
                title: Text(item['student_name'] as String),
                subtitle: Text(
                  '${item['class_name']} · Due Rs ${item['fee_due']} · Paid Rs ${item['paid']}',
                ),
                trailing: Text(
                  'Rs ${item['balance']}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          if (rows.isEmpty) const Text('No active student fee balances yet.'),
        ],
      );
    },
  );
}
