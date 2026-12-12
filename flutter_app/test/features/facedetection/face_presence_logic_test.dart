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
}
