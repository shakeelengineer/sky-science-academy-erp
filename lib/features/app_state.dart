import 'package:flutter/foundation.dart';

import '../data/students/supabase_student_repository.dart';
import '../models/student.dart';

class AcademyState extends ChangeNotifier {
  SupabaseStudentRepository? cloudStudents;
  String? cloudRole;

  bool get canManageStudents =>
      cloudRole == 'director' || cloudRole == 'principal';

  List<Student> studentsList = [];
  List<Student> _allStudents = [];
  String _search = '';
  Map<String, Object?> stats = {'students': 0};
  String selectedGrade = 'All classes';

  Future<void> refresh() async {
    final repository = cloudStudents;
    if (repository == null) {
      throw StateError('Sign in to an academy before loading student records.');
    }
    _allStudents = cloudRole == 'teacher'
        ? await repository.teacherStudents()
        : await repository.students();
    stats = {'students': _allStudents.length};
    _applyFilters();
  }

  void filterStudents(String query) {
    _search = query.trim().toLowerCase();
    _applyFilters();
  }

  void _applyFilters() {
    studentsList = _allStudents.where((student) {
      final matchesGrade =
          selectedGrade == 'All classes' || student.grade == selectedGrade;
      final matchesSearch =
          _search.isEmpty ||
          [
            student.name,
            student.guardian,
            student.admissionNo,
            student.rollNo,
          ].any((value) => value.toLowerCase().contains(_search));
      return matchesGrade && matchesSearch;
    }).toList();
    notifyListeners();
  }

  Future<void> selectGrade(String grade) async {
    selectedGrade = grade;
    _applyFilters();
  }

  Future<void> useSupabaseStudents(
    SupabaseStudentRepository repository, {
    required String role,
  }) async {
    cloudStudents = repository;
    cloudRole = role;
    selectedGrade = 'All classes';
    _search = '';
    await refresh();
  }

  Future<bool> addStudent(Student student) async {
    final repository = cloudStudents;
    if (repository == null) throw StateError('No academy is signed in.');
    await repository.add(student);
    return _refreshAfterSave();
  }

  Future<bool> updateStudent(Student student) async {
    final repository = cloudStudents;
    if (repository == null) throw StateError('No academy is signed in.');
    await repository.update(student);
    return _refreshAfterSave();
  }

  Future<bool> archiveStudent(Student student) async {
    final repository = cloudStudents;
    if (repository == null) throw StateError('No academy is signed in.');
    await repository.archive(student);
    return _refreshAfterSave();
  }

  Future<bool> _refreshAfterSave() async {
    try {
      await refresh();
      return true;
    } catch (_) {
      return false;
    }
  }
}
