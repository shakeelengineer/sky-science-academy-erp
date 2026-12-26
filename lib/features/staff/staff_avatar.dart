import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';

final staffPhotoRevision = ValueNotifier<int>(0);

class CurrentStaffAvatar extends StatelessWidget {
  const CurrentStaffAvatar({
    super.key,
    required this.academyId,
    required this.name,
  });
  final String academyId, name;

  Future<String?> _photo() async {
    final client = Supabase.instance.client;
    final id = client.auth.currentUser?.id;
    if (id == null) return null;
    try {
      final row = await client
          .from('profiles')
          .select('avatar_data')
          .eq('academy_id', academyId)
          .eq('id', id)
          .maybeSingle();
      return row?['avatar_data'] as String?;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: staffPhotoRevision,
    builder: (context, _, _) => FutureBuilder<String?>(
      future: _photo(),
      builder: (context, snapshot) =>
          StaffAvatar(name: name, data: snapshot.data),
    ),
  );
}

Future<String?> pickStaffPhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 512,
    maxHeight: 512,
    imageQuality: 75,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > 250000) {
    throw const FormatException('Choose a smaller photo (under 250 KB).');
  }
  return base64Encode(bytes);
}

class StaffAvatar extends StatelessWidget {
  const StaffAvatar({
    super.key,
    required this.name,
    this.data,
    this.radius = 22,
  });
  final String name;
  final String? data;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty);
    final initials = parts
        .take(2)
        .map((s) => s.characters.first.toUpperCase())
        .join();
    Uint8List? bytes;
    if (data != null && data!.isNotEmpty) {
      try {
        bytes = base64Decode(data!);
      } on FormatException {
        bytes = null;
      }
    }
    final fallback = Center(
      child: Text(
        initials.isEmpty ? 'S' : initials,
        style: TextStyle(
          color: AcademyColors.purple,
          fontWeight: FontWeight.w800,
          fontSize: radius * .7,
        ),
      ),
    );
    return ClipOval(
      child: Container(
        width: radius * 2,
        height: radius * 2,
        color: AcademyColors.lilac,
        child: bytes == null
            ? fallback
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
