import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'documents_models.dart';

/// The user has switched camera or photo access off for the app.
class PickerPermissionDenied implements Exception {
  const PickerPermissionDenied(this.source);

  final DocumentSource source;
}

/// This device cannot offer [source] (no camera, picker not available).
class PickerUnavailable implements Exception {
  const PickerUnavailable(this.source);

  final DocumentSource source;
}

/// Hands the user to the system's own file, photo and camera screens, which
/// ask for permission themselves when they need it. Replaceable in tests.
abstract class DocumentPicker {
  /// Whether "Take a photo" makes sense on this device.
  bool get canTakePhoto;

  /// Whether "Choose from photos" makes sense on this device.
  bool get canChoosePhoto;

  /// Returns null when the user backs out. Throws [PickerPermissionDenied] or
  /// [PickerUnavailable] when the system refuses.
  Future<PickedDocument?> pick(DocumentSource source);
}

final documentPickerProvider = Provider<DocumentPicker>(
  (ref) => PlatformDocumentPicker(),
);

class PlatformDocumentPicker implements DocumentPicker {
  PlatformDocumentPicker({ImagePicker? imagePicker})
    : _images = imagePicker ?? ImagePicker();

  final ImagePicker _images;

  static bool get _isMobile =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get canTakePhoto => !kIsWeb && _isMobile;

  @override
  bool get canChoosePhoto => !kIsWeb && _isMobile;

  @override
  Future<PickedDocument?> pick(DocumentSource source) async {
    try {
      final XFile? file;
      switch (source) {
        case DocumentSource.file:
          // No type filter: the server accepts any type apart from the few
          // script-capable ones, which validateNewDocument rejects.
          file = await openFile();
        case DocumentSource.gallery:
          file = await _images.pickImage(source: ImageSource.gallery);
        case DocumentSource.camera:
          file = await _images.pickImage(source: ImageSource.camera);
      }
      if (file == null) return null;
      if (file.path.isEmpty) throw PickerUnavailable(source);
      return PickedDocument(
        name: file.name,
        path: file.path,
        sizeBytes: await file.length(),
        source: source,
      );
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('access_denied') || code.contains('permission')) {
        throw PickerPermissionDenied(source);
      }
      throw PickerUnavailable(source);
    }
  }
}
