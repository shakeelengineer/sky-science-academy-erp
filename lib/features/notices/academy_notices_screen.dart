import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/section_title.dart';

class AcademyNoticesScreen extends StatefulWidget {
  const AcademyNoticesScreen({
    super.key,
    required this.academyId,
    required this.canPublish,
  });

  final String academyId;
  final bool canPublish;

  @override
  State<AcademyNoticesScreen> createState() => _AcademyNoticesScreenState();
}

class _AcademyNoticesScreenState extends State<AcademyNoticesScreen> {
  final client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> notices = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await client
        .from('notices')
        .select('id,title,body,is_important,published_at')
        .eq('academy_id', widget.academyId)
        .order('published_at', ascending: false);
    return rows;
  }

  void _refresh() {
    if (!mounted) return;
    final next = _load();
    setState(() {
      notices = next;
    });
  }

  Future<void> _compose() async {
    final draft =
        await showDialog<({String title, String body, bool important})>(
          context: context,
          builder: (_) => const _NoticeDialog(),
        );
    if (draft == null || !mounted) return;
    try {
      await client.from('notices').insert({
        'academy_id': widget.academyId,
        'title': draft.title,
        'body': draft.body,
        'is_important': draft.important,
        'created_by': client.auth.currentUser?.id,
      });
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Notice published.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not publish the notice.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Academy notices'),
      actions: [
        IconButton(
          tooltip: 'Refresh notices',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: notices,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: OutlinedButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry loading notices'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SectionTitle(
              'Notices',
              subtitle: 'Updates for your academy team',
            ),
            if (widget.canPublish)
              FilledButton.icon(
                onPressed: _compose,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Write notice'),
              ),
            const SizedBox(height: 14),
            if (rows.isEmpty)
              const EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'No notices yet',
                message: 'Published notices will appear here.',
              ),
            for (final row in rows)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFEAE6EF)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: AcademyColors.lilac,
                            child: Icon(
                              row['is_important'] == true
                                  ? Icons.priority_high_rounded
                                  : Icons.campaign_outlined,
                              color: AcademyColors.purple,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              row['title'] as String,
                              style: const TextStyle(
                                color: AcademyColors.ink,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${row['is_important'] == true ? 'Important · ' : ''}${(row['published_at'] as String).split('T').first}',
                        style: const TextStyle(
                          color: AcademyColors.muted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(row['body'] as String),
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

class _NoticeDialog extends StatefulWidget {
  const _NoticeDialog();

  @override
  State<_NoticeDialog> createState() => _NoticeDialogState();
}

class _NoticeDialogState extends State<_NoticeDialog> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController();
  final body = TextEditingController();
  bool important = false;

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Write notice'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: title,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: (value) =>
                  (value?.trim().isEmpty ?? true) ? 'Enter a title.' : null,
            ),
            TextFormField(
              controller: body,
              maxLines: 4,
              maxLength: 2000,
              decoration: const InputDecoration(labelText: 'Notice'),
              validator: (value) =>
                  (value?.trim().isEmpty ?? true) ? 'Enter a notice.' : null,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mark as important'),
              value: important,
              onChanged: (value) => setState(() => important = value ?? false),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState?.validate() ?? false) {
            Navigator.pop(context, (
              title: title.text.trim(),
              body: body.text.trim(),
              important: important,
            ));
          }
        },
        child: const Text('Publish'),
      ),
    ],
  );
}
