/// Pure helpers for the punch-time presence check (testable without camera).
library;

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Whether a frame in this raw format/plane-count shape can become an
/// `InputImage` with the single-plane converter used by the presence gate.
bool isSupportedCameraFrame({
  required int? formatRawValue,
  required int planeCount,
  required bool isAndroid,
}) {
  final format = InputImageFormatValue.fromRawValue(formatRawValue ?? -1);
  if (format == null) return false;
  if (isAndroid && format != InputImageFormat.nv21) return false;
  if (!isAndroid && format != InputImageFormat.bgra8888) return false;
  return planeCount == 1;
}

/// Consecutive face detections before the punch gate confirms.
const kRequiredConsecutiveFrames = 6;

/// Frame-by-frame liveness bookkeeping, isolated from camera/detector.
class PresenceCounter {
  PresenceCounter({
    this.requiredConsecutiveFrames = kRequiredConsecutiveFrames,
  });

  final int requiredConsecutiveFrames;
  int _consecutive = 0;

  /// Returns true the moment this frame completes the required run.
  bool record({required bool faceDetected}) {
    _consecutive = faceDetected ? _consecutive + 1 : 0;
    return _consecutive >= requiredConsecutiveFrames;
  }
}
