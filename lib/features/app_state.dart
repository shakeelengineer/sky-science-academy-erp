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
  List<StudentClassFilter> assignedClasses = [];
  String? selectedClassId;

  StudentClassFilter? get selectedTeacherClass =>
      assignedClasses.where((c) => c.id == selectedClassId).firstOrNull;

  Future<void> refresh() async {
    final repository = cloudStudents;
    if (repository == null) {
      throw StateError('Sign in to an academy before loading student records.');
    }
    if (cloudRole == 'teacher') {
      final classes = await repository.teacherClasses();
      final students = await repository.teacherStudents(
        classes.map((c) => c.id).toList(),
      );
      assignedClasses = classes;
      if (!classes.any((c) => c.id == selectedClassId)) {
        selectedClassId = classes.firstOrNull?.id;
      }
      _allStudents = students;
    } else {
      assignedClasses = [];
      selectedClassId = null;
      _allStudents = await repository.students();
    }
    stats = {'students': _allStudents.length};
    _applyFilters();
  }

  void filterStudents(String query) {
    _search = query.trim().toLowerCase();
    _applyFilters();
  }

  void _applyFilters() {
    studentsList = _allStudents.where((student) {
      final matchesGrade = cloudRole == 'teacher'
          ? selectedTeacherClass != null &&
                student.grade == selectedTeacherClass!.grade &&
                student.section == selectedTeacherClass!.section
          : selectedGrade == 'All classes' || student.grade == selectedGrade;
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

  void selectTeacherClass(String id) {
    if (!assignedClasses.any((c) => c.id == id)) return;
    selectedClassId = id;
    _applyFilters();
  }

  Future<void> useSupabaseStudents(
    SupabaseStudentRepository repository, {
    required String role,
  }) async {
    cloudStudents = repository;
    cloudRole = role;
    selectedGrade = 'All classes';
    selectedClassId = null;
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
