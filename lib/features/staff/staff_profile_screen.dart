import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import 'staff_pay_terms.dart';
import 'staff_avatar.dart';

String _day(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
double _amount(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0;
String _money(num v) => 'Rs ${v.toStringAsFixed(2)}';

class StaffProfileScreen extends StatefulWidget {
  const StaffProfileScreen({
    super.key,
    required this.academyId,
    required this.staffId,
    this.manage = false,
  });
  final String academyId, staffId;
  final bool manage;

  @override
  State<StaffProfileScreen> createState() => _StaffProfileScreenState();
}

class _StaffProfileScreenState extends State<StaffProfileScreen> {
  final client = Supabase.instance.client;
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime selectedDay = DateTime.now();
  late Future<_ProfileData> data = _load();
  int tab = 0;
  bool busy = false;

  Future<_ProfileData> _load() async {
    final core = await Future.wait<dynamic>([
      client
          .from('profiles')
          .select('full_name,email,phone,role,is_active')
          .eq('academy_id', widget.academyId)
          .eq('id', widget.staffId)
          .single(),
      client
          .from('teacher_assignments')
          .select('class_id,subject')
          .eq('academy_id', widget.academyId)
          .eq('teacher_id', widget.staffId),
      client
          .from('classes')
          .select('id,grade,section')
          .eq('academy_id', widget.academyId),
    ]);
    final profile = core[0] as Map<String, dynamic>;
    try {
      final photo = await client
          .from('profiles')
          .select('avatar_data')
          .eq('academy_id', widget.academyId)
          .eq('id', widget.staffId)
          .single();
      profile['avatar_data'] = photo['avatar_data'];
    } catch (_) {
      // The rest of the profile works without the optional photo column.
    }
    Map<String, dynamic>? settings;
    Map<String, dynamic>? payroll;
    List<Map<String, dynamic>> attendance = [];
    List<Map<String, dynamic>> payments = [];
    String? payrollError;
    try {
      final start = _day(month);
      final end = _day(DateTime(month.year, month.month + 1));
      final results = await Future.wait<dynamic>([
        client
            .from('staff_pay_settings')
            .select()
            .eq('academy_id', widget.academyId)
            .eq('staff_id', widget.staffId)
            .maybeSingle(),
        client
            .from('staff_attendance')
            .select()
            .eq('academy_id', widget.academyId)
            .eq('staff_id', widget.staffId)
            .gte('attendance_date', start)
            .lt('attendance_date', end)
            .order('attendance_date', ascending: false),
        client
            .from('staff_payroll')
            .select()
            .eq('academy_id', widget.academyId)
            .eq('staff_id', widget.staffId)
            .eq('payroll_month', start)
            .maybeSingle(),
      ]);
      settings = results[0] as Map<String, dynamic>?;
      attendance = (results[1] as List).cast<Map<String, dynamic>>();
      payroll = results[2] as Map<String, dynamic>?;
      if (payroll != null) {
        payments =
            (await client
                    .from('staff_salary_payments')
                    .select()
                    .eq('academy_id', widget.academyId)
                    .eq('payroll_id', payroll['id'])
                    .order('paid_on', ascending: false))
                .cast<Map<String, dynamic>>();
      }
    } on PostgrestException catch (error) {
      payrollError = error.message;
    } catch (_) {
      payrollError = 'Could not load attendance and pay records.';
    }
    return _ProfileData(
      profile,
      settings,
      attendance,
      payroll,
      payments,
      (core[1] as List).cast<Map<String, dynamic>>(),
      (core[2] as List).cast<Map<String, dynamic>>(),
      payrollError,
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
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      _message(success);
      _reload();
    } on PostgrestException catch (error) {
      _message('Could not save: ${error.message}');
    } catch (_) {
      _message('Could not save. Check the connection and database setup.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _settings(_ProfileData d) async {
    final result = await showDialog<StaffPayTerms>(
      context: context,
      builder: (_) => _PayTermsDialog(
        initial: d.settings == null
            ? const StaffPayTerms()
            : StaffPayTerms.fromRow(d.settings!),
      ),
    );
    if (result == null || !mounted) return;
    await _run(() async {
      await client.from('staff_pay_settings').upsert({
        'academy_id': widget.academyId,
        'staff_id': widget.staffId,
        ...result.toRow(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'academy_id,staff_id');
    }, 'Salary settings saved.');
  }

  Future<void> _editProfile(_ProfileData d) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _EditStaffDialog(
        name: d.profile['full_name'] as String? ?? '',
        phone: d.profile['phone'] as String? ?? '',
      ),
    );
    if (result == null || !mounted) return;
    await _run(() async {
      await client
          .from('profiles')
          .update({'full_name': result.$1, 'phone': result.$2})
          .eq('academy_id', widget.academyId)
          .eq('id', widget.staffId)
          .select('id')
          .single();
    }, 'Staff profile updated.');
  }

  Future<void> _changePhoto() async {
    try {
      final photo = await pickStaffPhoto();
      if (photo == null || !mounted) return;
      await _run(() async {
        await client
            .from('profiles')
            .update({'avatar_data': photo})
            .eq('academy_id', widget.academyId)
            .eq('id', widget.staffId)
            .select('id')
            .single();
        staffPhotoRevision.value++;
      }, 'Profile photo updated.');
    } catch (_) {
      _message('Could not select photo. Try a smaller image.');
    }
  }

  Future<void> _mark(String status, _ProfileData d) async {
    final existing = d.attendance
        .where((a) => a['attendance_date'] == _day(selectedDay))
        .firstOrNull;
    final entry = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _AttendanceEntryDialog(
        status: status,
        scheduled:
            (d.settings?['expected_lectures_per_day'] as num?)?.toInt() ?? 1,
        existing: existing,
      ),
    );
    if (entry == null || !mounted) return;
    await _run(() async {
      await client.from('staff_attendance').upsert({
        'academy_id': widget.academyId,
        'staff_id': widget.staffId,
        'attendance_date': _day(selectedDay),
        'status': status,
        ...entry,
      }, onConflict: 'academy_id,staff_id,attendance_date');
    }, 'Staff attendance saved.');
  }

  Future<void> _generate(_ProfileData d) async {
    final type = d.settings?['employment_type'] as String? ?? 'full_time';
    final rate = _amount(d.settings?['rate_per_lecture']);
    final delivered = d.attendance.fold<int>(
      0,
      (sum, a) => sum + ((a['delivered_lectures'] as num?)?.toInt() ?? 0),
    );
    final salary = type == 'per_lecture'
        ? rate * delivered
        : _amount(d.settings?['monthly_salary']);
    final days = (d.settings?['working_days'] as num?)?.toInt() ?? 0;
    final absent = d.attendance.where((a) => a['status'] == 'Absent').length;
    if (days == 0 || absent > days) {
      _message('Set working days and check the absence count first.');
      return;
    }
    final deduction = type == 'per_lecture'
        ? 0.0
        : (salary * absent / days * 100).round() / 100;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Generate monthly payroll?'),
        content: Text(
          '${type == 'per_lecture' ? '$delivered delivered lectures at ${_money(rate)} each. ' : '$absent absent day(s) out of $days working days. '}'
          'Deduction: ${_money(deduction)}. '
          'Net salary: ${_money(salary - deduction)}. '
          'Check attendance before generating this snapshot.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Generate'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await client.from('staff_payroll').insert({
        'academy_id': widget.academyId,
        'staff_id': widget.staffId,
        'payroll_month': _day(month),
        'monthly_salary': salary,
        'working_days': days,
        'absent_days': absent,
        'deduction': deduction,
        'net_salary': ((salary - deduction) * 100).round() / 100,
        'employment_type': type,
        'rate_per_lecture': type == 'per_lecture' ? rate : null,
        'delivered_lectures': delivered,
      });
    }, 'Monthly payroll created.');
  }

  Future<void> _pay(_ProfileData d) async {
    final remaining = _amount(d.payroll?['net_salary']) - d.paid;
    final result = await showDialog<double>(
      context: context,
      builder: (_) => _AmountDialog(
        title: 'Record salary payment',
        amount: remaining.toStringAsFixed(2),
        maximum: remaining,
      ),
    );
    if (result == null || !mounted) return;
    await _run(() async {
      await client.from('staff_salary_payments').insert({
        'academy_id': widget.academyId,
        'payroll_id': d.payroll!['id'],
        'amount': result,
        'paid_on': _day(DateTime.now()),
      });
    }, 'Salary payment recorded.');
  }

  Future<void> _assign(_ProfileData d) async {
    final assigned = d.assignments.map((a) => a['class_id']).toSet();
    final options = d.classes
        .where((c) => !assigned.contains(c['id']))
        .toList();
    if (options.isEmpty) {
      _message('No unassigned classes available.');
      return;
    }
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => StaffAssignmentDialog(classes: options),
    );
    if (result == null || !mounted) return;
    await _run(() async {
      await client.from('teacher_assignments').insert({
        'academy_id': widget.academyId,
        'teacher_id': widget.staffId,
        'class_id': result.$1,
        'subject': result.$2,
        'assigned_by': client.auth.currentUser?.id,
      });
    }, 'Class assigned.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.manage ? 'Staff profile' : 'My staff profile'),
    ),
    body: FutureBuilder<_ProfileData>(
      future: data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Could not load staff details. Check payroll database setup.',
                  ),
                  TextButton(
                    onPressed: _reload,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final d = snap.data!;
        final storedName = (d.profile['full_name'] as String? ?? '').trim();
        final role = d.profile['role'] as String? ?? 'staff';
        final name = storedName.isNotEmpty
            ? storedName
            : role.isEmpty
            ? 'Staff member'
            : '${role[0].toUpperCase()}${role.substring(1)}';
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Panel(
              child: Row(
                children: [
                  Stack(
                    children: [
                      StaffAvatar(
                        name: name,
                        data: d.profile['avatar_data'] as String?,
                        radius: 29,
                      ),
                      if (widget.manage ||
                          client.auth.currentUser?.id == widget.staffId)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: InkWell(
                            onTap: busy ? null : _changePhoto,
                            customBorder: const CircleBorder(),
                            child: const CircleAvatar(
                              radius: 12,
                              backgroundColor: AcademyColors.purple,
                              child: Icon(
                                Icons.camera_alt_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          role.isEmpty
                              ? 'Staff'
                              : '${role[0].toUpperCase()}${role.substring(1)}',
                          style: const TextStyle(
                            color: AcademyColors.purple,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if ((d.profile['email'] as String? ?? '').isNotEmpty)
                          Text(
                            d.profile['email'] as String,
                            style: const TextStyle(color: AcademyColors.muted),
                          ),
                        if ((d.profile['phone'] as String? ?? '').isNotEmpty)
                          Text(d.profile['phone'] as String),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (widget.manage ||
                (role == 'director' &&
                    client.auth.currentUser?.id == widget.staffId))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: busy ? null : () => _editProfile(d),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit profile'),
                ),
              ),
            const SizedBox(height: 12),
            _ProfileTabs(
              selected: tab,
              onChanged: (value) => setState(() => tab = value),
            ),
            const SizedBox(height: 12),
            if (tab == 0) _overview(d),
            if (tab != 0) ...[
              _Panel(
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => _changeMonth(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        MaterialLocalizations.of(
                          context,
                        ).formatMonthYear(month),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _changeMonth(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (d.payrollError != null)
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Attendance and pay could not be loaded.'),
                      Text(
                        d.payrollError!,
                        style: const TextStyle(color: AcademyColors.muted),
                      ),
                      TextButton(
                        onPressed: _reload,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              else if (tab == 1)
                _attendance(d)
              else
                _payView(d),
            ],
            if (busy) const LinearProgressIndicator(),
          ],
        );
      },
    ),
  );

  void _changeMonth(int delta) {
    setState(() {
      month = DateTime(month.year, month.month + delta);
      selectedDay = month;
      data = _load();
    });
  }

  Widget _overview(_ProfileData d) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (d.profile['role'] == 'teacher') ...[
          const Text(
            'Work schedule',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            d.settings?['shift_start'] == null ||
                    d.settings?['shift_end'] == null
                ? 'Shift times are not fully configured.'
                : "Shift ${d.settings!['shift_start']} – ${d.settings!['shift_end']}",
            style: const TextStyle(color: AcademyColors.muted),
          ),
          if (widget.manage && d.payroll == null && d.payrollError == null)
            TextButton.icon(
              onPressed: busy ? null : () => _settings(d),
              icon: const Icon(Icons.schedule_rounded),
              label: Text(
                d.settings == null
                    ? 'Set employment and schedule'
                    : 'Edit work schedule',
              ),
            ),
          if (d.payrollError != null)
            const Text(
              'Could not load work schedule. Open the Pay tab to retry.',
              style: TextStyle(color: AcademyColors.muted, fontSize: 12),
            ),
          if (widget.manage && d.payroll != null)
            const Text(
              'Employment settings are locked here for the selected payroll month.',
              style: TextStyle(color: AcademyColors.muted, fontSize: 12),
            ),
          const Divider(height: 24),
        ],
        const Text(
          'Assigned classes',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (d.assignments.isEmpty) const Text('No classes assigned yet.'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in d.assignments)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AcademyColors.lilac,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  [
                    _classLabel(d, a['class_id']),
                    if ((a['subject'] as String? ?? '').isNotEmpty)
                      a['subject'] as String,
                  ].join(' · '),
                  style: const TextStyle(
                    color: AcademyColors.purple,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        if (widget.manage && d.profile['role'] == 'teacher')
          TextButton.icon(
            onPressed: busy ? null : () => _assign(d),
            icon: const Icon(Icons.add),
            label: const Text('Assign class'),
          ),
      ],
    ),
  );

  String _classLabel(_ProfileData d, dynamic id) {
    final c = d.classes.where((c) => c['id'] == id).firstOrNull;
    return c == null ? 'Class' : "Class ${c['grade']} · ${c['section']}";
  }

  Widget _attendance(_ProfileData d) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Monthly attendance',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final status in ['Present', 'Absent', 'Late', 'Leave'])
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AcademyColors.lilac,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$status  ${d.attendance.where((a) => a['status'] == status).length}',
                  style: const TextStyle(
                    color: AcademyColors.purple,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        if (widget.manage && d.payroll != null)
          const Text(
            'Payroll has been generated for this month. Attendance is read-only here.',
          ),
        if (widget.manage && d.payroll == null) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedDay,
                firstDate: DateTime(month.year, month.month),
                lastDate: DateTime(month.year, month.month + 1, 0),
              );
              if (picked != null && mounted) {
                setState(() => selectedDay = picked);
              }
            },
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(_day(selectedDay)),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final s in ['Present', 'Absent', 'Late', 'Leave'])
                ActionChip(
                  label: Text(s),
                  onPressed: busy ? null : () => _mark(s, d),
                ),
            ],
          ),
        ],
        const Divider(),
        if (d.attendance.isEmpty)
          const Text('No attendance recorded this month.'),
        for (final a in d.attendance)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(a['attendance_date'] as String),
            subtitle: Text(
              '${a['check_in'] ?? '—'} – ${a['check_out'] ?? '—'} · '
              '${a['delivered_lectures'] ?? 0}/${a['scheduled_lectures'] ?? 0} lectures',
            ),
            trailing: Text(a['status'] as String),
          ),
      ],
    ),
  );

  Widget _payView(_ProfileData d) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Monthly pay',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (d.settings != null) ...[
          Text(
            StaffPayTerms.label(
              d.settings!['employment_type'] as String? ?? 'full_time',
            ),
          ),
          Text(
            d.settings!['employment_type'] == 'per_lecture'
                ? 'Rate ${_money(_amount(d.settings!['rate_per_lecture']))} per lecture'
                : 'Salary ${_money(_amount(d.settings!['monthly_salary']))}',
          ),
          Text(
            "${d.settings!['expected_lectures_per_day']} lectures/day · ${d.settings!['working_days']} working days",
          ),
          if (d.settings!['shift_start'] != null ||
              d.settings!['shift_end'] != null)
            Text(
              "Shift ${d.settings!['shift_start'] ?? '—'} – ${d.settings!['shift_end'] ?? '—'}",
            ),
        ],
        if (d.settings == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No pay details set up yet.',
              style: TextStyle(color: AcademyColors.muted),
            ),
          ),
        if (widget.manage && d.payroll == null)
          TextButton(
            onPressed: busy ? null : () => _settings(d),
            child: const Text('Edit employment and pay'),
          ),
        if (d.payroll == null) ...[
          const Text(
            'No pay record prepared for this month.',
            style: TextStyle(
              color: AcademyColors.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Text(
            'Monthly pay deducts absent days. Per-lecture pay uses delivered lectures. Leave and Late are paid for monthly staff under this example policy.',
            style: TextStyle(color: AcademyColors.muted, fontSize: 12),
          ),
          if (widget.manage && d.settings != null)
            FilledButton(
              onPressed: busy ? null : () => _generate(d),
              child: const Text('Generate monthly payroll'),
            ),
        ] else ...[
          const Divider(),
          Text('Base salary  ${_money(_amount(d.payroll!['monthly_salary']))}'),
          if (d.payroll!['employment_type'] == 'per_lecture')
            Text(
              "Delivered ${d.payroll!['delivered_lectures']} lectures × ${_money(_amount(d.payroll!['rate_per_lecture']))}",
            ),
          Text('Absent days  ${d.payroll!['absent_days']}'),
          Text('Deduction  ${_money(_amount(d.payroll!['deduction']))}'),
          Text(
            'Net salary  ${_money(_amount(d.payroll!['net_salary']))}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Text('Paid  ${_money(d.paid)}'),
          Text(
            'Remaining  ${_money(_amount(d.payroll!['net_salary']) - d.paid)}',
          ),
          if (widget.manage && _amount(d.payroll!['net_salary']) > d.paid)
            FilledButton(
              onPressed: busy ? null : () => _pay(d),
              child: const Text('Record payment'),
            ),
          for (final p in d.payments)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_money(_amount(p['amount']))),
              subtitle: Text(p['paid_on'] as String),
            ),
        ],
      ],
    ),
  );
}

class _ProfileTabs extends StatelessWidget {
  const _ProfileTabs({required this.selected, required this.onChanged});
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AcademyColors.lilac,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE8DFF1)),
    ),
    child: Row(
      children: [
        for (final item in [
          (Icons.dashboard_outlined, 'Overview'),
          (Icons.calendar_month_outlined, 'Attendance'),
          (Icons.account_balance_wallet_outlined, 'Pay'),
        ].indexed)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onChanged(item.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 2,
                ),
                decoration: BoxDecoration(
                  color: selected == item.$1
                      ? AcademyColors.purple
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.$2.$1,
                      size: 19,
                      color: selected == item.$1
                          ? Colors.white
                          : AcademyColors.purple,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.$2.$2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected == item.$1
                            ? Colors.white
                            : AcademyColors.deepPurple,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFEAE6EF)),
    ),
    child: child,
  );
}

class _ProfileData {
  const _ProfileData(
    this.profile,
    this.settings,
    this.attendance,
    this.payroll,
    this.payments,
    this.assignments,
    this.classes,
    this.payrollError,
  );
  final Map<String, dynamic> profile;
  final Map<String, dynamic>? settings, payroll;
  final List<Map<String, dynamic>> attendance, payments, assignments, classes;
  final String? payrollError;
  double get paid => payments.fold(0, (sum, p) => sum + _amount(p['amount']));
}

class _PayTermsDialog extends StatefulWidget {
  const _PayTermsDialog({required this.initial});
  final StaffPayTerms initial;
  @override
  State<_PayTermsDialog> createState() => _PayTermsDialogState();
}

class _PayTermsDialogState extends State<_PayTermsDialog> {
  final form = GlobalKey<FormState>();
  late StaffPayTerms terms = widget.initial;
  bool showScheduleError = false;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Employment and work schedule'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StaffPayFields(
              initial: widget.initial,
              onChanged: (value) {
                setState(() {
                  terms = value;
                  if (value.start.isNotEmpty && value.end.isNotEmpty) {
                    showScheduleError = false;
                  }
                });
              },
            ),
            if (showScheduleError)
              const Text(
                'Select both shift start and shift end.',
                style: TextStyle(color: AcademyColors.red),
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
          final hasSchedule = terms.start.isNotEmpty && terms.end.isNotEmpty;
          setState(() => showScheduleError = !hasSchedule);
          if ((form.currentState?.validate() ?? false) && hasSchedule) {
            Navigator.pop(context, terms);
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _AttendanceEntryDialog extends StatefulWidget {
  const _AttendanceEntryDialog({
    required this.status,
    required this.scheduled,
    this.existing,
  });
  final String status;
  final int scheduled;
  final Map<String, dynamic>? existing;
  @override
  State<_AttendanceEntryDialog> createState() => _AttendanceEntryDialogState();
}

class _AttendanceEntryDialogState extends State<_AttendanceEntryDialog> {
  final form = GlobalKey<FormState>();
  late String scheduled =
      (widget.existing?['scheduled_lectures'] ?? widget.scheduled).toString();
  late String delivered = (widget.existing?['delivered_lectures'] ?? 0)
      .toString();
  late String checkIn = (widget.existing?['check_in'] as String? ?? '')
      .split(':')
      .take(2)
      .join(':');
  late String checkOut = (widget.existing?['check_out'] as String? ?? '')
      .split(':')
      .take(2)
      .join(':');
  bool get present => widget.status == 'Present' || widget.status == 'Late';

  String? _time(String? value) {
    if (value == null || value.isEmpty) return null;
    return RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(value)
        ? null
        : 'Use HH:mm';
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Record ${widget.status.toLowerCase()}'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: scheduled,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Scheduled lectures',
              ),
              onChanged: (v) => scheduled = v,
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return n == null || n < 0 || n > 30 ? 'Enter 0–30' : null;
              },
            ),
            const SizedBox(height: 10),
            if (present) ...[
              TextFormField(
                initialValue: delivered,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Delivered lectures',
                ),
                onChanged: (v) => delivered = v,
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  final max = int.tryParse(scheduled) ?? 0;
                  return n == null || n < 0 || n > max
                      ? 'Cannot exceed scheduled lectures'
                      : null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: checkIn,
                decoration: const InputDecoration(
                  labelText: 'Check in (HH:mm, optional)',
                ),
                onChanged: (v) => checkIn = v.trim(),
                validator: _time,
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: checkOut,
                decoration: const InputDecoration(
                  labelText: 'Check out (HH:mm, optional)',
                ),
                onChanged: (v) => checkOut = v.trim(),
                validator: (v) {
                  final error = _time(v);
                  if (error != null) return error;
                  return checkIn.isNotEmpty &&
                          checkOut.isNotEmpty &&
                          checkOut.compareTo(checkIn) <= 0
                      ? 'Check out must follow check in'
                      : null;
                },
              ),
            ],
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
            Navigator.pop(context, <String, dynamic>{
              'scheduled_lectures': int.parse(scheduled),
              'delivered_lectures': present ? int.parse(delivered) : 0,
              'check_in': present && checkIn.isNotEmpty ? checkIn : null,
              'check_out': present && checkOut.isNotEmpty ? checkOut : null,
            });
          }
        },
        child: const Text('Save attendance'),
      ),
    ],
  );
}

class _EditStaffDialog extends StatefulWidget {
  const _EditStaffDialog({required this.name, required this.phone});
  final String name, phone;
  @override
  State<_EditStaffDialog> createState() => _EditStaffDialogState();
}

class _EditStaffDialogState extends State<_EditStaffDialog> {
  final form = GlobalKey<FormState>();
  late String name = widget.name;
  late String phone = widget.phone;

  @override
  Widget build(BuildContext context) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    title: const Text('Edit staff profile'),
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            initialValue: name,
            decoration: const InputDecoration(labelText: 'Full name'),
            onChanged: (v) => name = v.trim(),
            validator: (v) {
              final value = (v ?? '').trim();
              final valid = RegExp(
                r"^[\p{L}\p{M}]+(?:[ .'-][\p{L}\p{M}]+)*$",
                unicode: true,
              );
              return value.length < 2 ||
                      value.length > 80 ||
                      !valid.hasMatch(value)
                  ? 'Enter a valid name (2–80 characters).'
                  : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone (optional)'),
            onChanged: (v) => phone = v.trim(),
            validator: (v) =>
                (v ?? '').isEmpty || RegExp(r'^03\d{9}$').hasMatch(v!.trim())
                ? null
                : 'Use 11 digits starting with 03.',
          ),
        ],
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
            Navigator.pop(context, (name.trim(), phone.trim()));
          }
        },
        child: const Text('Save changes'),
      ),
    ],
  );
}

class StaffAssignmentDialog extends StatefulWidget {
  const StaffAssignmentDialog({super.key, required this.classes});
  final List<Map<String, dynamic>> classes;
  @override
  State<StaffAssignmentDialog> createState() => _AssignmentDialogState();
}

class _AssignmentDialogState extends State<StaffAssignmentDialog> {
  final form = GlobalKey<FormState>();
  late String classId = widget.classes.first['id'] as String;
  String subject = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Assign class and subject'),
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: classId,
            decoration: const InputDecoration(labelText: 'Class'),
            items: [
              for (final c in widget.classes)
                DropdownMenuItem(
                  value: c['id'] as String,
                  child: Text("Class ${c['grade']} · ${c['section']}"),
                ),
            ],
            onChanged: (v) {
              if (v != null) classId = v;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            decoration: const InputDecoration(labelText: 'Subject'),
            onChanged: (v) => subject = v,
            validator: (v) {
              final length = (v ?? '').trim().length;
              return length < 2 || length > 80 ? 'Enter 2–80 characters' : null;
            },
          ),
        ],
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
            Navigator.pop(context, (classId, subject.trim()));
          }
        },
        child: const Text('Assign'),
      ),
    ],
  );
}

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({
    required this.title,
    required this.amount,
    this.maximum,
  });
  final String title, amount;
  final double? maximum;
  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  final form = GlobalKey<FormState>();
  late String amount = widget.amount;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            initialValue: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                RegExp(r'^\d{0,10}(\.\d{0,2})?$'),
              ),
            ],
            decoration: const InputDecoration(labelText: 'Amount (Rs)'),
            onChanged: (v) => amount = v,
            validator: (v) {
              final n = double.tryParse(v ?? '');
              if (n == null ||
                  n < 0 ||
                  (widget.maximum != null && (n <= 0 || n > widget.maximum!))) {
                return 'Enter a valid amount';
              }
              return null;
            },
          ),
        ],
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
            Navigator.pop(context, double.parse(amount));
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}
