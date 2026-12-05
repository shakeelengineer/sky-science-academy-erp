import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/section_title.dart';

final _staffNamePattern = RegExp(
  r"^[\p{L}\p{M}]+(?:[ .'-][\p{L}\p{M}]+)*$",
  unicode: true,
);
final _staffEmailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
final _staffPhonePattern = RegExp(r'^03\d{9}$');

class StaffAdminScreen extends StatefulWidget {
  const StaffAdminScreen({super.key, required this.academyId});
  final String academyId;

  @override
  State<StaffAdminScreen> createState() => _StaffAdminScreenState();
}

class _StaffAdminScreenState extends State<StaffAdminScreen> {
  final client = Supabase.instance.client;
  late Future<_StaffData> data = _load();

  Future<_StaffData> _load() async {
    final results = await Future.wait([
      client
          .from('profiles')
          .select('id,email,role,full_name,phone,is_active')
          .eq('academy_id', widget.academyId)
          .order('full_name'),
      client
          .from('classes')
          .select('id,grade,section')
          .eq('academy_id', widget.academyId)
          .order('grade'),
      client
          .from('teacher_assignments')
          .select('teacher_id,class_id')
          .eq('academy_id', widget.academyId),
    ]);
    return _StaffData(
      results[0].cast<Map<String, dynamic>>(),
      results[1].cast<Map<String, dynamic>>(),
      results[2].cast<Map<String, dynamic>>(),
    );
  }

  void _reload() => setState(() => data = _load());

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createUser() async {
    final name = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    final password = TextEditingController();
    var role = 'teacher';
    final formKey = GlobalKey<FormState>();
    final submit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Row(
            children: [
              CircleAvatar(
                backgroundColor: AcademyColors.lilac,
                child: Icon(
                  Icons.person_add_alt_1,
                  color: AcademyColors.purple,
                ),
              ),
              SizedBox(width: 12),
              Expanded(child: Text('Create staff account')),
            ],
          ),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 440,
              maxHeight: MediaQuery.sizeOf(context).height * .65,
            ),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Full name'),
                      validator: _personName,
                    ),
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (v) =>
                          !_staffEmailPattern.hasMatch(v?.trim() ?? '')
                          ? 'Enter a valid email address'
                          : null,
                    ),
                    TextFormField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      maxLength: 11,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Phone (optional)',
                        counterText: '',
                      ),
                      validator: (v) =>
                          v == null ||
                              v.trim().isEmpty ||
                              _staffPhonePattern.hasMatch(v.trim())
                          ? null
                          : 'Use an 11-digit number starting with 03.',
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: role,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: const [
                        DropdownMenuItem(
                          value: 'teacher',
                          child: Text('Teacher'),
                        ),
                        DropdownMenuItem(
                          value: 'accountant',
                          child: Text('Accountant'),
                        ),
                        DropdownMenuItem(
                          value: 'principal',
                          child: Text('Principal'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) setDialogState(() => role = value);
                      },
                    ),
                    TextFormField(
                      controller: password,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Temporary password (12+ characters)',
                      ),
                      validator: (v) => (v == null || v.length < 12)
                          ? 'Use at least 12 characters'
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (submit != true) {
      name.dispose();
      email.dispose();
      phone.dispose();
      password.dispose();
      return;
    }
    try {
      final response = await client.functions.invoke(
        'create-staff-user',
        body: {
          'academy_id': widget.academyId,
          'full_name': name.text.trim(),
          'email': email.text.trim(),
          'phone': phone.text.trim(),
          'password': password.text,
          'role': role,
        },
      );
      if (response.status < 200 || response.status >= 300) {
        throw StateError(_functionError(response.data));
      }
      _message(
        'Staff account created. Share the temporary password privately.',
      );
      _reload();
    } catch (error) {
      _message(
        error is FunctionException
            ? _functionError(error.details)
            : 'Could not create the staff account. Check the connection and try again.',
      );
    } finally {
      name.dispose();
      email.dispose();
      phone.dispose();
      password.dispose();
    }
  }

  Future<void> _assignClass(_StaffData loaded) async {
    final teachers = loaded.profiles
        .where((p) => p['role'] == 'teacher' && p['is_active'] == true)
        .toList();
    if (teachers.isEmpty || loaded.classes.isEmpty) {
      _message(
        teachers.isEmpty
            ? 'Create an active teacher first.'
            : 'No classes are available yet.',
      );
      return;
    }
    var teacherId = teachers.first['id'] as String;
    var classId = loaded.classes.first['id'] as String;
    final submit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Assign teacher to class'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: teacherId,
                decoration: const InputDecoration(labelText: 'Teacher'),
                items: teachers
                    .map(
                      (t) => DropdownMenuItem(
                        value: t['id'] as String,
                        child: Text(t['full_name'] as String),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => teacherId = v);
                },
              ),
              DropdownButtonFormField<String>(
                initialValue: classId,
                decoration: const InputDecoration(labelText: 'Class'),
                items: loaded.classes
                    .map(
                      (c) => DropdownMenuItem(
                        value: c['id'] as String,
                        child: Text('${c['grade']} ${c['section']}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => classId = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
    if (submit != true) return;
    try {
      await client.from('teacher_assignments').upsert({
        'academy_id': widget.academyId,
        'teacher_id': teacherId,
        'class_id': classId,
        'assigned_by': client.auth.currentUser!.id,
      }, onConflict: 'academy_id,teacher_id,class_id');
      _message('Class assigned.');
      _reload();
    } catch (_) {
      _message('Could not assign that class.');
    }
  }

  String _functionError(dynamic data) {
    if (data is Map && data['error'] is String) return data['error'] as String;
    return 'Could not complete staff setup.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Staff management'),
      actions: [
        IconButton(
          tooltip: 'Refresh staff',
          onPressed: _reload,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: FutureBuilder<_StaffData>(
      future: data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    size: 40,
                    color: AcademyColors.muted,
                  ),
                  const SizedBox(height: 12),
                  const Text('Could not load staff and class records.'),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final loaded = snapshot.data!;
        final staff = loaded.profiles
            .where((p) => p['id'] != client.auth.currentUser?.id)
            .toList();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SectionTitle(
              'Staff and classes',
              subtitle: 'Manage academy access and teacher assignments',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _createUser,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Create user'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _assignClass(loaded),
                  icon: const Icon(Icons.class_outlined),
                  label: const Text('Assign class'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (staff.isEmpty)
              Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.groups_outlined,
                        color: AcademyColors.purple,
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'No staff accounts yet',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Create teacher, accountant or principal access for this academy.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AcademyColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
            for (final profile in staff)
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AcademyColors.lilac,
                    child: Text(
                      _initials(profile['full_name'] as String?),
                      style: const TextStyle(
                        color: AcademyColors.purple,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  title: Text(profile['full_name'] as String),
                  subtitle: Text(
                    '${profile['role']} · ${profile['email'] ?? ''}',
                  ),
                  trailing: Text(
                    profile['is_active'] == true ? 'Active' : 'Inactive',
                  ),
                ),
              ),
            if (loaded.assignments.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'Teacher assignments',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final assignment in loaded.assignments)
                ListTile(
                  dense: true,
                  title: Text(
                    loaded.profiles.firstWhere(
                          (p) => p['id'] == assignment['teacher_id'],
                          orElse: () => {'full_name': 'Teacher'},
                        )['full_name']
                        as String,
                  ),
                  subtitle: Text(
                    loaded.classes
                        .firstWhere(
                          (c) => c['id'] == assignment['class_id'],
                          orElse: () => {'grade': 'Class', 'section': ''},
                        )
                        .letClassName,
                  ),
                ),
            ],
          ],
        );
      },
    ),
  );

  String _initials(String? name) {
    final parts = (name ?? '').trim().split(RegExp(r'\s+'))
      ..removeWhere((part) => part.isEmpty);
    if (parts.isEmpty) return 'S';
    return parts
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
  }

  String? _personName(String? value) {
    final name = value?.trim() ?? '';
    if (name.runes.length < 2 || name.runes.length > 80) {
      return 'Enter a name between 2 and 80 characters.';
    }
    if (!_staffNamePattern.hasMatch(name)) {
      return 'Use letters, spaces, apostrophes or hyphens only.';
    }
    return null;
  }
}

class _StaffData {
  const _StaffData(this.profiles, this.classes, this.assignments);
  final List<Map<String, dynamic>> profiles;
  final List<Map<String, dynamic>> classes;
  final List<Map<String, dynamic>> assignments;
}

extension on Map<String, dynamic> {
  String get letClassName => '${this['grade']} ${this['section']}';
}
