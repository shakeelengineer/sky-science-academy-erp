import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import 'staff_attendance_dashboard.dart';
import 'selfie_preview_screen.dart';

/// The teacher's landing page, including a local selfie preview.
class TeacherAttendanceHome extends StatefulWidget {
  const TeacherAttendanceHome({
    super.key,
    required this.academyId,
    required this.fullName,
  });

  final String academyId;
  final String fullName;

  @override
  State<TeacherAttendanceHome> createState() => _TeacherAttendanceHomeState();
}

class _TeacherAttendanceHomeState extends State<TeacherAttendanceHome> {
  DateTime now = DateTime.now();
  Timer? clock;
  Uint8List? _pendingSelfie;
  Position? _pendingLocation;
  bool _locating = false;
  bool _uploadingSelfie = false;
  String? _uploadedSelfiePath;
  bool _checkInSubmitted = false;
  late Future<Map<String, dynamic>?> today = _loadToday();

  Future<Map<String, dynamic>?> _loadToday() async {
    final client = Supabase.instance.client;
    final id = client.auth.currentUser?.id;
    if (id == null) throw StateError('No signed-in staff member.');
    final date =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return client
        .from('staff_attendance')
        .select('status,check_in,check_out')
        .eq('academy_id', widget.academyId)
        .eq('staff_id', id)
        .eq('attendance_date', date)
        .maybeSingle();
  }

  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      final next = DateTime.now();
      final newDay =
          next.year != now.year ||
          next.month != now.month ||
          next.day != now.day;
      setState(() {
        now = next;
        if (newDay) today = _loadToday();
      });
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    super.dispose();
  }

  void _refresh() {
    final next = _loadToday();
    setState(() => today = next);
  }

  void _history() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => StaffAttendanceDashboard(academyId: widget.academyId),
    ),
  );

  Future<Position> _captureLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const _LocationServicesDisabled();
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw StateError('Location permission was denied.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw StateError(
        'Location permission is permanently denied. Enable it in app settings.',
      );
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    if (!position.accuracy.isFinite || position.accuracy <= 0) {
      throw StateError('GPS accuracy is unavailable. Please try again.');
    }
    if (position.accuracy > 100) {
      throw StateError(
        'GPS accuracy is too low (${position.accuracy.toStringAsFixed(1)}m). '
        'Move to an open area and try again.',
      );
    }
    final ageSeconds = DateTime.now().difference(position.timestamp).inSeconds;
    if (ageSeconds > 120 || ageSeconds < -30) {
      throw StateError('GPS reading is outdated. Please try again.');
    }
    return position;
  }

  Future<void> _uploadSelfie() async {
    if (_uploadingSelfie || _checkInSubmitted) return;

    final image = _pendingSelfie;
    final position = _pendingLocation;

    if (image == null || position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please capture selfie and GPS first.')),
      );
      return;
    }

    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;

    if (userId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please sign in again.')));
      return;
    }

    setState(() => _uploadingSelfie = true);

    try {
      var path = _uploadedSelfiePath;
      if (path == null) {
        path =
            '${widget.academyId}/$userId/checkin_${DateTime.now().toUtc().microsecondsSinceEpoch}.jpg';
        await client.storage
            .from('attendance-selfies')
            .uploadBinary(
              path,
              image,
              fileOptions: const FileOptions(
                contentType: 'image/jpeg',
                upsert: false,
              ),
            );
        if (!mounted) return;
        setState(() => _uploadedSelfiePath = path);
      }

      final result = await client.functions.invoke(
        'teacher-attendance',
        body: {
          'action': 'check_in',
          'selfie_path': path,
          'latitude': position.latitude,
          'longitude': position.longitude,
          'accuracy_m': position.accuracy,
          'location_captured_at': position.timestamp.toUtc().toIso8601String(),
        },
      );

      final data = result.data;
      if (data is! Map || data['success'] != true) {
        throw Exception(
          data is Map
              ? data['error'] ?? 'Check-in submission failed.'
              : 'Invalid server response.',
        );
      }

      if (!mounted) return;
      setState(() => _checkInSubmitted = true);
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            data['message']?.toString() ?? 'Check-in recorded successfully.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Check-in failed: $e')));
    } finally {
      if (mounted) {
        setState(() => _uploadingSelfie = false);
      }
    }
  }

  Future<void> _openSelfie() async {
    if (_locating || _uploadingSelfie) return;
    setState(() => _locating = true);
    try {
      if (_pendingSelfie == null || _pendingLocation != null) {
        final image = await Navigator.of(context).push<Uint8List>(
          MaterialPageRoute<Uint8List>(
            builder: (_) => const SelfiePreviewScreen(),
          ),
        );
        if (!mounted || image == null) return;
        setState(() {
          _pendingSelfie = image;
          _pendingLocation = null;
          _uploadedSelfiePath = null;
          _checkInSubmitted = false;
        });
      }
      final position = await _captureLocation();
      if (!mounted) return;
      setState(() {
        _pendingLocation = position;
      });
      await _uploadSelfie();
    } on _LocationServicesDisabled {
      if (!mounted) return;
      await _offerLocationSettings();
    } on StateError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('GPS timed out. Move to an open area and try again.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not capture location. Check GPS and try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _offerLocationSettings() async {
    final openSettings = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Location is turned off'),
        content: const Text(
          'Enable location services in your phone settings, then return here and retry.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Open settings'),
          ),
        ],
      ),
    );
    if (openSettings != true || !mounted) return;
    try {
      final opened = await Geolocator.openLocationSettings();
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Open location settings from your phone settings.'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open location settings.')),
      );
    }
  }

  String _time(dynamic value) {
    if (value is! String || value.length < 5) return '—';
    final parts = value.split(':');
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null || hour > 23 || minute > 59) return '—';
    return MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay(hour: hour, minute: minute));
  }

  @override
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        Text(
          'Welcome back',
          style: const TextStyle(color: AcademyColors.muted, fontSize: 13),
        ),
        Text(
          widget.fullName,
          style: const TextStyle(
            color: AcademyColors.ink,
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AcademyColors.purple, AcademyColors.deepPurple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Text(
                local.formatFullDate(now),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFE3D5F3), fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                local.formatTimeOfDay(TimeOfDay.fromDateTime(now)),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Device time',
                style: TextStyle(color: Color(0xFFE3D5F3), fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder<Map<String, dynamic>?>(
          future: today,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              );
            }
            if (snapshot.hasError) {
              return _HomePanel(
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('Could not load today’s attendance.'),
                    ),
                    TextButton(onPressed: _refresh, child: const Text('Retry')),
                  ],
                ),
              );
            }
            final record = snapshot.data;
            return _HomePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Today’s attendance',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AcademyColors.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _TimeItem(
                          label: 'Check in',
                          value: _time(record?['check_in']),
                        ),
                      ),
                      Expanded(
                        child: _TimeItem(
                          label: 'Check out',
                          value: _time(record?['check_out']),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    record == null
                        ? 'Not recorded yet'
                        : 'Status: ${record['status']}',
                    style: const TextStyle(
                      color: AcademyColors.purple,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        _HomePanel(
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: AcademyColors.lilac,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.camera_alt_outlined,
                  color: AcademyColors.purple,
                  size: 30,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Selfie check-in',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AcademyColors.ink,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Confirm your selfie to capture your location and submit your check-in.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AcademyColors.muted),
              ),
              if (_pendingSelfie != null && _pendingLocation != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Selfie and GPS ready · Accuracy ${_pendingLocation!.accuracy.toStringAsFixed(1)} m',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AcademyColors.green),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _locating ? null : _openSelfie,
                icon: _locating
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.camera_alt_outlined),
                label: Text(
                  _locating
                      ? 'Capturing…'
                      : _pendingSelfie != null && _pendingLocation == null
                      ? 'Retry location'
                      : _uploadedSelfiePath != null
                      ? 'Capture new selfie'
                      : 'Open camera',
                ),
              ),
              if (_pendingSelfie != null &&
                  _pendingLocation != null &&
                  !_checkInSubmitted) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _uploadingSelfie || _locating
                      ? null
                      : _uploadSelfie,
                  icon: _uploadingSelfie
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text(
                    _uploadingSelfie
                        ? 'Submitting...'
                        : _uploadedSelfiePath == null
                        ? 'Upload & Check In'
                        : 'Retry Check-in',
                  ),
                ),
              ],
              if (_checkInSubmitted) ...[
                const SizedBox(height: 12),
                const Text(
                  'Check-in submitted',
                  style: TextStyle(
                    color: AcademyColors.green,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _HomePanel(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.calendar_month_outlined,
              color: AcademyColors.purple,
            ),
            title: const Text(
              'Attendance calendar',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('View monthly records'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _history,
          ),
        ),
      ],
    );
  }
}

class _LocationServicesDisabled implements Exception {
  const _LocationServicesDisabled();
}

class _HomePanel extends StatelessWidget {
  const _HomePanel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFEAE6EF)),
    ),
    child: child,
  );
}

class _TimeItem extends StatelessWidget {
  const _TimeItem({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(color: AcademyColors.muted, fontSize: 12),
      ),
      Text(
        value,
        style: const TextStyle(
          color: AcademyColors.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}
