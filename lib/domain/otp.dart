/// The visit code: how it is made, how it is checked, and where it may live.
///
/// ## The one security property this tool has
///
/// The code is issued by the firm to the customer. The technician can only
/// **submit** what the customer reads out. Nothing on the technician's side
/// holds the code, a hash of the code, a commitment to the code, or anything
/// else it could be derived from - and `test/otp_secrecy_test.dart` asserts
/// that over the real serialised technician state.
///
/// That is why a submitted code is **not** judged on the technician's device.
/// A device that could answer "wrong code, try again" would have to hold
/// something to check against, and a six-digit code behind any local hash is
/// brute-forced in a fraction of a second by whoever holds the file. So the
/// technician's app records the attempt and nothing more; the firm compares it
/// against the issued code when the close report comes back. An attempt is
/// never *silently* accepted either: until the firm has checked it, the visit
/// reads "code submitted, not yet checked", never "closed".
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dart:math';

/// Digits in a visit code. Six, because a customer reads it aloud at a door.
const int otpLength = 6;

/// Submissions allowed per visit before the technician's app stops taking them.
///
/// Three. A customer who has the code reads it correctly in one or two goes; a
/// stranger guessing has a 3-in-a-million chance across all three. Once the
/// attempts are used up the visit can only be closed without a code, with a
/// reason recorded - which is not a completed job and never renders as one.
const int maxOtpAttempts = 3;

/// Whether [raw] is exactly [otpLength] ASCII digits.
bool isWellFormedOtp(String raw) =>
    RegExp('^[0-9]{$otpLength}\$').hasMatch(raw);

/// Strips the spaces and dashes people put in a code they are reading out.
///
/// Returns the bare digits, which may still be the wrong length - the caller
/// checks with [isWellFormedOtp] and shows the problem rather than padding or
/// truncating silently.
String normaliseOtpInput(String raw) => raw.replaceAll(RegExp(r'[\s\-]'), '');

/// A fresh visit code from the platform's cryptographic random source.
///
/// Every digit is drawn independently from `Random.secure`, so all 10^6 codes
/// are equally likely and the code carries no trace of the visit, the clock or
/// the previous code. A caller that passes its own [random] for a test gets a
/// repeatable code - and that is the only way a predictable code can happen.
String generateOtp({Random? random}) {
  final rng = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < otpLength; i++) {
    buffer.write(rng.nextInt(10));
  }
  return buffer.toString();
}

/// Compares two codes without leaking which digit differed through timing.
///
/// A local app is not really a timing-attack target, but this is the function
/// that decides whether a close is honoured, so it costs nothing to get right.
/// Returns false for anything that is not a well-formed code, including two
/// equal malformed strings: a malformed code never matches anything.
bool otpMatches(String issued, String submitted) {
  if (!isWellFormedOtp(issued) || !isWellFormedOtp(submitted)) return false;
  var diff = 0;
  for (var i = 0; i < otpLength; i++) {
    diff |= issued.codeUnitAt(i) ^ submitted.codeUnitAt(i);
  }
  return diff == 0;
}

/// Renders a code for a customer to read aloud: `123 456`.
String formatOtpForReading(String code) {
  if (!isWellFormedOtp(code)) return code;
  return '${code.substring(0, 3)} ${code.substring(3)}';
}

/// Hides all but the last two digits, for a screen that must show *that* a code
/// exists without showing the code: `****56`.
String maskOtp(String code) {
  if (!isWellFormedOtp(code)) return '*' * otpLength;
  return '${'*' * (otpLength - 2)}${code.substring(otpLength - 2)}';
}
