import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../widgets/section_title.dart';

class SupabaseAttendanceScreen extends StatefulWidget {
  const SupabaseAttendanceScreen({super.key, required this.academyId});
  final String academyId;

  @override
  State<SupabaseAttendanceScreen> createState() =>
      _SupabaseAttendanceScreenState();
}

class _SupabaseAttendanceScreenState extends State<SupabaseAttendanceScreen> {
  final client = Supabase.instance.client;
  late final String day = DateTime.now().toIso8601String().substring(0, 10);
  late Future<List<Map<String, dynamic>>> records = _load();
  static const statuses = ['Present', 'Absent', 'Late', 'Leave'];

  Future<List<Map<String, dynamic>>> _load() async {
    final students = await client
        .from('students')
        .select('id,name,class_id,class_info:classes(name)')
        .eq('status', 'Active')
        .order('name');
    final attendance = await client
        .from('attendance')
        .select('student_id,status')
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

  Future<void> _mark(Map<String, dynamic> student, String status) async {
    try {
      await client.from('attendance').upsert({
        'academy_id': widget.academyId,
        'student_id': student['id'],
        'class_id': student['class_id'],
        'attendance_date': day,
        'status': status,
        'marked_by': client.auth.currentUser!.id,
      }, onConflict: 'academy_id,student_id,attendance_date');
      if (mounted) setState(() => records = _load());
    } on PostgrestException catch (error) {
      if (!mounted) return;
      final message = error.code == '42501'
          ? 'You can only mark attendance for classes assigned to you.'
          : 'Could not save attendance. Check your connection and try again.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save attendance.')),
        );
      }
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
      final rows = snapshot.data!;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionTitle('Attendance', subtitle: day),
          if (rows.isEmpty)
            const Text('No students are available in your assigned classes.'),
          for (final student in rows)
            Card(
              child: ListTile(
                title: Text(student['name'] as String),
                subtitle: Text(
                  student['class_info']?['name'] as String? ?? 'Class',
                ),
                trailing: DropdownButton<String>(
                  value: statuses.contains(student['attendance_status'])
                      ? student['attendance_status'] as String
                      : null,
                  hint: const Text('Mark'),
                  items: statuses
                      .map(
                        (status) => DropdownMenuItem(
                          value: status,
                          child: Text(status),
                        ),
                      )
                      .toList(),
                  onChanged: (status) {
                    if (status != null) _mark(student, status);
                  },
                ),
              ),
            ),
        ],
      );
    },
  );
}
