/// The hash chain behind the register's tamper-evidence claim.
///
/// Every event in the register hashes the previous event's hash together with
/// its own contents, so changing any stored field, or dropping or reordering an
/// event, breaks the chain from that point on and the verify operation can name
/// the index where it breaks.
///
/// **What the chain does and does not catch** is stated in
/// `disclosures.dart`, shown in the app, and repeated in the README. In short:
/// it shows that the file has not been altered since it was written on this
/// device. It does not show that an event was true when it was written, it does
/// not stop whoever holds the device from writing a false event in the first
/// place, and it is not a signature - there is no second party, so a holder who
/// deletes the file and starts again leaves no gap to find.
///
/// Pure Dart: `package:crypto` is a plain Dart package, no Flutter in here.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Separator between the fields of a hashed record. A unit separator, so it
/// cannot occur in any text a user types into a form.
const String fieldSeparator = '\u001f';

/// The canonical form every event written by this version hashes under.
///
/// Trap 13: without a version tag, adding a field to the event record later
/// makes every chain already written verify as broken. The tag is part of the
/// hashed bytes and is stored on each event, so an event written under `v1`
/// keeps hashing as `v1` forever and a future `v2` can live beside it.
const String chainVersionV1 = 'doorstep-entry-v1';

/// The canonical form new events are written under right now.
const String currentChainVersion = chainVersionV1;

/// Canonical forms this build knows how to hash.
const Set<String> knownChainVersions = <String>{chainVersionV1};

/// Escapes a field so two different field lists can never hash the same.
String escapeField(String value) => value
    .replaceAll(r'\', r'\\')
    .replaceAll(fieldSeparator, r'\u001f')
    .replaceAll('\n', r'\n');

/// The hash for one event: sha256 over the canonical-form tag, the previous
/// hash and this event's fields, in that order.
///
/// [prevHash] is the empty string for the first event in a register.
///
/// Throws [ArgumentError] for a [version] this build does not know, rather than
/// hashing it under the wrong rules and reporting a false break.
String chainHash({
  required String version,
  required String prevHash,
  required List<String> fields,
}) {
  if (!knownChainVersions.contains(version)) {
    throw ArgumentError.value(
      version,
      'version',
      'this build does not know how to hash that canonical form; '
          'upgrade the app rather than trusting the result',
    );
  }
  final buffer = StringBuffer(escapeField(version))
    ..write(fieldSeparator)
    ..write(escapeField(prevHash));
  for (final field in fields) {
    buffer
      ..write(fieldSeparator)
      ..write(escapeField(field));
  }
  return sha256.convert(utf8.encode(buffer.toString())).toString();
}

/// sha256 of arbitrary bytes, used to bind a photo to the event that records it.
String sha256OfBytes(List<int> bytes) => sha256.convert(bytes).toString();

/// sha256 of a string, used to stamp an export file.
String sha256OfText(String text) => sha256OfBytes(utf8.encode(text));
