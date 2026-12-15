/// Showing a photo that is stored as a file on this device.
///
/// A browser gives the app no file system, so there is nothing to show there.
/// The shim returns null in that case and the card prints why, rather than a
/// grey placeholder that could be read as a face nobody checked.
library;

import 'package:flutter/material.dart';

import 'photo_image_stub.dart'
    if (dart.library.io) 'photo_image_io.dart'
    as impl;

/// The photo at [path], or null when this platform cannot read local files.
Widget? localPhoto(String path, {double height = 240}) =>
    impl.localPhoto(path, height: height);
