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

/// Consecutive face detections before the punch gate starts the blink step.
const kRequiredConsecutiveFrames = 6;

/// Eye-open probability above this counts as open.
const kEyeOpenThreshold = 0.7;

/// Eye-open probability below this counts as closed.
const kEyeClosedThreshold = 0.3;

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

/// Stages of the blink challenge after a face is present.
enum BlinkPhase { needFaceOpen, needBlinkClosed, needBlinkOpen, complete }

/// Open → closed → open using ML Kit eye-open probabilities.
class BlinkLiveness {
  BlinkLiveness({
    this.openThreshold = kEyeOpenThreshold,
    this.closedThreshold = kEyeClosedThreshold,
  });

  final double openThreshold;
  final double closedThreshold;

  BlinkPhase _phase = BlinkPhase.needFaceOpen;

  BlinkPhase get phase => _phase;

  String get prompt {
    switch (_phase) {
      case BlinkPhase.needFaceOpen:
        return 'Hold still with your face in frame.';
      case BlinkPhase.needBlinkClosed:
        return 'Blink once.';
      case BlinkPhase.needBlinkOpen:
        return 'Open your eyes.';
      case BlinkPhase.complete:
        return 'Confirmed.';
    }
  }

  /// Advances the blink state machine. Returns true when the blink completes.
  /// Null scores mean classification unavailable — reset if mid-blink, else idle.
  bool record({required double? leftEyeOpen, required double? rightEyeOpen}) {
    if (_phase == BlinkPhase.complete) return true;

    // Both missing → face/classification lost; reset mid-blink.
    // A single null is an incomplete reading — ignore the frame.
    if (leftEyeOpen == null && rightEyeOpen == null) {
      if (_phase != BlinkPhase.needFaceOpen) {
        _phase = BlinkPhase.needFaceOpen;
      }
      return false;
    }
    if (leftEyeOpen == null || rightEyeOpen == null) {
      return false;
    }

    final open = _bothOpen(leftEyeOpen, rightEyeOpen);
    final closed = _bothClosed(leftEyeOpen, rightEyeOpen);

    switch (_phase) {
      case BlinkPhase.needFaceOpen:
        if (open) _phase = BlinkPhase.needBlinkClosed;
        return false;
      case BlinkPhase.needBlinkClosed:
        if (closed) _phase = BlinkPhase.needBlinkOpen;
        return false;
      case BlinkPhase.needBlinkOpen:
        if (open) {
          _phase = BlinkPhase.complete;
          return true;
        }
        return false;
      case BlinkPhase.complete:
        return true;
    }
  }

  bool _bothOpen(double left, double right) =>
      left >= openThreshold && right >= openThreshold;

  bool _bothClosed(double left, double right) =>
      left <= closedThreshold && right <= closedThreshold;
}
