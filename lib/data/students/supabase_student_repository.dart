import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/student.dart';
import '../../core/academics/grades.dart';

class SupabaseStudentRepository {
  SupabaseStudentRepository({required this.client, required this.academyId});

  final SupabaseClient client;
  final String academyId;

  Future<List<StudentClassFilter>> teacherClasses() async {
    final teacherId = client.auth.currentUser?.id;
    if (teacherId == null) return [];
    final assignments = await client
        .from('teacher_assignments')
        .select('class_id')
        .eq('academy_id', academyId)
        .eq('teacher_id', teacherId);
    final classIds = assignments
        .map((a) => a['class_id'] as String)
        .toSet()
        .toList();
    if (classIds.isEmpty) return [];
    final rows = await client
        .from('classes')
        .select('id,grade,section')
        .eq('academy_id', academyId)
        .inFilter('id', classIds);
    return rows
        .map(
          (row) => StudentClassFilter(
            id: row['id'] as String,
            grade: row['grade'] as String,
            section: row['section'] as String,
          ),
        )
        .toList()
      ..sort((a, b) {
        final ai = academyGrades.indexOf(a.grade);
        final bi = academyGrades.indexOf(b.grade);
        final gradeOrder = ai >= 0 && bi >= 0
            ? ai.compareTo(bi)
            : a.grade.compareTo(b.grade);
        return gradeOrder == 0 ? a.section.compareTo(b.section) : gradeOrder;
      });
  }

  Future<List<Student>> teacherStudents(List<String> classIds) async {
    if (classIds.isEmpty) return [];
    final rows = await client
        .from('students')
        .select('id,name,roll_no,status,class_info:classes(grade,section)')
        .eq('academy_id', academyId)
        .eq('status', 'Active')
        .inFilter('class_id', classIds)
        .order('name');
    return rows.map(Student.fromSupabase).toList();
  }

  Future<List<Student>> students({
    String query = '',
    String grade = 'All classes',
  }) async {
    final rows = await client
        .from('students')
        .select(
          'id, admission_no, name, guardian, phone, roll_no, monthly_fee, admission_date, status, class_info:classes(grade, section)',
        )
        .eq('academy_id', academyId)
        .eq('status', 'Active')
        .order('name');
    final search = query.trim().toLowerCase();
    return rows.map((row) => Student.fromSupabase(row)).where((student) {
      final gradeMatches = grade == 'All classes' || student.grade == grade;
      final queryMatches =
          search.isEmpty ||
          student.name.toLowerCase().contains(search) ||
          student.admissionNo.toLowerCase().contains(search) ||
          student.guardian.toLowerCase().contains(search);
      return gradeMatches && queryMatches;
    }).toList();
  }

  Future<void> add(Student student) async {
    final classId = await _classId(student);
    await client
        .from('students')
        .insert(student.toSupabase(academyId: academyId, classId: classId));
  }

  Future<void> update(Student student) async {
    final id = student.id;
    if (id is! String) throw StateError('A Supabase student must have a UUID.');
    final classId = await _classId(student);
    await client
        .from('students')
        .update(student.toSupabase(academyId: academyId, classId: classId))
        .eq('academy_id', academyId)
        .eq('id', id);
  }

  Future<void> archive(Student student) async {
    final id = student.id;
    if (id is! String) throw StateError('A Supabase student must have a UUID.');
    await client
        .from('students')
        .update({'status': 'Archived'})
        .eq('academy_id', academyId)
        .eq('id', id);
  }

  Future<String> _classId(Student student) async {
    final row = await client
        .from('classes')
        .upsert({
          'academy_id': academyId,
          'grade': student.grade,
          'section': student.section,
        }, onConflict: 'academy_id,grade,section')
        .select('id')
        .single();
    return row['id'] as String;
  }
}
