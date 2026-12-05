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
  const StudentsScreen({super.key});
  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  final search = TextEditingController();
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
            trailing: state.canManageStudents
                ? FilledButton.icon(
                    onPressed: state.cloudStudents == null
                        ? null
                        : () => _form(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  )
                : null,
          ),
          const SectionTitle(
            'Student records',
            subtitle: 'Profiles, results and fee history.',
          ),
          TextField(
            controller: search,
            onChanged: state.filterStudents,
            decoration: const InputDecoration(
              hintText: 'Search name, guardian or ID',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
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
              message: search.text.isEmpty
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
        phone = TextEditingController(text: student?.phone ?? '');
    String grade = student?.grade ?? grades.first;
    final form = GlobalKey<FormState>();
    bool saving = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: !saving,
      builder: (ctx) => _ControllerOwner(
        controllers: [name, guardian, phone],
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
                              crossAxisAlignment: CrossAxisAlignment.center,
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
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 3),
                                const Text(
                                  'Admission ID is assigned automatically.',
                                  style: TextStyle(
                                    color: AcademyColors.muted,
                                    fontSize: 12,
                                  ),
                                  textAlign: TextAlign.center,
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
                                    section: student?.section ?? 'A',
                                    rollNo: student?.rollNo ?? '',
                                    monthlyFee: student?.monthlyFee ?? 0,
                                    admissionDate:
                                        student?.admissionDate ??
                                        DateTime.now()
                                            .toIso8601String()
                                            .substring(0, 10),
                                    status: 'Active',
                                  );
                                  final state = context.read<AcademyState>();
                                  final action = student == null
                                      ? state.addStudent(st)
                                      : state.updateStudent(st);
                                  setSheet(() => saving = true);
                                  try {
                                    await action;
                                    if (student == null) {
                                      search.clear();
                                      await state.selectGrade('All classes');
                                    }
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            student == null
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
  void _profile(BuildContext context, Student s) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AcademyColors.lilac,
                  child: Text(
                    _initials(s.name),
                    style: const TextStyle(
                      color: AcademyColors.purple,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        'Class ${s.grade}  •  Roll ${s.rollNo.isEmpty ? '—' : s.rollNo}',
                        style: const TextStyle(
                          color: AcademyColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (context.read<AcademyState>().canManageStudents)
                  IconButton(
                    onPressed: () => _form(context, student: s),
                    icon: const Icon(Icons.edit_outlined),
                  ),
              ],
            ),
            const Divider(height: 25),
            _detail('Admission number', s.admissionNo),
            _detail('Father / guardian', s.guardian),
            _detail('Contact', s.phone.isEmpty ? 'Not provided' : s.phone),
            _detail('Monthly fee', 'Rs ${s.monthlyFee}'),
            _detail('Admission date', s.admissionDate),
            const SizedBox(height: 8),
            if (context.read<AcademyState>().canManageStudents)
              TextButton.icon(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: ctx,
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
                  if (ok == true && ctx.mounted) {
                    try {
                      await context.read<AcademyState>().archiveStudent(s);
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Could not archive the student.'),
                          ),
                        );
                      }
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
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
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
