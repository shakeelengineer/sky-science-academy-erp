import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../features/app_state.dart';
import '../../features/students/students_screen.dart';
import '../../features/staff/staff_admin_screen.dart';
import '../../features/staff/staff_avatar.dart';
import '../../features/staff/staff_attendance_dashboard.dart';
import '../../features/staff/staff_attendance_review_screen.dart';
import '../../features/staff/teacher_attendance_home.dart';
import '../../features/staff/staff_profile_screen.dart';
import '../../features/attendance/supabase_attendance_screen.dart';
import '../../features/notices/academy_notices_screen.dart';
import '../../widgets/section_title.dart';
import '../students/supabase_student_repository.dart';
import 'academy_repository.dart';

class AcademySignInScreen extends StatefulWidget {
  const AcademySignInScreen({super.key});
  @override
  State<AcademySignInScreen> createState() => _AcademySignInScreenState();
}

class _AcademySignInScreenState extends State<AcademySignInScreen> {
  final repo = SupabaseAcademyRepository(Supabase.instance.client);
  final email = TextEditingController();
  final password = TextEditingController();
  String? error;
  bool busy = false;
  bool obscurePassword = true;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (email.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = 'Enter your email and password to continue.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await repo.signIn(email.text.trim(), password.text);
      final profile = await repo.currentProfile();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => RoleHome(
            role: profile['role'] as String,
            academyId: profile['academy_id'] as String,
            academyName:
                (profile['academy'] as Map<String, dynamic>?)?['name']
                    as String? ??
                'Academy',
            academyLogoUrl:
                (profile['academy'] as Map<String, dynamic>?)?['logo_url']
                    as String?,
            fullName: profile['full_name'] as String? ?? 'Account holder',
            email: profile['email'] as String? ?? email.text.trim(),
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
    body: Stack(
      children: [
        const Positioned(
          top: -130,
          left: -80,
          right: -80,
          child: SizedBox(
            height: 330,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AcademyColors.purple, AcademyColors.deepPurple],
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.elliptical(320, 100),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 36, 22, 26),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeOutCubic,
                  builder: (context, progress, child) => Opacity(
                    opacity: progress,
                    child: Transform.translate(
                      offset: Offset(0, 18 * (1 - progress)),
                      child: child,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(17),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset(
                                'assets/skypro_logo.png',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SkyPro',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'ACADEMY MANAGEMENT',
                                style: TextStyle(
                                  color: Color(0xFFDCCDF0),
                                  fontSize: 9,
                                  letterSpacing: 1.3,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 55),
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: AcademyColors.deepPurple.withValues(
                                alpha: .12,
                              ),
                              blurRadius: 30,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AcademyColors.lilac,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.lock_person_outlined,
                                color: AcademyColors.purple,
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Welcome back',
                              style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.w800,
                                color: AcademyColors.ink,
                                letterSpacing: -.6,
                              ),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'Sign in to your academy workspace.',
                              style: TextStyle(
                                color: AcademyColors.muted,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 23),
                            TextField(
                              controller: email,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [
                                AutofillHints.username,
                                AutofillHints.email,
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Email address',
                                prefixIcon: Icon(Icons.mail_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: 13),
                            TextField(
                              controller: password,
                              obscureText: obscurePassword,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              onSubmitted: (_) => busy ? null : login(),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(
                                    () => obscurePassword = !obscurePassword,
                                  ),
                                  icon: Icon(
                                    obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  tooltip: obscurePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                ),
                              ),
                            ),
                            if (error != null) ...[
                              const SizedBox(height: 13),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF1F0),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  error!,
                                  style: const TextStyle(
                                    color: AcademyColors.red,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 21),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: FilledButton(
                                onPressed: busy ? null : login,
                                child: busy
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'Sign in',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 15),
                            const Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified_user_outlined,
                                    size: 15,
                                    color: AcademyColors.muted,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Secure academy access',
                                    style: TextStyle(
                                      color: AcademyColors.muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class RoleHome extends StatelessWidget {
  const RoleHome({
    required this.role,
    required this.academyId,
    required this.academyName,
    this.academyLogoUrl,
    required this.fullName,
    required this.email,
    super.key,
  });
  final String role, academyId, academyName, fullName, email;
  final String? academyLogoUrl;

  @override
  Widget build(BuildContext context) => _RoleHomeBody(
    role: role,
    academyId: academyId,
    academyName: academyName,
    academyLogoUrl: academyLogoUrl,
    fullName: fullName,
    email: email,
  );
}

class _RoleHomeBody extends StatefulWidget {
  const _RoleHomeBody({
    required this.role,
    required this.academyId,
    required this.academyName,
    this.academyLogoUrl,
    required this.fullName,
    required this.email,
  });
  final String role, academyId, academyName, fullName, email;
  final String? academyLogoUrl;

  @override
  State<_RoleHomeBody> createState() => _RoleHomeBodyState();
}

class _RoleHomeBodyState extends State<_RoleHomeBody> {
  late final Future<void> ready;
  int index = 0;
  bool openAdmission = false;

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
  bool get isAcademyAdmin =>
      widget.role == 'director' || widget.role == 'principal';
  List<String> get labels => isAccountant
      ? const ['Fees', 'More']
      : isTeacher
      ? const ['Home', 'Class attendance', 'Students', 'More']
      : const ['Home', 'Attendance', 'Students', 'Fees', 'More'];
  List<Widget> get pages => isAccountant
      ? [
          _RemoteFeesHome(academyId: widget.academyId),
          _MoreHome(
            academyId: widget.academyId,
            fullName: widget.fullName,
            email: widget.email,
            role: widget.role,
            onSignOut: _signOut,
          ),
        ]
      : isTeacher
      ? [
          TeacherAttendanceHome(
            academyId: widget.academyId,
            fullName: widget.fullName,
          ),
          SupabaseAttendanceScreen(
            academyId: widget.academyId,
            teacherOnly: true,
          ),
          const StudentsScreen(),
          _MoreHome(
            academyId: widget.academyId,
            fullName: widget.fullName,
            email: widget.email,
            role: widget.role,
            onSignOut: _signOut,
            onNotices: _openNotices,
          ),
        ]
      : [
          _RoleOverview(
            academyName: widget.academyName,
            fullName: widget.fullName,
            onOpenStudents: () => setState(() {
              openAdmission = true;
              index = 2;
            }),
            onOpenAttendance: () => setState(() => index = 1),
            onOpenFees: () => setState(() => index = 3),
            onOpenMore: () => setState(() => index = 4),
          ),
          SupabaseAttendanceScreen(academyId: widget.academyId),
          StudentsScreen(
            openAdmissionOnStart: openAdmission,
            onAdmissionOpened: () => setState(() => openAdmission = false),
          ),
          _RemoteFeesHome(academyId: widget.academyId),
          _MoreHome(
            academyId: widget.academyId,
            fullName: widget.fullName,
            email: widget.email,
            role: widget.role,
            onSignOut: _signOut,
            onNotices: _openNotices,
            onManageStaff: isAcademyAdmin
                ? () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          StaffAdminScreen(academyId: widget.academyId),
                    ),
                  )
                : null,
          ),
        ];

  void _openNotices() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AcademyNoticesScreen(
          academyId: widget.academyId,
          canPublish: isAcademyAdmin,
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AcademySignInScreen()),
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
          titleSpacing: 16,
          title: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: widget.academyLogoUrl?.isNotEmpty == true
                      ? Image.network(
                          widget.academyLogoUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Image.asset(
                            'assets/skypro_logo.png',
                            fit: BoxFit.cover,
                          ),
                        )
                      : Image.asset(
                          'assets/skypro_logo.png',
                          fit: BoxFit.cover,
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.academyName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'SkyPro Academy Portal',
                      style: TextStyle(
                        fontSize: 10,
                        color: Color(0xFFDCCDF0),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        body: pages[index],
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (value) {
            setState(() => index = value);
          },
          destinations: [
            for (final label in labels)
              NavigationDestination(
                icon: Icon(
                  label == 'Fees'
                      ? Icons.account_balance_wallet_outlined
                      : label == 'Students'
                      ? Icons.school_outlined
                      : label == 'Attendance' || label == 'Class attendance'
                      ? Icons.event_available_outlined
                      : label == 'Staff'
                      ? Icons.people_outline
                      : label == 'More'
                      ? Icons.grid_view_rounded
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
  const _RoleOverview({
    required this.academyName,
    required this.fullName,
    required this.onOpenStudents,
    required this.onOpenAttendance,
    required this.onOpenFees,
    required this.onOpenMore,
  });
  final String academyName, fullName;
  final VoidCallback onOpenStudents, onOpenAttendance, onOpenFees, onOpenMore;

  @override
  Widget build(BuildContext context) => PagePad(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Text(
          'Assalam-o-Alaikum,',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(color: AcademyColors.muted),
        ),
        const SizedBox(height: 2),
        Text(
          fullName,
          style: const TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            letterSpacing: -.5,
            color: AcademyColors.ink,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          _todayLabel(),
          style: const TextStyle(fontSize: 12, color: AcademyColors.muted),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AcademyColors.purple, AcademyColors.deepPurple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AcademyColors.purple.withValues(alpha: .18),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                academyName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(
                    Icons.groups_2_outlined,
                    color: Colors.white,
                    size: 22,
                  ),
                  const SizedBox(width: 9),
                  const Expanded(
                    child: Text(
                      'Active students',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${context.watch<AcademyState>().stats['students'] ?? 0}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const SectionTitle('QUICK ACTIONS'),
        _HomeAction(
          icon: Icons.event_available_rounded,
          title: 'Mark attendance',
          subtitle: 'Take today’s class attendance',
          onTap: onOpenAttendance,
        ),
        const SizedBox(height: 10),
        _HomeAction(
          icon: Icons.person_add_alt_1_rounded,
          title: 'New admission',
          subtitle: 'Register a student in this academy',
          onTap: onOpenStudents,
        ),
        const SizedBox(height: 10),
        _HomeAction(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Receive fee',
          subtitle: 'Open fee collection and balances',
          onTap: onOpenFees,
        ),
        const SizedBox(height: 10),
        _HomeAction(
          icon: Icons.grid_view_rounded,
          title: 'More modules',
          subtitle: 'Staff and academy notices',
          onTap: onOpenMore,
        ),
      ],
    ),
  );
}

String _todayLabel() {
  final now = DateTime.now();
  const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${weekdays[now.weekday - 1]} ${now.day} ${months[now.month - 1]}';
}

class _HomeAction extends StatelessWidget {
  const _HomeAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEDEAF1)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AcademyColors.lilac,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: AcademyColors.purple),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AcademyColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AcademyColors.muted),
          ],
        ),
      ),
    ),
  );
}

class _MoreHome extends StatelessWidget {
  const _MoreHome({
    required this.academyId,
    required this.fullName,
    required this.email,
    required this.role,
    required this.onSignOut,
    this.onManageStaff,
    this.onNotices,
  });
  final String academyId, fullName, email, role;
  final VoidCallback onSignOut;
  final VoidCallback? onManageStaff;
  final VoidCallback? onNotices;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      const SectionTitle('More', subtitle: 'Account and academy tools'),
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFEDEAF1)),
        ),
        child: Row(
          children: [
            CurrentStaffAvatar(academyId: academyId, name: fullName),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fullName.trim().isEmpty ? 'Staff member' : fullName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    email,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AcademyColors.muted,
                    ),
                  ),
                  Text(
                    role.isEmpty
                        ? 'Staff'
                        : role[0].toUpperCase() + role.substring(1),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AcademyColors.purple,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (Supabase.instance.client.auth.currentUser != null)
        Card(
          color: Colors.white,
          child: ListTile(
            leading: const Icon(
              Icons.event_available_outlined,
              color: AcademyColors.purple,
            ),
            title: const Text('My attendance'),
            subtitle: const Text('View your monthly staff attendance'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => StaffAttendanceDashboard(academyId: academyId),
              ),
            ),
          ),
        ),
      if (onManageStaff != null) PendingAttendanceCard(academyId: academyId),
      if (onManageStaff != null || role == 'accountant')
        Card(
          color: Colors.white,
          child: ListTile(
            leading: const Icon(
              Icons.fact_check_outlined,
              color: AcademyColors.purple,
            ),
            title: const Text('Staff attendance overview'),
            subtitle: const Text('View daily staff attendance records'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => StaffAttendanceDashboard(
                  academyId: academyId,
                  overview: true,
                ),
              ),
            ),
          ),
        ),
      if (Supabase.instance.client.auth.currentUser != null)
        Card(
          color: Colors.white,
          child: ListTile(
            leading: const Icon(
              Icons.person_outline,
              color: AcademyColors.purple,
            ),
            title: const Text('My staff profile'),
            subtitle: const Text('View attendance, assigned classes and pay'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => StaffProfileScreen(
                  academyId: academyId,
                  staffId: Supabase.instance.client.auth.currentUser!.id,
                ),
              ),
            ),
          ),
        ),
      if (onManageStaff != null)
        Card(
          color: Colors.white,
          child: ListTile(
            leading: const Icon(
              Icons.badge_outlined,
              color: AcademyColors.purple,
            ),
            title: const Text('Staff management'),
            subtitle: const Text('Manage academy staff and assignments'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onManageStaff,
          ),
        ),
      if (onNotices != null)
        Card(
          color: Colors.white,
          child: ListTile(
            leading: const Icon(
              Icons.campaign_outlined,
              color: AcademyColors.purple,
            ),
            title: const Text('Academy notices'),
            subtitle: const Text('Read academy announcements'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onNotices,
          ),
        ),
      const SizedBox(height: 18),
      OutlinedButton.icon(
        onPressed: onSignOut,
        icon: const Icon(Icons.logout_rounded),
        label: const Text('Sign out'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AcademyColors.red,
          side: const BorderSide(color: Color(0xFFEED6D9)),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    ],
  );
}

class _RemoteFeesHome extends StatefulWidget {
  const _RemoteFeesHome({required this.academyId});
  final String academyId;

  @override
  State<_RemoteFeesHome> createState() => _RemoteFeesHomeState();
}

class _RemoteFeesHomeState extends State<_RemoteFeesHome> {
  late String month = _currentMonth();
  late Future<List<dynamic>> balances = _loadBalances();
  bool saving = false;

  String _currentMonth() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-01';
  }

  void reload() {
    if (mounted) {
      setState(() {
        month = _currentMonth();
        balances = _loadBalances();
      });
    }
  }

  Future<List<dynamic>> _loadBalances() async {
    final response = await Supabase.instance.client.rpc(
      'fee_balances',
      params: {'p_month': month},
    );
    return response as List<dynamic>;
  }

  Future<void> _recordPayment(Map<String, dynamic> student) async {
    final balance = student['balance'] as int;
    final paymentMonth = month;
    final payment = await showDialog<({int amount, String note})>(
      context: context,
      builder: (_) => _PaymentDialog(
        name: student['student_name'] as String,
        balance: balance,
      ),
    );
    if (payment == null || !mounted) return;
    setState(() => saving = true);
    try {
      final client = Supabase.instance.client;
      await client.from('fee_payments').insert({
        'academy_id': widget.academyId,
        'student_id': student['student_id'],
        'amount': payment.amount,
        'fee_month': paymentMonth,
        'reference': 'PAY${DateTime.now().microsecondsSinceEpoch}',
        'received_by': client.auth.currentUser?.id,
        'note': payment.note,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Payment recorded.')));
      reload();
    } catch (_) {
      if (mounted) {
        reload();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Check the refreshed balance before retrying the payment.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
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
              child: Column(
                children: [
                  ListTile(
                    title: Text(item['student_name'] as String),
                    subtitle: Text(
                      '${item['class_name']} · Due Rs ${item['fee_due']} · Paid Rs ${item['paid']}',
                    ),
                    trailing: Text(
                      'Rs ${item['balance']}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if ((item['balance'] as int) > 0)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: saving
                            ? null
                            : () =>
                                  _recordPayment(item as Map<String, dynamic>),
                        icon: const Icon(Icons.receipt_long_outlined, size: 17),
                        label: const Text('Record payment'),
                      ),
                    ),
                ],
              ),
            ),
          if (rows.isEmpty) const Text('No active student fee balances yet.'),
        ],
      );
    },
  );
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.name, required this.balance});
  final String name;
  final int balance;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  final form = GlobalKey<FormState>();
  late final amount = TextEditingController(text: widget.balance.toString());
  final note = TextEditingController();

  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Record fee payment'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.name} · Balance Rs ${widget.balance}'),
            const SizedBox(height: 14),
            TextFormField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount received (Rs)',
              ),
              validator: (value) {
                final number = int.tryParse(value?.trim() ?? '');
                if (number == null || number <= 0 || number > widget.balance) {
                  return 'Enter an amount up to the balance.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: note,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState?.validate() ?? false) {
            Navigator.pop(context, (
              amount: int.parse(amount.text.trim()),
              note: note.text.trim(),
            ));
          }
        },
        child: const Text('Save payment'),
      ),
    ],
  );
}
