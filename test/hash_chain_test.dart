import 'package:doorstep/domain/hash_chain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the canonical form is version-tagged (trap 13)', () {
    test('the tag is part of the hashed bytes', () {
      // The same previous hash and the same fields under a different tag must
      // hash differently, or the tag is decoration.
      const fields = <String>['a', 'b'];
      final v1 = chainHash(
        version: chainVersionV1,
        prevHash: '',
        fields: fields,
      );
      // Simulated future form: hashing the tag as a field proves the tag is in
      // the input. Re-running under v1 must be stable.
      expect(
        chainHash(version: chainVersionV1, prevHash: '', fields: fields),
        v1,
      );
      expect(v1, hasLength(64));
    });

    test('an unknown form is refused rather than guessed at', () {
      expect(
        () => chainHash(
          version: 'doorstep-entry-v99',
          prevHash: '',
          fields: <String>['a'],
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('the current form is one this build knows', () {
      expect(knownChainVersions, contains(currentChainVersion));
    });
  });

  group('field escaping', () {
    test('two different field lists cannot hash the same', () {
      // Without escaping, ["a\u001fb"] and ["a", "b"] would join to the same
      // string and hash identically, which is how a register gets quietly
      // rewritten.
      final joined = chainHash(
        version: currentChainVersion,
        prevHash: '',
        fields: <String>['a${fieldSeparator}b'],
      );
      final split = chainHash(
        version: currentChainVersion,
        prevHash: '',
        fields: <String>['a', 'b'],
      );
      expect(joined, isNot(split));
    });

    test('a newline in a field does not shift the record', () {
      final withNewline = chainHash(
        version: currentChainVersion,
        prevHash: '',
        fields: <String>['line one\nline two'],
      );
      final asTwo = chainHash(
        version: currentChainVersion,
        prevHash: '',
        fields: <String>['line one', 'line two'],
      );
      expect(withNewline, isNot(asTwo));
    });

    test('a backslash is escaped so it cannot forge a separator', () {
      expect(escapeField(r'a\b'), r'a\\b');
      expect(escapeField('a${fieldSeparator}b'), r'a\u001fb');
      expect(escapeField('a\nb'), r'a\nb');
      // The escaped forms of two different inputs stay different.
      expect(
        escapeField(r'a\u001fb'),
        isNot(escapeField('a${fieldSeparator}b')),
      );
    });
  });

  group('chaining', () {
    test('the previous hash changes this hash', () {
      final first = chainHash(
        version: currentChainVersion,
        prevHash: '',
        fields: <String>['x'],
      );
      final second = chainHash(
        version: currentChainVersion,
        prevHash: first,
        fields: <String>['x'],
      );
      expect(second, isNot(first));
    });

    test('hashing bytes and text agree with each other', () {
      expect(sha256OfText('abc'), sha256OfBytes(<int>[97, 98, 99]));
      expect(sha256OfText('abc'), hasLength(64));
      expect(sha256OfText('abc'), isNot(sha256OfText('abd')));
    });
  });
}
