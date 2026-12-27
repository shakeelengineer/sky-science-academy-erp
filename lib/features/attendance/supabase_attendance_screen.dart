import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/academics/grades.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/section_title.dart';

class SupabaseAttendanceScreen extends StatefulWidget {
  const SupabaseAttendanceScreen({
    super.key,
    required this.academyId,
    this.teacherOnly = false,
  });
  final String academyId;
  final bool teacherOnly;

  @override
  State<SupabaseAttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceClass {
  const _AttendanceClass(this.id, this.grade, this.section);
  final String id, grade, section;
}

class _AttendanceScreenState extends State<SupabaseAttendanceScreen> {
  final client = Supabase.instance.client;
  static const statuses = ['Present', 'Absent', 'Late', 'Leave'];
  List<_AttendanceClass> classes = [];
  List<Map<String, dynamic>> rows = [];
  String? grade, section, classError, recordError;
  DateTime date = DateTime.now();
  bool loadingClasses = true, loadingRecords = false, markingAll = false;
  final Set<String> savingStudents = {};
  final search = TextEditingController();
  String query = '';
  int requestId = 0;

  bool get busy => markingAll || savingStudents.isNotEmpty;
  List<String> get grades => classes.map((c) => c.grade).toSet().toList();
  List<String> get sections => classes
      .where((c) => c.grade == grade)
      .map((c) => c.section)
      .toSet()
      .toList();
  _AttendanceClass? get selectedClass {
    for (final item in classes) {
      if (item.grade == grade && item.section == section) return item;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void _clearSearch() {
    search.clear();
    query = '';
  }

  String _dateKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  String _dateLabel(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';

  Future<void> _loadClasses() async {
    if (!mounted || busy) return;
    setState(() {
      loadingClasses = true;
      classError = null;
    });
    try {
      Set<String>? assigned;
      if (widget.teacherOnly) {
        final teacherId = client.auth.currentUser?.id;
        if (teacherId == null) {
          assigned = {};
        } else {
          final assignments = await client
              .from('teacher_assignments')
              .select('class_id')
              .eq('academy_id', widget.academyId)
              .eq('teacher_id', teacherId);
          assigned = assignments.map((a) => a['class_id'] as String).toSet();
        }
      }
      final data = await client
          .from('classes')
          .select('id,grade,section')
          .eq('academy_id', widget.academyId);
      final loaded =
          data
              .where((row) => assigned == null || assigned.contains(row['id']))
              .map(
                (row) => _AttendanceClass(
                  row['id'] as String,
                  row['grade'] as String,
                  row['section'] as String,
                ),
              )
              .toList()
            ..sort((a, b) {
              final ai = academyGrades.indexOf(a.grade);
              final bi = academyGrades.indexOf(b.grade);
              final order = ai >= 0 && bi >= 0
                  ? ai.compareTo(bi)
                  : a.grade.compareTo(b.grade);
              return order == 0 ? a.section.compareTo(b.section) : order;
            });
      if (!mounted) return;
      setState(() {
        classes = loaded;
        loadingClasses = false;
        if (!classes.any((c) => c.grade == grade)) {
          grade = classes.isEmpty ? null : classes.first.grade;
          section = null;
        }
        if (!sections.contains(section)) {
          section = sections.isEmpty ? null : sections.first;
        }
      });
      await _loadRecords();
    } catch (_) {
      if (mounted) {
        setState(() {
          loadingClasses = false;
          classError =
              'Could not load classes. Check your connection and retry.';
        });
      }
    }
  }

  Future<void> _loadRecords() async {
    final currentClass = selectedClass;
    final day = _dateKey(date);
    final request = ++requestId;
    if (!mounted) return;
    setState(() {
      rows = [];
      recordError = null;
      loadingRecords = currentClass != null;
    });
    if (currentClass == null) return;
    try {
      final students = await client
          .from('students')
          .select('id,name,roll_no,class_id,status')
          .eq('academy_id', widget.academyId)
          .eq('class_id', currentClass.id)
          .order('name');
      final attendance = await client
          .from('attendance')
          .select('student_id,status')
          .eq('academy_id', widget.academyId)
          .eq('class_id', currentClass.id)
          .eq('attendance_date', day);
      final byStudent = {
        for (final row in attendance)
          row['student_id'] as String: row['status'] as String,
      };
      if (!mounted || request != requestId) return;
      setState(() {
        rows = [
          for (final student in students)
            if (student['status'] == 'Active' ||
                byStudent.containsKey(student['id']))
              <String, dynamic>{
                ...student,
                'class_info': {
                  'grade': currentClass.grade,
                  'section': currentClass.section,
                },
                'attendance_status': byStudent[student['id']] ?? 'Unmarked',
              },
        ];
        loadingRecords = false;
      });
    } catch (_) {
      if (!mounted || request != requestId) return;
      setState(() {
        loadingRecords = false;
        recordError =
            'Could not load attendance. Check your connection and retry.';
      });
    }
  }

  Future<void> _chooseGrade() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _GradePicker(grades: grades, selected: grade),
    );
    if (chosen == null || chosen == grade || !mounted) return;
    setState(() {
      grade = chosen;
      section = sections.isEmpty ? null : sections.first;
      _clearSearch();
    });
    await _loadRecords();
  }

  Future<void> _chooseDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(1900),
      lastDate: DateTime(today.year, today.month, today.day),
      helpText: 'Select attendance date',
    );
    if (picked == null || !mounted) return;
    setState(() {
      date = picked;
      _clearSearch();
    });
    await _loadRecords();
  }

  Future<void> _today() async {
    setState(() {
      date = DateTime.now();
      _clearSearch();
    });
    await _loadRecords();
  }

  Future<void> _saveRows(
    List<Map<String, dynamic>> students,
    String status, {
    bool ignoreExisting = false,
  }) async {
    final day = _dateKey(date);
    final user = client.auth.currentUser;
    if (user == null) throw StateError('Sign in again to save attendance.');
    await client
        .from('attendance')
        .upsert(
          [
            for (final student in students)
              {
                'academy_id': widget.academyId,
                'student_id': student['id'],
                'class_id': student['class_id'],
                'attendance_date': day,
                'status': status,
                'marked_by': user.id,
              },
          ],
          onConflict: 'academy_id,student_id,attendance_date',
          ignoreDuplicates: ignoreExisting,
        );
  }

  Future<void> _mark(Map<String, dynamic> student, String status) async {
    final id = student['id'] as String;
    if (loadingClasses || markingAll || savingStudents.contains(id)) return;
    setState(() => savingStudents.add(id));
    try {
      await _saveRows([student], status);
      if (mounted) {
        setState(() => student['attendance_status'] = status);
        _message('Attendance saved as $status.');
      }
    } catch (_) {
      _message(
        'Could not save attendance. Refresh to check the latest status.',
      );
    } finally {
      if (mounted) setState(() => savingStudents.remove(id));
    }
  }

  Future<void> _markUnmarked() async {
    final unmarked = rows
        .where((r) => r['attendance_status'] == 'Unmarked')
        .toList();
    if (unmarked.isEmpty || busy || loadingClasses) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Mark remaining present?'),
        content: Text(
          'Set ${unmarked.length} unmarked student(s) in this class to Present for ${_dateLabel(date)}? '
          'Existing attendance will stay unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Mark present'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || busy || loadingClasses) return;
    setState(() => markingAll = true);
    try {
      await _saveRows(unmarked, 'Present', ignoreExisting: true);
      await _loadRecords();
      _message('Remaining attendance saved as Present.');
    } catch (_) {
      _message(
        'Could not save attendance. Refresh to check the latest status.',
      );
    } finally {
      if (mounted) setState(() => markingAll = false);
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final counts = {
      for (final status in statuses)
        status: rows.where((row) => row['attendance_status'] == status).length,
    };
    final marked = rows
        .where((row) => row['attendance_status'] != 'Unmarked')
        .length;
    final visibleRows = rows.where((row) {
      final term = query.trim().toLowerCase();
      return term.isEmpty ||
          (row['name'] as String? ?? '').toLowerCase().contains(term) ||
          (row['roll_no'] as String? ?? '').toLowerCase().contains(term);
    }).toList();
    return RefreshIndicator(
      onRefresh: _loadClasses,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          SectionTitle(
            'Daily attendance',
            subtitle: 'Choose a class, section and date to view attendance.',
            trailing: IconButton(
              tooltip: 'Refresh attendance',
              onPressed: busy || loadingClasses ? null : _loadClasses,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
          if (loadingClasses && classes.isEmpty)
            const Center(child: CircularProgressIndicator())
          else if (classError != null)
            _AttendanceRetry(message: classError!, onRetry: _loadClasses)
          else if (classes.isEmpty)
            const EmptyState(
              icon: Icons.school_outlined,
              title: 'No classes available',
              message: 'Add a class and enroll students to take attendance.',
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFEDEAF1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Attendance filter',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _FilterButton(
                          label: 'Class',
                          value: grade == null ? 'Select' : 'Class $grade',
                          icon: Icons.search_rounded,
                          onTap: busy || loadingClasses ? null : _chooseGrade,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('section-$grade-$section'),
                          initialValue: section,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Section',
                          ),
                          items: [
                            for (final value in sections)
                              DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                          ],
                          onChanged: busy || loadingClasses
                              ? null
                              : (value) {
                                  if (value == null || value == section) return;
                                  setState(() {
                                    section = value;
                                    _clearSearch();
                                  });
                                  _loadRecords();
                                },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _FilterButton(
                    label: 'Date',
                    value: _dateLabel(date),
                    icon: Icons.calendar_today_outlined,
                    onTap: busy || loadingClasses ? null : _chooseDate,
                  ),
                  if (_dateKey(date) != _dateKey(DateTime.now()))
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: busy || loadingClasses ? null : _today,
                        child: const Text('Back to today'),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (loadingRecords)
              const Center(child: CircularProgressIndicator())
            else if (recordError != null)
              _AttendanceRetry(message: recordError!, onRetry: _loadRecords)
            else ...[
              _AttendanceSummary(
                counts: counts,
                total: rows.length,
                marked: marked,
                markingAll: markingAll,
                onAllPresent: busy || loadingClasses ? null : _markUnmarked,
              ),
              const SizedBox(height: 14),
              if (rows.isEmpty)
                const EmptyState(
                  icon: Icons.event_available_outlined,
                  title: 'No students found',
                  message:
                      'No students are enrolled in this class and section.',
                )
              else ...[
                Text(
                  'Students · ${rows.length}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: search,
                  decoration: InputDecoration(
                    hintText: 'Search student or roll number',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => setState(_clearSearch),
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                  onChanged: (value) => setState(() => query = value),
                ),
                const SizedBox(height: 10),
                if (visibleRows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No students match your search.'),
                  ),
                for (var index = 0; index < visibleRows.length; index++)
                  _AttendanceStudentCard(
                    student: visibleRows[index],
                    number: index + 1,
                    onMark:
                        loadingClasses ||
                            markingAll ||
                            savingStudents.contains(visibleRows[index]['id'])
                        ? null
                        : (status) => _mark(visibleRows[index], status),
                  ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });
  final String label, value;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: InputDecorator(
      decoration: InputDecoration(labelText: label, enabled: onTap != null),
      child: Row(
        children: [
          Expanded(child: Text(value, overflow: TextOverflow.ellipsis)),
          Icon(icon, size: 18, color: AcademyColors.purple),
        ],
      ),
    ),
  );
}

class _GradePicker extends StatefulWidget {
  const _GradePicker({required this.grades, required this.selected});
  final List<String> grades;
  final String? selected;

  @override
  State<_GradePicker> createState() => _GradePickerState();
}

class _GradePickerState extends State<_GradePicker> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final matches = widget.grades
        .where(
          (g) => 'Class $g'.toLowerCase().contains(query.trim().toLowerCase()),
        )
        .toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FractionallySizedBox(
          heightFactor: .85,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Select class',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search classes',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (value) => setState(() => query = value),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: matches.isEmpty
                      ? const Center(child: Text('No matching classes'))
                      : ListView(
                          children: [
                            for (final grade in matches)
                              ListTile(
                                title: Text('Class $grade'),
                                trailing: grade == widget.selected
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: AcademyColors.purple,
                                      )
                                    : null,
                                onTap: () => Navigator.pop(context, grade),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AttendanceRetry extends StatelessWidget {
  const _AttendanceRetry({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Retry'),
        ),
      ],
    ),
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
  final VoidCallback? onAllPresent;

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
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            _Count(
              label: 'Present',
              value: counts['Present'] ?? 0,
              color: AcademyColors.green,
            ),
            _Count(
              label: 'Absent',
              value: counts['Absent'] ?? 0,
              color: AcademyColors.red,
            ),
            _Count(
              label: 'Late',
              value: counts['Late'] ?? 0,
              color: AcademyColors.amber,
            ),
            _Count(
              label: 'Leave',
              value: counts['Leave'] ?? 0,
              color: AcademyColors.purple,
            ),
            _Count(
              label: 'Unmarked',
              value: total - marked,
              color: AcademyColors.muted,
            ),
            Text(
              '$marked of $total marked',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AcademyColors.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LinearProgressIndicator(
          value: total == 0 ? 0 : marked / total,
          minHeight: 5,
          borderRadius: BorderRadius.circular(8),
        ),
        const SizedBox(height: 11),
        SizedBox(
          width: double.infinity,
          height: 40,
          child: FilledButton.tonalIcon(
            onPressed: markingAll || marked == total ? null : onAllPresent,
            icon: markingAll
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.done_all_rounded, size: 17),
            label: Text(markingAll ? 'Saving…' : 'Mark remaining present'),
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
  final ValueChanged<String>? onMark;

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
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 320 ? 4 : 2;
              final width =
                  (constraints.maxWidth - (columns - 1) * 6) / columns;
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final value in statuses)
                    SizedBox(
                      width: width,
                      child: _StatusButton(
                        label: value,
                        tooltip: value,
                        color: _colorFor(value),
                        selected: status == value,
                        onTap: onMark == null ? null : () => onMark!(value),
                      ),
                    ),
                ],
              );
            },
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
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        height: 40,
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
