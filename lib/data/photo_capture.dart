/// The technician's photo.
///
/// This is the picture the customer compares against the face at their door, so
/// it is the most load-bearing field in the app - and it is still only a photo
/// the firm attached. What it does and does not show is in
/// `domain/disclosures.dart` and is printed on the card itself, not buried in a
/// README.
///
/// A photo recorded here is bound into the register's hash chain by its own
/// sha256, so it cannot be swapped afterwards without the chain breaking. The
/// file is named after that hash, so no name and no ID number ever appears in a
/// file name (trap 9).
library;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// A photo taken or chosen, or the reason there is none.
class PhotoShot {
  const PhotoShot.taken(this.bytes) : problem = '', cancelled = false;

  const PhotoShot.cancelled() : bytes = null, problem = '', cancelled = true;

  const PhotoShot.failed(this.problem) : bytes = null, cancelled = false;

  final Uint8List? bytes;

  /// Non-empty when the camera or the gallery could not be used. Shown as-is: a
  /// technician recorded without a photo says so on the card, rather than the
  /// card quietly looking like one with a photo.
  final String problem;

  final bool cancelled;

  bool get hasPhoto => bytes != null;
}

/// Wraps the platform camera and photo library. One instance per app.
class PhotoCapture {
  PhotoCapture([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Takes a photo with the rear camera, or picks one the office already has.
  ///
  /// The image is shrunk before it is stored: a card photo needs to show a face
  /// clearly on a phone screen, not fill the device with 4 MB files.
  Future<PhotoShot> pick({required bool fromCamera}) async {
    try {
      final shot = await _picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1280,
        imageQuality: 75,
      );
      if (shot == null) return const PhotoShot.cancelled();
      return PhotoShot.taken(await shot.readAsBytes());
    } on Object catch (e) {
      return PhotoShot.failed(
        'The camera or photo library could not be used on this device ($e). '
        'You can still record the technician; the card will say that no photo '
        'was attached.',
      );
    }
  }
}
