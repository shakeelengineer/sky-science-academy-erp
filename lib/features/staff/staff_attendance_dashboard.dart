import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';

String _dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class StaffAttendanceDashboard extends StatefulWidget {
  const StaffAttendanceDashboard({
    super.key,
    required this.academyId,
    this.staffId,
    this.overview = false,
  });

  final String academyId;
  final String? staffId;
  final bool overview;

  @override
  State<StaffAttendanceDashboard> createState() =>
      _StaffAttendanceDashboardState();
}

class _StaffAttendanceDashboardState extends State<StaffAttendanceDashboard> {
  final client = Supabase.instance.client;
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime day = DateTime.now();
  int? selectedDate;
  late Future<List<Map<String, dynamic>>> records = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    if (widget.overview) {
      final attendance = await client
          .from('staff_attendance')
          .select()
          .eq('academy_id', widget.academyId)
          .eq('attendance_date', _dateKey(day));
      final profiles = await client
          .from('profiles')
          .select('id,full_name,role,is_active')
          .eq('academy_id', widget.academyId)
          .order('full_name');
      final byStaff = {for (final row in attendance) row['staff_id']: row};
      return [
        for (final profile in profiles)
          if (profile['is_active'] == true)
            {
              ...?byStaff[profile['id']],
              'staff_name': profile['full_name'] ?? 'Staff member',
              'status': byStaff[profile['id']]?['status'] ?? 'Unmarked',
            },
      ];
    }
    final id = widget.staffId ?? client.auth.currentUser?.id;
    if (id == null) throw StateError('No staff profile is signed in.');
    final rows = await client
        .from('staff_attendance')
        .select()
        .eq('academy_id', widget.academyId)
        .eq('staff_id', id)
        .gte('attendance_date', _dateKey(month))
        .lt('attendance_date', _dateKey(DateTime(month.year, month.month + 1)))
        .order('attendance_date', ascending: false);
    return rows;
  }

  void _refresh() {
    if (!mounted) return;
    final next = _load();
    setState(() {
      records = next;
    });
  }

  void _move(int delta) {
    if (widget.overview) {
      day = DateTime(day.year, day.month, day.day + delta);
    } else {
      month = DateTime(month.year, month.month + delta);
      selectedDate = null;
    }
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.overview ? 'Staff attendance' : 'My attendance'),
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: records,
      builder: (context, snapshot) {
        final rows = snapshot.data ?? const <Map<String, dynamic>>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              widget.overview ? 'Attendance overview' : 'My attendance',
              style: const TextStyle(
                fontSize: 22,
                color: AcademyColors.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.overview
                  ? 'Daily staff records'
                  : 'Your monthly attendance and check-in',
              style: const TextStyle(color: AcademyColors.muted),
            ),
            const SizedBox(height: 16),
            _AttendancePanel(
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => _move(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      widget.overview
                          ? MaterialLocalizations.of(
                              context,
                            ).formatMediumDate(day)
                          : MaterialLocalizations.of(
                              context,
                            ).formatMonthYear(month),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _move(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (snapshot.connectionState != ConnectionState.done)
              const Center(child: CircularProgressIndicator())
            else if (snapshot.hasError)
              _AttendancePanel(
                child: Column(
                  children: [
                    const Text('Attendance could not be loaded.'),
                    TextButton(
                      onPressed: _refresh,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              )
            else ...[
              if (!widget.overview) ...[
                const Text(
                  'Attendance calendar',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                _MonthCalendar(
                  month: month,
                  records: rows,
                  selected: selectedDate,
                  onSelect: (value) => setState(
                    () => selectedDate = selectedDate == value ? null : value,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (!widget.overview)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in ['Present', 'Late', 'Absent', 'Leave'])
                      _AttendanceCount(
                        label: status,
                        count: rows.where((r) => r['status'] == status).length,
                      ),
                  ],
                ),
              const SizedBox(height: 14),
              const Text(
                'Recorded attendance',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (rows.isEmpty)
                const _AttendancePanel(
                  child: Text(
                    'No attendance records for this period.',
                    style: TextStyle(color: AcademyColors.muted),
                  ),
                ),
              for (final row in rows.where(
                (row) =>
                    selectedDate == null ||
                    row['attendance_date'] ==
                        _dateKey(
                          DateTime(month.year, month.month, selectedDate!),
                        ),
              ))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _AttendancePanel(
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: AcademyColors.lilac,
                          child: Icon(
                            Icons.event_note_outlined,
                            color: AcademyColors.purple,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.overview
                                ? row['staff_name'] as String
                                : row['attendance_date'] as String,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          row['status'] as String,
                          style: const TextStyle(
                            color: AcademyColors.purple,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (widget.overview)
                const _AttendancePanel(
                  child: Text(
                    'Directors and principals can review pending requests in Staff Management.',
                    style: TextStyle(color: AcademyColors.muted, fontSize: 13),
                  ),
                ),
            ],
          ],
        );
      },
    ),
  );
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({
    required this.month,
    required this.records,
    required this.selected,
    required this.onSelect,
  });

  final DateTime month;
  final List<Map<String, dynamic>> records;
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month);
    final offset = first.weekday - 1;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final cells = ((offset + days + 6) ~/ 7) * 7;
    final statuses = {
      for (final row in records) row['attendance_date']: row['status'],
    };
    return _AttendancePanel(
      child: Column(
        children: [
          Row(
            children: [
              for (final label in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: AcademyColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (int week = 0; week < cells ~/ 7; week++)
            Row(
              children: [
                for (int column = 0; column < 7; column++)
                  Expanded(
                    child: _calendarDay(
                      context,
                      week * 7 + column - offset + 1,
                      days,
                      statuses,
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 6),
          const Text(
            'Select a date to filter records',
            style: TextStyle(color: AcademyColors.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _calendarDay(
    BuildContext context,
    int day,
    int days,
    Map<dynamic, dynamic> statuses,
  ) {
    if (day < 1 || day > days) return const SizedBox(height: 40);
    final status = statuses[_dateKey(DateTime(month.year, month.month, day))];
    final active = selected == day;
    return Semantics(
      label: 'Day $day, ${status ?? 'No record'}',
      selected: active,
      child: InkWell(
        onTap: () => onSelect(day),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 40,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: active ? AcademyColors.purple : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$day',
                style: TextStyle(
                  color: active ? Colors.white : AcademyColors.ink,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: status == null
                      ? Colors.transparent
                      : active
                      ? Colors.white
                      : status == 'Absent'
                      ? AcademyColors.red
                      : status == 'Late'
                      ? AcademyColors.amber
                      : AcademyColors.green,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttendancePanel extends StatelessWidget {
  const _AttendancePanel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFEAE6EF)),
    ),
    child: child,
  );
}

class _AttendanceCount extends StatelessWidget {
  const _AttendanceCount({required this.label, required this.count});
  final String label;
  final int count;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: AcademyColors.lilac,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      '$label  $count',
      style: const TextStyle(
        color: AcademyColors.purple,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
