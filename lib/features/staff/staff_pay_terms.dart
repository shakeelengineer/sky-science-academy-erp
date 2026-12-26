import 'package:flutter/material.dart';

class StaffPayTerms {
  const StaffPayTerms({
    this.type = 'full_time',
    this.salary = '',
    this.rate = '',
    this.days = '26',
    this.lectures = '2',
    this.start = '',
    this.end = '',
  });

  final String type, salary, rate, days, lectures, start, end;

  factory StaffPayTerms.fromRow(Map<String, dynamic> row) => StaffPayTerms(
    type: row['employment_type'] as String? ?? 'full_time',
    salary: row['monthly_salary']?.toString() ?? '',
    rate: row['rate_per_lecture']?.toString() ?? '',
    days: row['working_days']?.toString() ?? '26',
    lectures: row['expected_lectures_per_day']?.toString() ?? '2',
    start: (row['shift_start'] as String? ?? '').split(':').take(2).join(':'),
    end: (row['shift_end'] as String? ?? '').split(':').take(2).join(':'),
  );

  Map<String, dynamic> toRow() => {
    'employment_type': type,
    'monthly_salary': type == 'per_lecture' ? 0 : double.parse(salary),
    'rate_per_lecture': type == 'per_lecture' ? double.parse(rate) : null,
    'working_days': int.parse(days),
    'expected_lectures_per_day': int.parse(lectures),
    'shift_start': start.isEmpty ? null : start,
    'shift_end': end.isEmpty ? null : end,
  };

  static String label(String type) => switch (type) {
    'part_time_monthly' => 'Part-time · monthly',
    'per_lecture' => 'Per lecture',
    _ => 'Full-time · monthly',
  };
}

class StaffPayFields extends StatefulWidget {
  const StaffPayFields({
    super.key,
    required this.initial,
    required this.onChanged,
    this.compact = false,
  });
  final StaffPayTerms initial;
  final ValueChanged<StaffPayTerms> onChanged;
  final bool compact;

  @override
  State<StaffPayFields> createState() => _StaffPayFieldsState();
}

class _StaffPayFieldsState extends State<StaffPayFields> {
  late String type = widget.initial.type;
  late String salary = widget.initial.salary;
  late String rate = widget.initial.rate;
  late String days = widget.initial.days;
  late String lectures = widget.initial.lectures;
  late String start = widget.initial.start;
  late String end = widget.initial.end;

  void _changed() => widget.onChanged(
    StaffPayTerms(
      type: type,
      salary: salary,
      rate: rate,
      days: days,
      lectures: lectures,
      start: start,
      end: end,
    ),
  );

  String? _number(String? v, {int? max}) {
    if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(v ?? '')) {
      return 'Enter an amount with up to 2 decimal places';
    }
    final n = num.tryParse(v ?? '');
    if (n == null || !n.isFinite || n < 0 || n > (max ?? 9999999999)) {
      return 'Enter a valid amount';
    }
    return null;
  }

  String? _integer(String? v, int max) {
    final n = int.tryParse(v ?? '');
    return n == null || n < 1 || n > max ? 'Enter 1–$max' : null;
  }

  Future<void> _pickTime(bool isStart) async {
    final current = isStart ? start : end;
    final parts = current.split(':');
    final initial = parts.length == 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 16,
            minute: int.tryParse(parts[1]) ?? 0,
          )
        : const TimeOfDay(hour: 16, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      initialEntryMode: TimePickerEntryMode.dialOnly,
      helpText: isStart ? 'Select start time' : 'Select end time',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          timePickerTheme: TimePickerThemeData(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (isStart) {
        start = value;
      } else {
        end = value;
      }
    });
    _changed();
  }

  Widget _timeButton(bool isStart) {
    final value = isStart ? start : end;
    final label = isStart ? 'Start time' : 'End time';
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pickTime(isStart),
            icon: const Icon(Icons.schedule_rounded),
            label: Text(value.isEmpty ? label : '$label · $value'),
          ),
        ),
        if (value.isNotEmpty)
          IconButton(
            tooltip: 'Clear $label',
            onPressed: () {
              setState(() {
                if (isStart) {
                  start = '';
                } else {
                  end = '';
                }
              });
              _changed();
            },
            icon: const Icon(Icons.close_rounded),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DropdownButtonFormField<String>(
        initialValue: type,
        decoration: const InputDecoration(labelText: 'Employment / pay type'),
        items: [
          for (final t in ['full_time', 'part_time_monthly', 'per_lecture'])
            DropdownMenuItem(value: t, child: Text(StaffPayTerms.label(t))),
        ],
        onChanged: (v) {
          if (v != null) {
            setState(() => type = v);
            _changed();
          }
        },
      ),
      const SizedBox(height: 10),
      if (type == 'per_lecture')
        TextFormField(
          key: const ValueKey('lecture_rate'),
          initialValue: rate,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Rate per lecture (Rs)'),
          validator: _number,
          onChanged: (v) {
            rate = v.trim();
            _changed();
          },
        )
      else
        TextFormField(
          key: const ValueKey('monthly_salary'),
          initialValue: salary,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Monthly salary (Rs)'),
          validator: _number,
          onChanged: (v) {
            salary = v.trim();
            _changed();
          },
        ),
      if (widget.compact)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          maintainState: true,
          leading: const Icon(Icons.schedule_rounded),
          title: const Text('Work schedule'),
          subtitle: const Text('Working days and shift times'),
          children: [
            TextFormField(
              initialValue: days,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Working days per month',
              ),
              validator: (v) => _integer(v, 31),
              onChanged: (v) {
                days = v.trim();
                _changed();
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: lectures,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Expected lectures per day',
              ),
              validator: (v) => _integer(v, 30),
              onChanged: (v) {
                lectures = v.trim();
                _changed();
              },
            ),
            const SizedBox(height: 10),
            _timeButton(true),
            const SizedBox(height: 10),
            _timeButton(false),
          ],
        ),
      if (!widget.compact) ...[
        const SizedBox(height: 10),
        TextFormField(
          initialValue: days,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Working days per month',
          ),
          validator: (v) => _integer(v, 31),
          onChanged: (v) {
            days = v.trim();
            _changed();
          },
        ),
        const SizedBox(height: 10),
        TextFormField(
          initialValue: lectures,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Expected lectures per day',
          ),
          validator: (v) => _integer(v, 30),
          onChanged: (v) {
            lectures = v.trim();
            _changed();
          },
        ),
        const SizedBox(height: 10),
        _timeButton(true),
        const SizedBox(height: 10),
        _timeButton(false),
      ],
    ],
  );
}
