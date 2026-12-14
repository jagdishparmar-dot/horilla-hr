import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:horilla_employee/features/facedetection/face_presence_logic.dart';

void main() {
  group('isSupportedCameraFrame', () {
    test('Android NV21, one plane -- supported', () {
      expect(
        isSupportedCameraFrame(
          formatRawValue: InputImageFormat.nv21.rawValue,
          planeCount: 1,
          isAndroid: true,
        ),
        isTrue,
      );
    });

    test('iOS BGRA8888, one plane -- supported', () {
      expect(
        isSupportedCameraFrame(
          formatRawValue: InputImageFormat.bgra8888.rawValue,
          planeCount: 1,
          isAndroid: false,
        ),
        isTrue,
      );
    });

    test('Android multi-plane is rejected', () {
      expect(
        isSupportedCameraFrame(
          formatRawValue: InputImageFormat.yv12.rawValue,
          planeCount: 3,
          isAndroid: true,
        ),
        isFalse,
      );
    });

    test('wrong format for platform is rejected', () {
      expect(
        isSupportedCameraFrame(
          formatRawValue: InputImageFormat.bgra8888.rawValue,
          planeCount: 1,
          isAndroid: true,
        ),
        isFalse,
      );
      expect(
        isSupportedCameraFrame(
          formatRawValue: InputImageFormat.nv21.rawValue,
          planeCount: 1,
          isAndroid: false,
        ),
        isFalse,
      );
    });
  });

  group('PresenceCounter', () {
    test('confirms only once the run reaches the required length', () {
      final counter = PresenceCounter(requiredConsecutiveFrames: 3);

      expect(counter.record(faceDetected: true), isFalse);
      expect(counter.record(faceDetected: true), isFalse);
      expect(counter.record(faceDetected: true), isTrue);
    });

    test('a single missed frame resets the run', () {
      final counter = PresenceCounter(requiredConsecutiveFrames: 3);

      expect(counter.record(faceDetected: true), isFalse);
      expect(counter.record(faceDetected: true), isFalse);
      expect(counter.record(faceDetected: false), isFalse);
      expect(counter.record(faceDetected: true), isFalse);
      expect(counter.record(faceDetected: true), isFalse);
      expect(counter.record(faceDetected: true), isTrue);
    });
  });

  group('BlinkLiveness', () {
    test('completes open -> closed -> open', () {
      final blink = BlinkLiveness();

      expect(blink.phase, BlinkPhase.needFaceOpen);
      expect(blink.record(leftEyeOpen: 0.9, rightEyeOpen: 0.9), isFalse);
      expect(blink.phase, BlinkPhase.needBlinkClosed);

      expect(blink.record(leftEyeOpen: 0.1, rightEyeOpen: 0.1), isFalse);
      expect(blink.phase, BlinkPhase.needBlinkOpen);

      expect(blink.record(leftEyeOpen: 0.9, rightEyeOpen: 0.9), isTrue);
      expect(blink.phase, BlinkPhase.complete);
    });

    test('null eye scores do not advance', () {
      final blink = BlinkLiveness();

      expect(blink.record(leftEyeOpen: null, rightEyeOpen: null), isFalse);
      expect(blink.phase, BlinkPhase.needFaceOpen);

      expect(blink.record(leftEyeOpen: 0.9, rightEyeOpen: 0.9), isFalse);
      expect(blink.record(leftEyeOpen: null, rightEyeOpen: 0.1), isFalse);
      expect(blink.phase, BlinkPhase.needBlinkClosed);
    });

    test('losing the face mid-blink resets to needFaceOpen', () {
      final blink = BlinkLiveness();

      blink.record(leftEyeOpen: 0.9, rightEyeOpen: 0.9);
      blink.record(leftEyeOpen: 0.1, rightEyeOpen: 0.1);
      expect(blink.phase, BlinkPhase.needBlinkOpen);

      expect(blink.record(leftEyeOpen: null, rightEyeOpen: null), isFalse);
      expect(blink.phase, BlinkPhase.needFaceOpen);
    });

    test('prompt text follows the phase', () {
      final blink = BlinkLiveness();
      expect(blink.prompt, contains('face'));

      blink.record(leftEyeOpen: 0.9, rightEyeOpen: 0.9);
      expect(blink.prompt.toLowerCase(), contains('blink'));

      blink.record(leftEyeOpen: 0.1, rightEyeOpen: 0.1);
      expect(blink.prompt.toLowerCase(), contains('open'));

      blink.record(leftEyeOpen: 0.9, rightEyeOpen: 0.9);
      expect(blink.prompt.toLowerCase(), contains('confirm'));
    });
  });
}
