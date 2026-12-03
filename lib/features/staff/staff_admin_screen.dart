import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../widgets/section_title.dart';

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
          .order('full_name'),
      client.from('classes').select('id,grade,section').order('grade'),
      client.from('teacher_assignments').select('teacher_id,class_id'),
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
          title: const Text('Create staff account'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: _required,
                  ),
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Enter a valid email'
                        : null,
                  ),
                  TextFormField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone (optional)',
                    ),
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

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;

  String _functionError(dynamic data) {
    if (data is Map && data['error'] is String) return data['error'] as String;
    return 'Could not complete staff setup.';
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_StaffData>(
    future: data,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(
          child: Text('Could not load staff and class records.'),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final loaded = snapshot.data!;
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
          for (final profile in loaded.profiles.where(
            (p) => p['id'] != client.auth.currentUser?.id,
          ))
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(
                    (profile['full_name'] as String)
                        .trim()
                        .characters
                        .first
                        .toUpperCase(),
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
  );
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
