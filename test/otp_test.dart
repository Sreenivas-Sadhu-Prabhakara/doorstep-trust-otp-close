import 'dart:math';

import 'package:doorstep/domain/otp.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('generating a code', () {
    test('is always exactly six digits', () {
      for (var seed = 0; seed < 200; seed++) {
        final code = generateOtp(random: Random(seed));
        expect(code, hasLength(otpLength));
        expect(isWellFormedOtp(code), isTrue, reason: code);
      }
    });

    test('reaches every digit in every position', () {
      // Guards against a generator that quietly never emits a 0 or a 9, which
      // would shrink the space a guesser has to cover.
      final seen = List<Set<String>>.generate(otpLength, (_) => <String>{});
      final rng = Random(7);
      for (var i = 0; i < 4000; i++) {
        final code = generateOtp(random: rng);
        for (var p = 0; p < otpLength; p++) {
          seen[p].add(code[p]);
        }
      }
      for (var p = 0; p < otpLength; p++) {
        expect(seen[p], hasLength(10), reason: 'position $p');
      }
    });

    test('does not repeat itself over a long run', () {
      final rng = Random(11);
      final codes = <String>{};
      for (var i = 0; i < 500; i++) {
        codes.add(generateOtp(random: rng));
      }
      // 500 draws from a million: a handful of collisions is expected, a
      // generator stuck in a short cycle is not.
      expect(codes.length, greaterThan(480));
    });
  });

  group('well-formedness', () {
    test('accepts only six ASCII digits', () {
      expect(isWellFormedOtp('123456'), isTrue);
      expect(isWellFormedOtp('000000'), isTrue);
      expect(isWellFormedOtp('12345'), isFalse);
      expect(isWellFormedOtp('1234567'), isFalse);
      expect(isWellFormedOtp(''), isFalse);
      expect(isWellFormedOtp('12 456'), isFalse);
      expect(isWellFormedOtp('12-456'), isFalse);
      expect(isWellFormedOtp('abcdef'), isFalse);
      expect(isWellFormedOtp('12345a'), isFalse);
      // Devanagari digits read as digits to a human but are not ASCII, and the
      // code is compared byte for byte.
      expect(isWellFormedOtp('१२३४५६'), isFalse);
    });

    test('normalising strips what people say out loud', () {
      expect(normaliseOtpInput('123 456'), '123456');
      expect(normaliseOtpInput('123-456'), '123456');
      expect(normaliseOtpInput('  1 2 3 4 5 6 '), '123456');
      // It does not pad or truncate: a short code stays short and is refused.
      expect(normaliseOtpInput('12 34'), '1234');
      expect(isWellFormedOtp(normaliseOtpInput('12 34')), isFalse);
    });
  });

  group('matching', () {
    test('matches an identical code and nothing else', () {
      expect(otpMatches('481920', '481920'), isTrue);
      expect(otpMatches('481920', '481921'), isFalse);
      expect(otpMatches('481920', '581920'), isFalse);
      expect(otpMatches('481920', '418920'), isFalse);
    });

    test('a malformed code never matches, even itself', () {
      expect(otpMatches('12345', '12345'), isFalse);
      expect(otpMatches('', ''), isFalse);
      expect(otpMatches('abcdef', 'abcdef'), isFalse);
      expect(otpMatches('481920', '481920 '), isFalse);
    });
  });

  group('showing a code', () {
    test('splits it for reading aloud', () {
      expect(formatOtpForReading('481920'), '481 920');
      expect(formatOtpForReading('oops'), 'oops');
    });

    test('masking leaves only the last two digits', () {
      expect(maskOtp('481920'), '****20');
      expect(maskOtp('nonsense'), '******');
      expect(maskOtp('481920'), isNot(contains('4819')));
    });
  });

  test('three attempts is the published limit', () {
    // Named here so a change to the constant has to change a test too.
    expect(maxOtpAttempts, 3);
    expect(otpLength, 6);
  });
}
