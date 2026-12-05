import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/academics/grades.dart';
import '../../widgets/section_title.dart';

class SupabaseAttendanceScreen extends StatefulWidget {
  const SupabaseAttendanceScreen({super.key, required this.academyId});
  final String academyId;

  @override
  SupabaseAttendanceScreenState createState() =>
      SupabaseAttendanceScreenState();
}

class SupabaseAttendanceScreenState extends State<SupabaseAttendanceScreen> {
  final client = Supabase.instance.client;
  static const grades = ['All classes', ...academyGrades];
  static const statuses = ['Present', 'Absent', 'Late', 'Leave'];
  late final String day = DateTime.now().toIso8601String().substring(0, 10);
  late Future<List<Map<String, dynamic>>> records = _load();
  String selectedGrade = 'All classes';
  bool markingAll = false;

  Future<List<Map<String, dynamic>>> _load() async {
    final students = await client
        .from('students')
        .select(
          'id,name,roll_no,class_id,class_info:classes(grade,section,name)',
        )
        .eq('academy_id', widget.academyId)
        .eq('status', 'Active')
        .order('name');
    final attendance = await client
        .from('attendance')
        .select('student_id,status')
        .eq('academy_id', widget.academyId)
        .eq('attendance_date', day);
    final byStudent = {
      for (final row in attendance)
        row['student_id'] as String: row['status'] as String,
    };
    return students
        .map(
          (row) => <String, dynamic>{
            ...row,
            'attendance_status': byStudent[row['id']] ?? 'Unmarked',
          },
        )
        .toList();
  }

  Future<void> refresh() async {
    final latest = _load();
    setState(() => records = latest);
    await latest;
  }

  void reload() {
    if (mounted) setState(() => records = _load());
  }

  List<Map<String, dynamic>> _forGrade(List<Map<String, dynamic>> rows) =>
      selectedGrade == 'All classes'
      ? rows
      : rows.where((row) => _grade(row) == selectedGrade).toList();

  String _grade(Map<String, dynamic> row) =>
      (row['class_info'] as Map<String, dynamic>?)?['grade'] as String? ?? '';

  Future<void> _save(Map<String, dynamic> student, String status) async {
    await client.from('attendance').upsert({
      'academy_id': widget.academyId,
      'student_id': student['id'],
      'class_id': student['class_id'],
      'attendance_date': day,
      'status': status,
      'marked_by': client.auth.currentUser!.id,
    }, onConflict: 'academy_id,student_id,attendance_date');
  }

  Future<void> _mark(Map<String, dynamic> student, String status) async {
    try {
      await _save(student, status);
      reload();
    } on PostgrestException catch (error) {
      _showSaveError(error);
    } catch (_) {
      _showMessage('Could not save attendance. Check your connection.');
    }
  }

  Future<void> _markAllPresent(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty || markingAll) return;
    setState(() => markingAll = true);
    try {
      for (final row in rows) {
        await _save(row, 'Present');
      }
      reload();
      _showMessage('Attendance marked present for ${rows.length} students.');
    } on PostgrestException catch (error) {
      _showSaveError(error);
      reload();
    } catch (_) {
      _showMessage('Could not mark all present. Check your connection.');
      reload();
    } finally {
      if (mounted) setState(() => markingAll = false);
    }
  }

  void _showSaveError(PostgrestException error) {
    final message = error.code == '42501'
        ? 'You can only mark attendance for classes assigned to you.'
        : 'Could not save attendance. Check your connection and try again.';
    _showMessage(message);
  }

  void _showMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: records,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(child: Text('Could not load attendance records.'));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final rows = _forGrade(snapshot.data!);
      final counts = {
        for (final status in statuses)
          status: rows
              .where((row) => row['attendance_status'] == status)
              .length,
      };
      final marked =
          rows.length -
          rows.where((row) => row['attendance_status'] == 'Unmarked').length;
      return RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: [
            SectionTitle(
              'Daily attendance',
              subtitle: 'Today · ${day.split('-').reversed.join(' / ')}',
            ),
            const Text(
              'Tap a status for each student. Changes save instantly.',
              style: TextStyle(color: AcademyColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final grade in grades)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          grade == 'All classes' ? grade : 'Class $grade',
                        ),
                        selected: selectedGrade == grade,
                        onSelected: (_) =>
                            setState(() => selectedGrade = grade),
                        selectedColor: AcademyColors.purple,
                        backgroundColor: Colors.white,
                        showCheckmark: false,
                        side: BorderSide(
                          color: selectedGrade == grade
                              ? AcademyColors.purple
                              : const Color(0xFFEAE6EF),
                        ),
                        labelStyle: TextStyle(
                          color: selectedGrade == grade
                              ? Colors.white
                              : AcademyColors.ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _AttendanceSummary(
              counts: counts,
              total: rows.length,
              marked: marked,
              markingAll: markingAll,
              onAllPresent: () => _markAllPresent(rows),
            ),
            const SizedBox(height: 14),
            if (rows.isEmpty)
              const EmptyState(
                icon: Icons.event_available_outlined,
                title: 'No students in this class',
                message: 'Add a student admission to see them here.',
              )
            else
              for (var index = 0; index < rows.length; index++)
                _AttendanceStudentCard(
                  student: rows[index],
                  number: index + 1,
                  onMark: (status) => _mark(rows[index], status),
                ),
            if (rows.isNotEmpty && marked < rows.length)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${rows.length - marked} student(s) still unmarked',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AcademyColors.muted,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _AttendanceSummary extends StatelessWidget {
  const _AttendanceSummary({
    required this.counts,
    required this.total,
    required this.marked,
    required this.markingAll,
    required this.onAllPresent,
  });
  final Map<String, int> counts;
  final int total, marked;
  final bool markingAll;
  final VoidCallback onAllPresent;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: const Color(0xFFEDEAF1)),
    ),
    child: Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _Count(
              label: 'P',
              value: counts['Present'] ?? 0,
              color: AcademyColors.green,
            ),
            _Count(
              label: 'A',
              value: counts['Absent'] ?? 0,
              color: AcademyColors.red,
            ),
            _Count(
              label: 'L',
              value: counts['Late'] ?? 0,
              color: AcademyColors.amber,
            ),
            _Count(
              label: 'Lv',
              value: counts['Leave'] ?? 0,
              color: AcademyColors.purple,
            ),
            Text(
              '$marked / $total',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AcademyColors.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        SizedBox(
          width: double.infinity,
          height: 40,
          child: FilledButton.tonalIcon(
            onPressed: markingAll || total == 0 ? null : onAllPresent,
            icon: markingAll
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.done_all_rounded, size: 17),
            label: Text(markingAll ? 'Saving…' : 'All present'),
          ),
        ),
      ],
    ),
  );
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(width: 3),
      Text(
        '$value',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    ],
  );
}

class _AttendanceStudentCard extends StatelessWidget {
  const _AttendanceStudentCard({
    required this.student,
    required this.number,
    required this.onMark,
  });
  final Map<String, dynamic> student;
  final int number;
  final ValueChanged<String> onMark;

  static const statuses = ['Present', 'Absent', 'Late', 'Leave'];

  @override
  Widget build(BuildContext context) {
    final name = student['name'] as String? ?? 'Student';
    final status = student['attendance_status'] as String? ?? 'Unmarked';
    final classInfo =
        student['class_info'] as Map<String, dynamic>? ?? const {};
    final grade = classInfo['grade'] as String? ?? '';
    final section = classInfo['section'] as String? ?? '';
    final roll = student['roll_no'] as String? ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEDEAF1)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: AcademyColors.lilac,
                child: Text(
                  _initials(name),
                  style: const TextStyle(
                    color: AcademyColors.purple,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$number. $name',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AcademyColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Class $grade $section  ·  Roll ${roll.isEmpty ? '—' : roll}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AcademyColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (status != 'Unmarked')
                Text(
                  status,
                  style: TextStyle(
                    color: _colorFor(status),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final value in statuses)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _StatusButton(
                      label: value == 'Leave' ? 'Lv' : value[0],
                      tooltip: value,
                      color: _colorFor(value),
                      selected: status == value,
                      onTap: () => onMark(value),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _initials(String value) => value
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .where((part) => part.isNotEmpty)
      .map((part) => part.characters.first.toUpperCase())
      .join();

  Color _colorFor(String value) => switch (value) {
    'Present' => AcademyColors.green,
    'Absent' => AcademyColors.red,
    'Late' => AcademyColors.amber,
    'Leave' => AcademyColors.purple,
    _ => AcademyColors.muted,
  };
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({
    required this.label,
    required this.tooltip,
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final String label, tooltip;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: .12) : AcademyColors.canvas,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: selected ? color : const Color(0xFFEDEAF1)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? color : AcademyColors.muted,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ),
  );
}
