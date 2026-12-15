/// Handing a card, a handout or a report to a person.
///
/// This app never sends anything. It puts text or a file into the platform's
/// own share sheet, or on the clipboard, and the person decides where it goes.
/// The share sheet's own result is deliberately **not** used to claim anything
/// was sent: on Android it cannot tell, and even on iOS "completed" only means
/// the sheet closed. Only a person marks a card sent (trap 1).
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the share sheet with [text]. Returns a problem to show, or null.
Future<String?> shareText(String text, {String subject = ''}) async {
  try {
    await SharePlus.instance.share(
      ShareParams(text: text, subject: subject.isEmpty ? null : subject),
    );
    return null;
  } on Object catch (e) {
    return 'This device would not open a share sheet ($e). '
        'Use Copy instead and paste it where you want it.';
  }
}

/// Opens the share sheet with a text file. Returns a problem to show, or null.
///
/// [fileName] carries a date and never a customer name, an address or an ID
/// number (trap 9).
Future<String?> shareTextFile(
  String fileName,
  String content, {
  String mimeType = 'text/plain',
}) async {
  try {
    final file = XFile.fromData(
      Uint8List.fromList(utf8.encode(content)),
      name: fileName,
      mimeType: mimeType,
    );
    await SharePlus.instance.share(
      ShareParams(files: <XFile>[file], fileNameOverrides: <String>[fileName]),
    );
    return null;
  } on Object catch (e) {
    return 'This device would not share a file ($e). '
        'Copy the text instead, or use the Android or iOS app.';
  }
}

/// Opens the share sheet with the technician's photo and the card text, so the
/// customer gets a face to compare and not just a name.
Future<String?> sharePhotoWithText({
  required String photoPath,
  required String text,
}) async {
  try {
    await SharePlus.instance.share(
      ShareParams(text: text, files: <XFile>[XFile(photoPath)]),
    );
    return null;
  } on Object catch (e) {
    return 'This device would not share the photo ($e). '
        'Send the card text on its own, and say on it that no photo was sent.';
  }
}

/// Puts [text] on the clipboard. Returns a problem to show, or null.
Future<String?> copyText(String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    return null;
  } on Object catch (e) {
    return 'This device would not take the text onto the clipboard ($e).';
  }
}

/// Reads the clipboard, for pasting a handout or a report. Null when empty.
Future<String?> pasteText() async {
  try {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text;
  } on Object {
    return null;
  }
}
