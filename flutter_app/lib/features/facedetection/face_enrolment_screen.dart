/// Capture and upload the one HR reference photo per employee.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_provider.dart';
import '../home/home_typography.dart';
import '../more/more_widgets.dart';
import 'facedetection_repository.dart';

enum _Status { initializing, ready, denied, unavailable, reviewing }

class FaceEnrolmentScreen extends ConsumerStatefulWidget {
  const FaceEnrolmentScreen({super.key});

  @override
  ConsumerState<FaceEnrolmentScreen> createState() =>
      _FaceEnrolmentScreenState();
}

class _FaceEnrolmentScreenState extends ConsumerState<FaceEnrolmentScreen> {
  CameraController? _controller;
  _Status _status = _Status.initializing;
  Uint8List? _captured;
  bool _uploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _status = _Status.unavailable);
        return;
      }
      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _status = _Status.ready;
      });
    } on CameraException {
      if (mounted) setState(() => _status = _Status.denied);
    } catch (_) {
      if (mounted) setState(() => _status = _Status.unavailable);
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      final file = await controller.takePicture();
      final bytes = await File(file.path).readAsBytes();
      if (mounted) {
        setState(() {
          _captured = bytes;
          _error = null;
          _status = _Status.reviewing;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not take the photo. Try again.');
      }
    }
  }

  void _retake() {
    setState(() {
      _captured = null;
      _error = null;
      _status = _Status.ready;
    });
  }

  Future<void> _confirm() async {
    final bytes = _captured;
    if (bytes == null) return;

    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      await ref.read(facedetectionRepositoryProvider).uploadReference(bytes);
      await ref.read(authProvider.notifier).markFaceEnrolled();
      if (!mounted) return;
      showSnack(context, 'Reference photo saved');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = cleanError(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MorePage(title: 'Face enrolment', body: _body());
  }

  Widget _body() {
    switch (_status) {
      case _Status.initializing:
        return const Center(child: CircularProgressIndicator(color: moreBlue));
      case _Status.ready:
        final controller = _controller!;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Text(
                'This photo is stored for HR review and is not used to '
                'verify your identity automatically.',
                textAlign: TextAlign.center,
                style: HomeType.body(fontSize: 13, color: moreSecondary),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: CameraPreview(controller),
                  ),
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: HomeType.body(fontSize: 13, color: moreRed),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _capture,
                  style: FilledButton.styleFrom(
                    backgroundColor: moreBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Take photo'),
                ),
              ),
            ),
          ],
        );
      case _Status.reviewing:
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.memory(_captured!, fit: BoxFit.cover),
                  ),
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: HomeType.body(fontSize: 13, color: moreRed),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _uploading ? null : _retake,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: moreText,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Color(0xFFD1D5DB)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Retake'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _uploading ? null : _confirm,
                      style: FilledButton.styleFrom(
                        backgroundColor: moreBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(_uploading ? 'Saving…' : 'Use this photo'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      case _Status.denied:
        return _fallback(
          'Camera access is off for ClockMe. Turn it on in Settings to '
          'enrol a reference photo.',
        );
      case _Status.unavailable:
        return _fallback('No usable camera was found on this device.');
    }
  }

  Widget _fallback(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: HomeType.body(fontSize: 14, color: moreText),
        ),
      ),
    );
  }
}
