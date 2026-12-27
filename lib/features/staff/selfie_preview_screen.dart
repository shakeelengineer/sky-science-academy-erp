import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';

/// Captures a selfie and returns its bytes when confirmed.
class SelfiePreviewScreen extends StatefulWidget {
  const SelfiePreviewScreen({super.key});

  @override
  State<SelfiePreviewScreen> createState() => _SelfiePreviewScreenState();
}

class _SelfiePreviewScreenState extends State<SelfiePreviewScreen> {
  final _picker = ImagePicker();
  Uint8List? _image;
  bool _busy = false;
  String? _error;

  Future<void> _capture() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final photo = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1200,
        imageQuality: 85,
      );
      if (photo == null) return;
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      setState(() => _image = bytes);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Camera could not open. Check camera permission and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _confirmSelfie() {
    if (_image == null || _busy) return;
    Navigator.of(context).pop<Uint8List>(_image);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Selfie preview')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            height: 290,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AcademyColors.lilac,
              borderRadius: BorderRadius.circular(24),
            ),
            child: _image == null
                ? const Center(
                    child: Icon(
                      Icons.camera_front_outlined,
                      size: 60,
                      color: AcademyColors.purple,
                    ),
                  )
                : Image.memory(_image!, fit: BoxFit.contain),
          ),
          const SizedBox(height: 20),
          Text(
            _image == null ? 'Capture a selfie' : 'Review your selfie',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AcademyColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Review your photo. Confirming starts location capture and check-in submission.',
            style: TextStyle(color: AcademyColors.muted),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: AcademyColors.red)),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _busy ? null : _capture,
            icon: const Icon(Icons.camera_alt_outlined),
            label: Text(
              _busy
                  ? 'Opening camera…'
                  : _image == null
                  ? 'Open camera'
                  : 'Retake selfie',
            ),
          ),
          if (_image != null) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _busy ? null : _confirmSelfie,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Use This Selfie'),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _image = null;
                      _error = null;
                    }),
              child: const Text('Discard preview'),
            ),
          ],
        ],
      ),
    ),
  );
}
