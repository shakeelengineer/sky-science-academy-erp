class StudentClassFilter {
  const StudentClassFilter({
    required this.id,
    required this.grade,
    required this.section,
  });
  final String id, grade, section;
  String get label => '$grade · $section';
}

class Student {
  const Student({
    required this.id,
    required this.admissionNo,
    required this.name,
    required this.guardian,
    required this.phone,
    required this.grade,
    required this.section,
    required this.rollNo,
    required this.monthlyFee,
    required this.admissionDate,
    required this.status,
  });

  final String? id;
  final String admissionNo,
      name,
      guardian,
      phone,
      grade,
      section,
      rollNo,
      admissionDate,
      status;
  final int monthlyFee;
  factory Student.fromSupabase(Map<String, dynamic> row) {
    final classInfo = row['class_info'] as Map<String, dynamic>? ?? const {};
    return Student(
      id: row['id'] as String,
      admissionNo: row['admission_no'] as String? ?? '',
      name: row['name'] as String,
      guardian: row['guardian'] as String? ?? '',
      phone: row['phone'] as String? ?? '',
      grade: classInfo['grade'] as String? ?? '',
      section: classInfo['section'] as String? ?? 'A',
      rollNo: row['roll_no'] as String,
      monthlyFee: row['monthly_fee'] as int? ?? 0,
      admissionDate: row['admission_date'] as String? ?? '',
      status: row['status'] as String,
    );
  }

  Map<String, dynamic> toSupabase({
    required String academyId,
    required String classId,
  }) => {
    'academy_id': academyId,
    'class_id': classId,
    'admission_no': admissionNo,
    'name': name,
    'guardian': guardian,
    'phone': phone,
    'roll_no': rollNo,
    'monthly_fee': monthlyFee,
    'admission_date': admissionDate,
    'status': status,
  };
}
