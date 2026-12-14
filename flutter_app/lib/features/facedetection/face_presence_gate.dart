/// Presence + blink check between the punch button and the actual punch.
///
/// Confirms a face is in frame, then a blink (open → closed → open) — not
/// identity. Pops `true` when confirmed (or skip), `false` when cancelled.
library;

import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../home/home_extra_sections.dart';
import '../home/home_typography.dart';
import 'face_presence_logic.dart';

export 'face_presence_logic.dart';

class FacePresenceGate extends StatefulWidget {
  const FacePresenceGate({super.key});

  @override
  State<FacePresenceGate> createState() => _FacePresenceGateState();
}

enum _Status { initializing, ready, denied, unavailable }

class _FacePresenceGateState extends State<FacePresenceGate> {
  CameraController? _controller;
  FaceDetector? _detector;
  _Status _status = _Status.initializing;
  final _presence = PresenceCounter();
  final _blink = BlinkLiveness();
  bool _presenceDone = false;
  String _prompt = 'Hold the front camera up so your face is in frame.';
  bool _processing = false;
  bool _confirmed = false;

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
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();

      _detector = FaceDetector(
        options: FaceDetectorOptions(
          performanceMode: FaceDetectorMode.fast,
          enableClassification: true,
        ),
      );

      await controller.startImageStream(_onFrame);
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

  Future<void> _onFrame(CameraImage image) async {
    if (_processing || _confirmed) return;
    _processing = true;
    try {
      final controller = _controller;
      final detector = _detector;
      if (controller == null || detector == null) return;

      final input = _toInputImage(image, controller.description);
      if (input == null) return;

      final faces = await detector.processImage(input);
      if (!_presenceDone) {
        final present = _presence.record(faceDetected: faces.isNotEmpty);
        if (!present) return;
        _presenceDone = true;
        if (mounted) setState(() => _prompt = _blink.prompt);
      }

      final face = faces.isEmpty ? null : faces.first;
      final done = _blink.record(
        leftEyeOpen: face?.leftEyeOpenProbability,
        rightEyeOpen: face?.rightEyeOpenProbability,
      );
      if (mounted && _prompt != _blink.prompt) {
        setState(() => _prompt = _blink.prompt);
      }

      if (done && !_confirmed) {
        _confirmed = true;
        await controller.stopImageStream();
        if (mounted) Navigator.of(context).pop(true);
      }
    } finally {
      _processing = false;
    }
  }

  @override
  void dispose() {
    _detector?.close();
    final controller = _controller;
    if (controller != null) {
      if (controller.value.isStreamingImages) {
        controller.stopImageStream();
      }
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: HomeType.of(context).copyWith(
        scaffoldBackgroundColor: homeBlack,
        colorScheme: homeScheme.copyWith(brightness: Brightness.dark),
      ),
      child: Scaffold(
        backgroundColor: homeBlack,
        appBar: AppBar(
          backgroundColor: homeBlack,
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(
            "Confirm it's you",
            style: HomeType.headline(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ),
        body: _body(),
      ),
    );
  }

  Widget _body() {
    switch (_status) {
      case _Status.initializing:
        return const Center(
          child: CircularProgressIndicator(color: Colors.white),
        );
      case _Status.ready:
        final controller = _controller!;
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: CameraPreview(controller),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              child: Text(
                _prompt,
                textAlign: TextAlign.center,
                style: HomeType.body(
                  fontSize: 14,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ),
          ],
        );
      case _Status.denied:
        return _fallback(
          'Camera access is off for ClockMe, so this step can\'t run. '
          'Turn it on in Settings, or skip and punch without it.',
        );
      case _Status.unavailable:
        return _fallback('No usable camera was found on this device.');
    }
  }

  Widget _fallback(String message) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: HomeType.body(fontSize: 14, color: Colors.white),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: homePrimary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Skip and punch anyway'),
          ),
        ],
      ),
    );
  }
}

InputImage? _toInputImage(CameraImage image, CameraDescription camera) {
  final supported = isSupportedCameraFrame(
    formatRawValue: image.format.raw,
    planeCount: image.planes.length,
    isAndroid: Platform.isAndroid,
  );
  if (!supported) return null;
  final format = InputImageFormatValue.fromRawValue(image.format.raw)!;

  final rotation =
      InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
      InputImageRotation.rotation0deg;

  return InputImage.fromBytes(
    bytes: image.planes.first.bytes,
    metadata: InputImageMetadata(
      size: Size(image.width.toDouble(), image.height.toDouble()),
      rotation: rotation,
      format: format,
      bytesPerRow: image.planes.first.bytesPerRow,
    ),
  );
}
