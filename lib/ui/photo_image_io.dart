/// The phone case: read the photo off the device.
library;

import 'dart:io';

import 'package:flutter/material.dart';

import 'widgets.dart';

Widget? localPhoto(String path, {double height = 240}) => ClipRRect(
  borderRadius: BorderRadius.circular(12),
  child: Image.file(
    File(path),
    height: height,
    width: double.infinity,
    fit: BoxFit.cover,
    errorBuilder: (context, error, stack) => const PhotoMissingBox(
      message:
          'The photo file could not be opened, so there is nothing here to '
          'compare a face against. Treat this card as a name and nothing more.',
    ),
  ),
);
