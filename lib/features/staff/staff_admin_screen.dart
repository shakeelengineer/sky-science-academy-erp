import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/section_title.dart';
import 'staff_profile_screen.dart';
import 'staff_pay_terms.dart';
import 'staff_avatar.dart';
import 'staff_attendance_review_screen.dart';

final _staffNamePattern = RegExp(
  r"^[\p{L}\p{M}]+(?:[ .'-][\p{L}\p{M}]+)*$",
  unicode: true,
);
final _staffEmailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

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
          .select('teacher_id,class_id,subject')
          .eq('academy_id', widget.academyId),
    ]);
    final profiles = results[0].cast<Map<String, dynamic>>();
    try {
      final photos = await client
          .from('profiles')
          .select('id,avatar_data')
          .eq('academy_id', widget.academyId);
      final byId = {for (final p in photos) p['id']: p['avatar_data']};
      for (final profile in profiles) {
        profile['avatar_data'] = byId[profile['id']];
      }
    } catch (_) {
      // Existing profiles remain usable until the photo column is available.
    }
    return _StaffData(
      profiles,
      results[1].cast<Map<String, dynamic>>(),
      results[2].cast<Map<String, dynamic>>(),
    );
  }

  void _reload() {
    if (!mounted) return;
    final nextData = _load();
    setState(() {
      data = nextData;
    });
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createUser() async {
    final name = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    var role = 'teacher';
    var terms = const StaffPayTerms();
    var scheduleError = false;
    String? photo;
    final formKey = GlobalKey<FormState>();
    final submit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _StaffFormOwner(
        controllers: [name, email, password],
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: AcademyColors.canvas,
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
                Expanded(child: Text('Add staff member')),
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
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Personal details',
                          style: TextStyle(
                            color: AcademyColors.purple,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          StaffAvatar(name: 'Staff', data: photo, radius: 26),
                          const SizedBox(width: 12),
                          TextButton.icon(
                            icon: const Icon(Icons.add_a_photo_outlined),
                            label: Text(
                              photo == null ? 'Add photo' : 'Change photo',
                            ),
                            onPressed: () async {
                              try {
                                final selected = await pickStaffPhoto();
                                if (selected != null && context.mounted) {
                                  setDialogState(() => photo = selected);
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  _message(
                                    'Could not select photo. Try a smaller image.',
                                  );
                                }
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                        ),
                        validator: _personName,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'Email'),
                        validator: (v) =>
                            !_staffEmailPattern.hasMatch(v?.trim() ?? '')
                            ? 'Enter a valid email address'
                            : null,
                      ),
                      const SizedBox(height: 12),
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
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Staff login password',
                          helperText:
                              'For the staff member to sign in (12+ characters).',
                        ),
                        validator: (v) => (v == null || v.length < 12)
                            ? 'Use at least 12 characters'
                            : null,
                      ),
                      const SizedBox(height: 18),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Employment and pay',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(height: 10),
                      StaffPayFields(
                        compact: true,
                        initial: terms,
                        onChanged: (value) {
                          terms = value;
                          if (scheduleError &&
                              value.start.isNotEmpty &&
                              value.end.isNotEmpty) {
                            setDialogState(() => scheduleError = false);
                          }
                        },
                      ),
                      if (scheduleError)
                        const Text(
                          'Select both shift start and shift end under Work schedule.',
                          style: TextStyle(color: AcademyColors.red),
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
                  final valid = formKey.currentState?.validate() ?? false;
                  final missingSchedule =
                      role == 'teacher' &&
                      (terms.start.isEmpty || terms.end.isEmpty);
                  setDialogState(() => scheduleError = missingSchedule);
                  if (valid && !missingSchedule) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: const Text('Save staff'),
              ),
            ],
          ),
        ),
      ),
    );
    if (submit != true || !mounted) {
      return;
    }
    final details = {
      'academy_id': widget.academyId,
      'full_name': name.text.trim(),
      'email': email.text.trim(),
      'phone': '',
      'password': password.text,
      'role': role,
    };
    final academyId = widget.academyId;
    try {
      final response = await client.functions.invoke(
        'create-staff-user',
        body: details,
      );
      if (response.status < 200 || response.status >= 300) {
        _showSetupFailure(response.status, response.data);
        return;
      }
      Map<String, dynamic>? profile;
      try {
        profile = await client
            .from('profiles')
            .select('id')
            .eq('academy_id', academyId)
            .inFilter(
              'email',
              {details['email']!, details['email']!.toLowerCase()}.toList(),
            )
            .maybeSingle();
      } catch (_) {
        profile = null;
      }
      if (profile == null) {
        _message(
          'Staff created. Refresh the list to finish pay and photo setup.',
        );
        if (mounted) _reload();
        return;
      }
      final staffId = profile['id'] as String;
      final incomplete = <String>[];
      try {
        await client.from('staff_pay_settings').upsert({
          'academy_id': academyId,
          'staff_id': staffId,
          ...terms.toRow(),
        }, onConflict: 'academy_id,staff_id');
      } catch (_) {
        incomplete.add('pay settings');
      }
      if (photo != null) {
        try {
          await client
              .from('profiles')
              .update({'avatar_data': photo})
              .eq('academy_id', academyId)
              .eq('id', staffId)
              .select('id')
              .single();
        } catch (_) {
          incomplete.add('photo');
        }
      }
      _message(
        incomplete.isEmpty
            ? 'Staff member added successfully.'
            : 'Staff added. Could not save ${incomplete.join(' and ')}. Open the profile to finish.',
      );
      if (mounted) _reload();
    } on FunctionException catch (error) {
      _showSetupFailure(error.status, error.details);
    } catch (_) {
      _showSetupFailure(null, null);
    }
  }

  void _showSetupFailure(int? status, dynamic details) {
    if (!mounted) return;
    final description = switch (status) {
      404 => 'The staff setup service was not found.',
      409 => 'The staff record may already exist.',
      500 => 'The staff setup service encountered an error.',
      null => 'The app could not complete the request.',
      _ => 'The staff setup request failed.',
    };
    final detail = details is Map && details['error'] is String
        ? details['error'] as String
        : null;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Staff setup failed'),
        content: Text(
          [
            description,
            if (status != null) 'Response code: $status',
            if (detail != null && detail.isNotEmpty) detail,
            'Refresh the staff list before retrying to check whether the account was created.',
          ].join('\n\n'),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _assignClass(_StaffData loaded) async {
    final teachers = loaded.profiles
        .where((p) => p['role'] == 'teacher' && p['is_active'] == true)
        .toList();
    if (teachers.isEmpty || loaded.classes.isEmpty) {
      _message(
        teachers.isEmpty ? 'Add a teacher first.' : 'Add a class first.',
      );
      return;
    }
    final assignment = await showDialog<(String, String, String)>(
      context: context,
      builder: (_) => _AssignStaffDialog(teachers: teachers, data: loaded),
    );
    if (assignment == null || !mounted) return;
    try {
      await client.from('teacher_assignments').insert({
        'academy_id': widget.academyId,
        'teacher_id': assignment.$1,
        'class_id': assignment.$2,
        'subject': assignment.$3,
        'assigned_by': client.auth.currentUser?.id,
      });
      _message('Class and subject assigned.');
      if (mounted) _reload();
    } on PostgrestException catch (error) {
      _message('Could not assign class: ${error.message}');
    } catch (_) {
      _message('Could not assign the class. Please try again.');
    }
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
              'Staff management',
              subtitle: 'Manage your team and class assignments',
            ),
            PendingAttendanceCard(academyId: widget.academyId),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _createUser,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add staff'),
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
                color: Colors.white,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: Color(0xFFEAE6EF)),
                ),
                child: ListTile(
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => StaffProfileScreen(
                          academyId: widget.academyId,
                          staffId: profile['id'] as String,
                          manage: true,
                        ),
                      ),
                    );
                    if (!mounted) return;
                    _reload();
                  },
                  leading: StaffAvatar(
                    name: profile['full_name'] as String? ?? 'Staff',
                    data: profile['avatar_data'] as String?,
                  ),
                  title: Text(profile['full_name'] as String),
                  subtitle: Text(
                    '${profile['role']} · ${profile['email'] ?? ''}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        profile['is_active'] == true ? 'Active' : 'Inactive',
                        style: const TextStyle(
                          color: AcademyColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AcademyColors.muted,
                      ),
                    ],
                  ),
                ),
              ),
            if (loaded.assignments.isNotEmpty) ...[
              const SizedBox(height: 10),
              const SectionTitle(
                'Teacher assignments',
                subtitle: 'Classes and subjects',
              ),
              for (final assignment in loaded.assignments)
                _assignmentCard(loaded, assignment),
            ],
          ],
        );
      },
    ),
  );

  Widget _assignmentCard(_StaffData data, Map<String, dynamic> assignment) {
    final teacher = data.profiles.firstWhere(
      (p) => p['id'] == assignment['teacher_id'],
      orElse: () => {'full_name': 'Teacher'},
    );
    final classroom = data.classes.firstWhere(
      (c) => c['id'] == assignment['class_id'],
      orElse: () => {'grade': 'Class', 'section': ''},
    );
    final subject = assignment['subject'] as String?;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEAE6EF)),
      ),
      child: Row(
        children: [
          StaffAvatar(
            name: teacher['full_name'] as String? ?? 'Teacher',
            data: teacher['avatar_data'] as String?,
            radius: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  teacher['full_name'] as String? ?? 'Teacher',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AcademyColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    classroom.letClassName,
                    if (subject != null && subject.isNotEmpty) subject,
                  ].join(' · '),
                  style: const TextStyle(
                    color: AcademyColors.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.class_outlined,
            color: AcademyColors.purple,
            size: 20,
          ),
        ],
      ),
    );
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

class _AssignStaffDialog extends StatefulWidget {
  const _AssignStaffDialog({required this.teachers, required this.data});
  final List<Map<String, dynamic>> teachers;
  final _StaffData data;
  @override
  State<_AssignStaffDialog> createState() => _AssignStaffDialogState();
}

class _AssignStaffDialogState extends State<_AssignStaffDialog> {
  final form = GlobalKey<FormState>();
  String? teacherId, classId;
  String subject = '';

  @override
  Widget build(BuildContext context) {
    final assigned = widget.data.assignments
        .where((a) => a['teacher_id'] == teacherId)
        .map((a) => a['class_id'])
        .toSet();
    final classes = widget.data.classes
        .where((c) => !assigned.contains(c['id']))
        .toList();
    return AlertDialog(
      backgroundColor: AcademyColors.canvas,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          CircleAvatar(
            backgroundColor: AcademyColors.lilac,
            child: Icon(Icons.class_outlined, color: AcademyColors.purple),
          ),
          SizedBox(width: 12),
          Expanded(child: Text('Assign class')),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: teacherId,
                decoration: const InputDecoration(labelText: 'Teacher'),
                items: [
                  for (final t in widget.teachers)
                    DropdownMenuItem(
                      value: t['id'] as String,
                      child: Text(t['full_name'] as String),
                    ),
                ],
                validator: (v) => v == null ? 'Select a teacher' : null,
                onChanged: (v) => setState(() {
                  teacherId = v;
                  classId = null;
                }),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey(teacherId),
                initialValue: classId,
                decoration: const InputDecoration(
                  labelText: 'Class and section',
                ),
                items: [
                  for (final c in classes)
                    DropdownMenuItem(
                      value: c['id'] as String,
                      child: Text(c.letClassName),
                    ),
                ],
                validator: (v) =>
                    v == null ? 'Select an available class' : null,
                onChanged: (v) => classId = v,
              ),
              const SizedBox(height: 12),
              TextFormField(
                decoration: const InputDecoration(labelText: 'Subject'),
                onChanged: (v) => subject = v.trim(),
                validator: (v) =>
                    (v?.trim().length ?? 0) < 2 || (v?.trim().length ?? 0) > 80
                    ? 'Enter 2–80 characters'
                    : null,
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
            if ((form.currentState?.validate() ?? false) &&
                teacherId != null &&
                classId != null) {
              Navigator.pop(context, (teacherId!, classId!, subject));
            }
          },
          child: const Text('Assign'),
        ),
      ],
    );
  }
}

class _StaffFormOwner extends StatefulWidget {
  const _StaffFormOwner({required this.controllers, required this.child});
  final List<TextEditingController> controllers;
  final Widget child;
  @override
  State<_StaffFormOwner> createState() => _StaffFormOwnerState();
}

class _StaffFormOwnerState extends State<_StaffFormOwner> {
  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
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
