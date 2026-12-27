import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';

/// Entry point for the existing staff-management interface.
class PendingAttendanceCard extends StatefulWidget {
  const PendingAttendanceCard({super.key, required this.academyId});
  final String academyId;

  @override
  State<PendingAttendanceCard> createState() => _PendingAttendanceCardState();
}

class _PendingAttendanceCardState extends State<PendingAttendanceCard> {
  late Future<int> count = _count();
  Timer? poll;

  @override
  void initState() {
    super.initState();
    poll = Timer.periodic(const Duration(minutes: 1), (_) => _refresh());
  }

  @override
  void dispose() {
    poll?.cancel();
    super.dispose();
  }

  Future<int> _count() async {
    final rows = await Supabase.instance.client
        .from('staff_attendance')
        .select('staff_id')
        .eq('academy_id', widget.academyId)
        .eq('approval_status', 'Pending');
    return rows.length;
  }

  void _refresh() {
    if (mounted) setState(() => count = _count());
  }

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    child: FutureBuilder<int>(
      future: count,
      builder: (context, snapshot) => ListTile(
        leading: const Icon(
          Icons.notifications_active_outlined,
          color: AcademyColors.purple,
        ),
        title: const Text(
          'Attendance approvals',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          snapshot.hasError
              ? 'Could not load pending requests. Open to retry.'
              : snapshot.hasData
              ? '${snapshot.data} pending requests'
              : 'Loading pending requests…',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  StaffAttendanceReviewScreen(academyId: widget.academyId),
            ),
          );
          _refresh();
        },
      ),
    ),
  );
}

class StaffAttendanceReviewScreen extends StatefulWidget {
  const StaffAttendanceReviewScreen({super.key, required this.academyId});
  final String academyId;

  @override
  State<StaffAttendanceReviewScreen> createState() =>
      _StaffAttendanceReviewScreenState();
}

class _StaffAttendanceReviewScreenState
    extends State<StaffAttendanceReviewScreen> {
  final client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> requests = _load();
  bool reviewing = false;

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await client
        .from('staff_attendance')
        .select()
        .eq('academy_id', widget.academyId)
        .eq('approval_status', 'Pending')
        .order('attendance_date', ascending: false);
    if (rows.isEmpty) return [];
    final ids = rows.map((row) => row['staff_id'] as String).toSet().toList();
    final profiles = await client
        .from('profiles')
        .select('id,full_name')
        .eq('academy_id', widget.academyId)
        .inFilter('id', ids);
    final names = {for (final p in profiles) p['id']: p['full_name']};
    return [
      for (final row in rows)
        {...row, 'staff_name': names[row['staff_id']] ?? 'Staff member'},
    ];
  }

  void _refresh() {
    if (mounted) setState(() => requests = _load());
  }

  Future<String?> _reason() async {
    return showDialog<String>(
      context: context,
      builder: (_) => const _RejectionReasonDialog(),
    );
  }

  Future<void> _review(Map<String, dynamic> row, bool approve) async {
    if (reviewing) return;
    setState(() => reviewing = true);
    try {
      final reason = approve ? null : await _reason();
      if (!mounted || (!approve && reason == null)) return;
      final result = await client.functions.invoke(
        'teacher-attendance',
        body: {
          'action': approve ? 'approve' : 'reject',
          'staff_id': row['staff_id'],
          'attendance_date': row['attendance_date'],
          if (!approve) 'rejection_reason': reason,
        },
      );
      final data = result.data;
      if (data is! Map || data['success'] != true) {
        throw Exception(
          data is Map
              ? data['error'] ?? 'Review could not be saved.'
              : 'Unexpected response from attendance service.',
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve ? 'Attendance approved.' : 'Attendance rejected.',
          ),
        ),
      );
      _refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Review could not be saved. Refresh and try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => reviewing = false);
    }
  }

  Future<void> _viewSelfie(String path) async {
    try {
      final Uint8List bytes = await client.storage
          .from('attendance-selfies')
          .download(path);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Check-in selfie'),
          content: Image.memory(bytes, fit: BoxFit.contain),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load the selfie.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Attendance approvals'),
      actions: [
        IconButton(
          onPressed: _refresh,
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: requests,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: _refresh,
              child: const Text('Could not load requests. Retry'),
            ),
          );
        }
        final rows = snapshot.data ?? [];
        if (rows.isEmpty) {
          return const Center(child: Text('No pending attendance requests.'));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final row in rows)
              Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row['staff_name'] as String,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        "${row['attendance_date']} · ${row['status']} · Pending",
                        style: const TextStyle(
                          color: AcademyColors.purple,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (row['check_in_at'] != null)
                        Text('Check-in: ${row['check_in_at']}'),
                      if (row['check_in_distance_m'] != null)
                        Text('Distance: ${row['check_in_distance_m']} m'),
                      if (row['check_in_selfie_path'] is String &&
                          (row['check_in_selfie_path'] as String).isNotEmpty)
                        TextButton.icon(
                          onPressed: () => _viewSelfie(
                            row['check_in_selfie_path'] as String,
                          ),
                          icon: const Icon(Icons.image_outlined),
                          label: const Text('View selfie'),
                        ),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: reviewing
                                ? null
                                : () => _review(row, true),
                            icon: const Icon(Icons.check),
                            label: const Text('Approve'),
                          ),
                          OutlinedButton.icon(
                            onPressed: reviewing
                                ? null
                                : () => _review(row, false),
                            icon: const Icon(Icons.close),
                            label: const Text('Reject'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _RejectionReasonDialog extends StatefulWidget {
  const _RejectionReasonDialog();

  @override
  State<_RejectionReasonDialog> createState() => _RejectionReasonDialogState();
}

class _RejectionReasonDialogState extends State<_RejectionReasonDialog> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Reject attendance'),
    content: TextField(
      controller: controller,
      maxLines: 3,
      decoration: const InputDecoration(labelText: 'Reason for rejection'),
      onChanged: (_) => setState(() {}),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: controller.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, controller.text.trim()),
        child: const Text('Reject'),
      ),
    ],
  );
}
