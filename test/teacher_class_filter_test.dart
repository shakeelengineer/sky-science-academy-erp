import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sky_science_academy_erp/data/students/supabase_student_repository.dart';
import 'package:sky_science_academy_erp/features/app_state.dart';
import 'package:sky_science_academy_erp/models/student.dart';

class _TeacherRepository extends SupabaseStudentRepository {
  _TeacherRepository()
    : super(
        client: SupabaseClient('http://localhost', 'test'),
        academyId: 'academy',
      );

  @override
  Future<List<StudentClassFilter>> teacherClasses() async => const [
    StudentClassFilter(id: 'a', grade: '12th', section: 'A'),
    StudentClassFilter(id: 'b', grade: '12th', section: 'B'),
    StudentClassFilter(id: 'c', grade: '12th', section: 'C'),
  ];

  @override
  Future<List<Student>> teacherStudents(List<String> classIds) async => [
    for (final section in ['A', 'B'])
      Student(
        id: section,
        admissionNo: '',
        name: 'Student $section',
        guardian: '',
        phone: '',
        grade: '12th',
        section: section,
        rollNo: '1',
        monthlyFee: 0,
        admissionDate: '',
        status: 'Active',
      ),
  ];
}

void main() {
  test(
    'teacher filters use assigned sections, including empty classes',
    () async {
      final state = AcademyState();
      await state.useSupabaseStudents(_TeacherRepository(), role: 'teacher');
      expect(state.assignedClasses.map((c) => c.id), ['a', 'b', 'c']);
      expect(state.studentsList.single.section, 'A');
      state.selectTeacherClass('b');
      expect(state.studentsList.single.section, 'B');
      await state.refresh();
      expect(state.selectedClassId, 'b');
      state.selectTeacherClass('c');
      expect(state.studentsList, isEmpty);
      state.selectTeacherClass('not-assigned');
      expect(state.selectedClassId, 'c');
      state.dispose();
    },
  );
}
