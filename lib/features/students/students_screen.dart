import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/academics/grades.dart';
import '../../models/student.dart';
import '../../widgets/section_title.dart';
import '../app_state.dart';

const grades = academyGrades;
final _personNamePattern = RegExp(
  r"^[\p{L}\p{M}]+(?:[ .'-][\p{L}\p{M}]+)*$",
  unicode: true,
);
final _pakistaniMobilePattern = RegExp(r'^03\d{9}$');

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({
    super.key,
    this.openAdmissionOnStart = false,
    this.onAdmissionOpened,
  });
  final bool openAdmissionOnStart;
  final VoidCallback? onAdmissionOpened;
  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  final search = TextEditingController();
  bool refreshing = false;

  @override
  void initState() {
    super.initState();
    if (widget.openAdmissionOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onAdmissionOpened?.call();
        if (context.read<AcademyState>().canManageStudents) {
          _form(context);
        }
      });
    }
  }

  Future<void> _refresh() async {
    if (refreshing) return;
    setState(() => refreshing = true);
    try {
      await context.read<AcademyState>().refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not refresh student records.')),
        );
      }
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AcademyState>();
    return PagePad(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(
            'Students',
            subtitle: '${state.stats['students'] ?? 0} enrolled',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Refresh students',
                  onPressed: refreshing ? null : _refresh,
                  icon: refreshing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                ),
                if (state.canManageStudents)
                  FilledButton.icon(
                    onPressed: state.cloudStudents == null
                        ? null
                        : () => _form(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  ),
              ],
            ),
          ),
          SectionTitle(
            'Student records',
            subtitle: state.cloudRole == 'teacher'
                ? 'Students in your assigned classes.'
                : 'Profiles, results and fee history.',
          ),
          TextField(
            controller: search,
            onChanged: state.filterStudents,
            decoration: InputDecoration(
              hintText: state.cloudRole == 'teacher'
                  ? 'Search student or roll number'
                  : 'Search name, guardian, roll or ID',
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
          if (state.cloudRole == 'teacher') ...[
            const Text(
              'Assigned classes',
              style: TextStyle(
                color: AcademyColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            if (state.assignedClasses.isEmpty)
              const Text(
                'No classes assigned yet.',
                style: TextStyle(color: AcademyColors.muted),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final classroom in state.assignedClasses)
                    ChoiceChip(
                      label: Text(classroom.label),
                      selected: state.selectedClassId == classroom.id,
                      onSelected: (_) => state.selectTeacherClass(classroom.id),
                      labelStyle: TextStyle(
                        color: state.selectedClassId == classroom.id
                            ? Colors.white
                            : AcademyColors.ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      selectedColor: AcademyColors.purple,
                      showCheckmark: false,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFEAE6EF)),
                    ),
                ],
              ),
          ] else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['All classes', ...grades]
                    .map(
                      (g) => Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ChoiceChip(
                          label: Text(g),
                          selected: state.selectedGrade == g,
                          onSelected: (_) => state.selectGrade(g),
                          labelStyle: TextStyle(
                            fontSize: 11,
                            color: state.selectedGrade == g
                                ? Colors.white
                                : AcademyColors.ink,
                          ),
                          selectedColor: AcademyColors.purple,
                          showCheckmark: false,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFFEAE6EF)),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          const SizedBox(height: 14),
          if (state.studentsList.isEmpty)
            EmptyState(
              icon: Icons.school_outlined,
              title: 'No students found',
              message: state.cloudRole == 'teacher'
                  ? state.assignedClasses.isEmpty
                        ? 'Ask your academy to assign a class and section.'
                        : 'No students match this class or search.'
                  : search.text.isEmpty
                  ? 'Add your first student to start managing classes and attendance.'
                  : 'Try another name or admission ID.',
              action: state.canManageStudents && state.cloudStudents != null
                  ? FilledButton.icon(
                      onPressed: () => _form(context),
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('Add student'),
                    )
                  : null,
            )
          else
            ...state.studentsList.map(
              (s) =>
                  _StudentTile(student: s, onTap: () => _profile(context, s)),
            ),
        ],
      ),
    );
  }

  Future<void> _form(BuildContext context, {Student? student}) async {
    final name = TextEditingController(text: student?.name ?? ''),
        guardian = TextEditingController(text: student?.guardian ?? ''),
        phone = TextEditingController(text: student?.phone ?? ''),
        roll = TextEditingController(text: student?.rollNo ?? ''),
        fee = TextEditingController(text: student?.monthlyFee.toString() ?? ''),
        section = TextEditingController(text: student?.section ?? 'A');
    String grade = student?.grade ?? grades.first;
    DateTime admissionDate =
        DateTime.tryParse(student?.admissionDate ?? '') ?? DateTime.now();
    final form = GlobalKey<FormState>();
    bool saving = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: !saving,
      builder: (ctx) => _ControllerOwner(
        controllers: [name, guardian, phone, roll, fee, section],
        child: Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          backgroundColor: AcademyColors.canvas,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * .88,
            ),
            child: StatefulBuilder(
              builder: (ctx, setSheet) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  student == null
                                      ? 'New student admission'
                                      : 'Edit student details',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    color: AcademyColors.ink,
                                  ),
                                  textAlign: TextAlign.start,
                                ),
                                const SizedBox(height: 3),
                                const Text(
                                  'Enter the student and enrollment details.',
                                  style: TextStyle(
                                    color: AcademyColors.muted,
                                    fontSize: 12,
                                  ),
                                  textAlign: TextAlign.start,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: saving ? null : () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close_rounded),
                            color: AcademyColors.muted,
                            tooltip: 'Close',
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'STUDENT DETAILS',
                        style: TextStyle(
                          color: AcademyColors.muted,
                          fontSize: 10,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _field(
                        name,
                        'Student name',
                        capitalization: TextCapitalization.words,
                        validator: _personNameValidator('Student name'),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Class',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AcademyColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: grades
                            .map(
                              (value) => ChoiceChip(
                                label: Text(value),
                                selected: grade == value,
                                onSelected: (_) =>
                                    setSheet(() => grade = value),
                                selectedColor: AcademyColors.purple,
                                backgroundColor: const Color(0xFFF9F7FB),
                                side: BorderSide(
                                  color: grade == value
                                      ? AcademyColors.purple
                                      : const Color(0xFFEAE6EF),
                                ),
                                showCheckmark: false,
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: grade == value
                                      ? Colors.white
                                      : AcademyColors.ink,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 15),
                      _field(
                        guardian,
                        'Guardian name',
                        capitalization: TextCapitalization.words,
                        validator: _personNameValidator('Guardian name'),
                      ),
                      const SizedBox(height: 13),
                      _field(
                        phone,
                        'Phone (11-digit Pakistani mobile)',
                        keyboard: TextInputType.phone,
                        maxLength: 11,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(11),
                        ],
                        validator: (value) {
                          final normalized = value?.trim() ?? '';
                          if (!_pakistaniMobilePattern.hasMatch(normalized)) {
                            return 'Enter an 11-digit mobile number starting with 03.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 13),
                      const Text(
                        'ENROLLMENT DETAILS',
                        style: TextStyle(
                          color: AcademyColors.muted,
                          fontSize: 10,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _field(
                        section,
                        'Section',
                        capitalization: TextCapitalization.characters,
                        maxLength: 12,
                        validator: (value) =>
                            RegExp(
                              r'^[A-Za-z0-9]{1,12}$',
                            ).hasMatch(value?.trim() ?? '')
                            ? null
                            : 'Enter a section such as A or B.',
                      ),
                      const SizedBox(height: 13),
                      _field(
                        roll,
                        'Roll number',
                        maxLength: 32,
                        validator: (value) {
                          final number = value?.trim() ?? '';
                          if (number.isEmpty) return 'Enter a roll number.';
                          if (!RegExp(
                            r'^[\p{L}\p{N}][\p{L}\p{N}/_-]*$',
                            unicode: true,
                          ).hasMatch(number)) {
                            return 'Use letters, numbers, /, _ or -.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 13),
                      _field(
                        fee,
                        'Monthly fee (Rs)',
                        keyboard: TextInputType.number,
                        maxLength: 10,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (value) {
                          final amount = int.tryParse(value?.trim() ?? '');
                          if (amount == null ||
                              amount < 0 ||
                              amount > 2147483647) {
                            return 'Enter a valid whole amount in rupees.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 13),
                      _AdmissionDateField(
                        date: admissionDate,
                        onTap: () async {
                          final first = DateTime(1900);
                          final last = DateTime(2100, 12, 31);
                          final initial =
                              admissionDate.isBefore(first) ||
                                  admissionDate.isAfter(last)
                              ? DateTime.now()
                              : admissionDate;
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: initial,
                            firstDate: first,
                            lastDate: last,
                            helpText: 'Select admission date',
                            cancelText: 'Cancel',
                            confirmText: 'Confirm',
                            builder: (context, child) {
                              final theme = Theme.of(context);
                              return Theme(
                                data: theme.copyWith(
                                  datePickerTheme: DatePickerThemeData(
                                    backgroundColor: Colors.white,
                                    headerBackgroundColor: AcademyColors.purple,
                                    headerForegroundColor: Colors.white,
                                    surfaceTintColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                    headerHeadlineStyle: const TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                    todayBorder: const BorderSide(
                                      color: AcademyColors.purple,
                                    ),
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null && ctx.mounted) {
                            setSheet(() => admissionDate = picked);
                          }
                        },
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!(form.currentState?.validate() ??
                                      false)) {
                                    return;
                                  }
                                  final st = Student(
                                    id: student?.id,
                                    admissionNo:
                                        student?.admissionNo ??
                                        'ADM${DateTime.now().microsecondsSinceEpoch}',
                                    name: name.text.trim(),
                                    guardian: guardian.text.trim(),
                                    phone: phone.text.trim(),
                                    grade: grade,
                                    section: section.text.trim().toUpperCase(),
                                    rollNo: roll.text.trim(),
                                    monthlyFee: int.parse(fee.text.trim()),
                                    admissionDate: _dateString(admissionDate),
                                    status: 'Active',
                                  );
                                  final state = context.read<AcademyState>();
                                  final action = student == null
                                      ? state.addStudent(st)
                                      : state.updateStudent(st);
                                  setSheet(() => saving = true);
                                  try {
                                    final refreshed = await action;
                                    if (student == null) {
                                      search.clear();
                                      state.filterStudents('');
                                      await state.selectGrade('All classes');
                                    }
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            !refreshed
                                                ? 'Student saved. Refresh the list to see the latest records.'
                                                : student == null
                                                ? 'Student added'
                                                : 'Student updated',
                                          ),
                                        ),
                                      );
                                    }
                                  } catch (error) {
                                    final message = error is PostgrestException
                                        ? _studentSaveError(error)
                                        : 'Could not save the student. Please try again.';
                                    if (ctx.mounted) {
                                      setSheet(() => saving = false);
                                    }
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(message)),
                                      );
                                    }
                                  }
                                },
                          child: saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  student == null
                                      ? 'Save student'
                                      : 'Save changes',
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _studentSaveError(PostgrestException error) {
    switch (error.code) {
      case '23505':
        return 'That admission number is already in use for this academy.';
      case '42501':
        return 'Your account does not have permission to save students. Ask an academy director to check your role.';
      case '23503':
        return 'The selected class is not available for this academy. Please sign in again or contact support.';
      default:
        final detail = error.message.trim();
        return detail.isEmpty
            ? 'Could not save the student. Please try again.'
            : 'Could not save the student: $detail';
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? keyboard,
    TextCapitalization capitalization = TextCapitalization.none,
    int? maxLength,
    List<TextInputFormatter> inputFormatters = const [],
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: c,
    keyboardType: keyboard,
    textCapitalization: capitalization,
    inputFormatters: inputFormatters,
    maxLength: maxLength,
    decoration: InputDecoration(labelText: label, counterText: ''),
    validator: validator,
  );

  String? Function(String?) _personNameValidator(String label) => (value) {
    final normalized = value?.trim() ?? '';
    if (normalized.runes.length < 2 || normalized.runes.length > 80) {
      return '$label must be 2–80 letters.';
    }
    if (!_personNamePattern.hasMatch(normalized)) {
      return 'Use letters, spaces, apostrophes or hyphens only.';
    }
    return null;
  };

  String _dateString(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  void _profile(BuildContext context, Student s) {
    final state = context.read<AcademyState>();
    final canManage = state.canManageStudents;
    final isTeacher = state.cloudRole == 'teacher';
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (pageContext) => Scaffold(
          appBar: AppBar(
            title: const Text('Student profile'),
            actions: [
              if (canManage)
                IconButton(
                  tooltip: 'Edit student',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () {
                    Navigator.pop(pageContext);
                    if (mounted) _form(this.context, student: s);
                  },
                ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFEAE6EF)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: AcademyColors.lilac,
                        child: Text(
                          _initials(s.name),
                          style: const TextStyle(
                            color: AcademyColors.purple,
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.name,
                              style: const TextStyle(
                                color: AcademyColors.ink,
                                fontWeight: FontWeight.w800,
                                fontSize: 20,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Student',
                              style: const TextStyle(
                                color: AcademyColors.purple,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFEAE6EF)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Class details',
                        style: TextStyle(
                          color: AcademyColors.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _detail('Class', s.grade),
                      _detail('Section', s.section),
                      _detail(
                        'Roll number',
                        s.rollNo.isEmpty ? 'Not assigned' : s.rollNo,
                      ),
                    ],
                  ),
                ),
                if (!isTeacher) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFEAE6EF)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Student details',
                          style: TextStyle(
                            color: AcademyColors.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _detail('Admission number', s.admissionNo),
                        _detail('Father / guardian', s.guardian),
                        _detail(
                          'Contact',
                          s.phone.isEmpty ? 'Not provided' : s.phone,
                        ),
                        _detail('Monthly fee', 'Rs ${s.monthlyFee}'),
                        _detail('Admission date', s.admissionDate),
                      ],
                    ),
                  ),
                ],
                if (canManage)
                  TextButton.icon(
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: pageContext,
                        builder: (d) => AlertDialog(
                          title: const Text('Archive student?'),
                          content: Text(
                            '${s.name} will be removed from active lists. Historical records will remain.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(d, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(d, true),
                              child: const Text('Archive'),
                            ),
                          ],
                        ),
                      );
                      if (ok != true || !pageContext.mounted) return;
                      try {
                        await state.archiveStudent(s);
                        if (pageContext.mounted) Navigator.pop(pageContext);
                      } catch (_) {
                        if (pageContext.mounted) {
                          ScaffoldMessenger.of(pageContext).showSnackBar(
                            const SnackBar(
                              content: Text('Could not archive the student.'),
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(
                      Icons.archive_outlined,
                      color: AcademyColors.red,
                    ),
                    label: const Text(
                      'Archive student',
                      style: TextStyle(color: AcademyColors.red),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AcademyColors.muted, fontSize: 12),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
  String _initials(String s) => s
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .map((w) => w.isEmpty ? '' : w[0])
      .join()
      .toUpperCase();
}

/// Keeps form controllers alive through the bottom sheet's reverse transition.
class _ControllerOwner extends StatefulWidget {
  const _ControllerOwner({required this.controllers, required this.child});

  final List<TextEditingController> controllers;
  final Widget child;

  @override
  State<_ControllerOwner> createState() => _ControllerOwnerState();
}

class _ControllerOwnerState extends State<_ControllerOwner> {
  @override
  Widget build(BuildContext context) => widget.child;

  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }
}

class _AdmissionDateField extends StatelessWidget {
  const _AdmissionDateField({required this.date, required this.onTap});

  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: Color(0xFFEAE6EF)),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AcademyColors.lilac,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: AcademyColors.purple,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Admission date',
                      style: TextStyle(
                        fontSize: 12,
                        color: AcademyColors.muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      MaterialLocalizations.of(context).formatMediumDate(date),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AcademyColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.expand_more_rounded, color: AcademyColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({required this.student, required this.onTap});
  final Student student;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final initials = student.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((e) => e.isEmpty ? '' : e[0])
        .join()
        .toUpperCase();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xFFEDEAF1)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: AcademyColors.lilac,
              child: Text(
                initials,
                style: const TextStyle(
                  color: AcademyColors.purple,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    student.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Class ${student.grade}  •  Roll ${student.rollNo.isEmpty ? '—' : student.rollNo}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AcademyColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AcademyColors.muted),
          ],
        ),
      ),
    );
  }
}
