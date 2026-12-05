import 'package:flutter/foundation.dart';

import '../data/students/supabase_student_repository.dart';
import '../models/student.dart';

class AcademyState extends ChangeNotifier {
  SupabaseStudentRepository? cloudStudents;
  String? cloudRole;

  bool get canManageStudents =>
      cloudRole == 'director' || cloudRole == 'principal';

  List<Student> studentsList = [];
  Map<String, Object?> stats = {'students': 0};
  String selectedGrade = 'All classes';

  Future<void> refresh() async {
    final repository = cloudStudents;
    if (repository == null) {
      throw StateError('Sign in to an academy before loading student records.');
    }
    studentsList = await repository.students(grade: selectedGrade);
    stats = {'students': studentsList.length};
    notifyListeners();
  }

  Future<void> filterStudents(String query) async {
    final repository = cloudStudents;
    if (repository == null) return;
    studentsList = await repository.students(
      query: query,
      grade: selectedGrade,
    );
    notifyListeners();
  }

  Future<void> selectGrade(String grade) async {
    selectedGrade = grade;
    await refresh();
  }

  Future<void> useSupabaseStudents(
    SupabaseStudentRepository repository, {
    required String role,
  }) async {
    cloudStudents = repository;
    cloudRole = role;
    selectedGrade = 'All classes';
    await refresh();
  }

  Future<void> addStudent(Student student) async {
    final repository = cloudStudents;
    if (repository == null) throw StateError('No academy is signed in.');
    await repository.add(student);
    await refresh();
  }

  Future<void> updateStudent(Student student) async {
    final repository = cloudStudents;
    if (repository == null) throw StateError('No academy is signed in.');
    await repository.update(student);
    await refresh();
  }

  Future<void> archiveStudent(Student student) async {
    final repository = cloudStudents;
    if (repository == null) throw StateError('No academy is signed in.');
    await repository.archive(student);
    await refresh();
  }
}
