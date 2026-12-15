/// The wording guard.
///
/// This tool is read by somebody deciding whether to open their front door. A
/// phrase like "verified technician" would tell them something nobody checked,
/// so these tests sweep the whole of `lib/` for the words this app must never
/// use, and check that the sentences it must say are actually in the constants
/// the screens draw from.
library;

import 'dart:io';

import 'package:doorstep/domain/disclosures.dart';
import 'package:flutter_test/flutter_test.dart';

List<File> _dartFiles(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

void main() {
  group('words this app must never use', () {
    test('no file in lib/ claims an identity was verified', () {
      final offences = <String>[];
      for (final file in _dartFiles('lib')) {
        // The one file allowed to name them is the one that bans them.
        if (file.path.endsWith('disclosures.dart')) continue;
        final source = file.readAsStringSync().toLowerCase();
        for (final phrase in bannedIdentityPhrases) {
          if (source.contains(phrase)) {
            offences.add('${file.path}: "$phrase"');
          }
        }
      }
      expect(
        offences,
        isEmpty,
        reason:
            'this tool authenticates nobody; it repeats what the firm typed in',
      );
    });

    test('the README and the docs page do not claim it either', () {
      // A banned phrase is allowed in prose that denies it ("this app never
      // uses the words ..."), and nowhere else. The check is per sentence
      // rather than per N characters, because a window wide enough to hold a
      // real sentence is also wide enough to catch a denial two sentences away.
      for (final path in <String>['README.md', 'docs/index.html']) {
        final file = File(path);
        if (!file.existsSync()) continue;
        final source = file.readAsStringSync().toLowerCase();
        for (final sentence in _sentences(source)) {
          for (final phrase in bannedIdentityPhrases) {
            if (!sentence.contains(phrase)) continue;
            expect(
              sentence.contains('no ') ||
                  sentence.contains('not ') ||
                  sentence.contains('never ') ||
                  sentence.contains('without '),
              isTrue,
              reason: '$path says "$phrase" without denying it: "$sentence"',
            );
          }
        }
      }
    });

    test('the banned list is not empty, so the sweep means something', () {
      expect(bannedIdentityPhrases.length, greaterThan(5));
      expect(bannedIdentityPhrases, contains('verified identity'));
      expect(bannedIdentityPhrases, contains('identity assurance'));
    });
  });

  group('sentences this app must say', () {
    test('the card is exact about what it proves', () {
      expect(kIdentityProves, contains('what the service firm entered'));
      expect(kIdentityDoesNotProve, contains('does not prove'));
      expect(kIdentityDoesNotProve, contains('no face check'));
      expect(kIdentityDoesNotProve, contains('no background check'));
      expect(kCompareYourself, contains('Compare the photo'));
      expect(kCompareYourself, contains('do not let them in'));
      expect(kCompareYourself, contains('not a number they give you'));
    });

    test('live location points at the phone and admits why', () {
      expect(
        kLiveLocationWhyNotHere,
        contains('cannot share your live location'),
      );
      expect(kLiveLocationWhyNotHere, contains('needs a server'));
      expect(kLiveLocationWhyNotHere, contains('worse than none'));
      expect(kLiveLocationSteps, hasLength(greaterThanOrEqualTo(3)));
      expect(kLiveLocationSteps.join(' '), contains('WhatsApp'));
      expect(kLiveLocationSteps.join(' '), contains('Google Maps'));
      expect(kLiveLocationSteps.join(' '), contains('Find My'));
    });

    test('the close is exact about what it proves', () {
      expect(kOtpCloseProves, contains('does not show that the work was done'));
      expect(kOtpWhatItIs, contains('never to the technician'));
      expect(kCloseIsProvisional, contains('not a completed visit'));
      expect(kClosedWithoutCodeMeaning, contains('not a completed visit'));
    });

    test('the chain says what it cannot catch', () {
      expect(kChainProves, contains('sha256'));
      expect(kChainProves, contains('breaks'));
      expect(kChainDoesNotProve, contains('not a signature'));
      expect(
        kChainDoesNotProve,
        contains('does not show that an event was true'),
      );
      expect(kTimesAreSeparate, contains('Recorded'));
      expect(kTimesAreSeparate, contains('Stated'));
      expect(kAppendOnly, contains('edited or deleted'));
    });

    test('the data notice names who can read it (trap 9)', () {
      expect(kDataStaysHere, contains('no network call'));
      expect(kDataStaysHere, contains('Anyone who can unlock this device'));
      expect(kDataStaysHere, contains('restores its backup'));
    });

    test('the technician notice admits the architecture, not a guarantee', () {
      expect(kAssignmentLeavesOutCode, contains('no code'));
      expect(kTechnicianCannotJudge, contains('cannot tell you'));
      expect(kTechnicianCannotJudge, contains('guessed instantly'));
    });

    test('every disclosure is plain ASCII', () {
      final all = <String>[
        kCardHeadline,
        kIdentityProves,
        kIdentityDoesNotProve,
        kCompareYourself,
        kNoPhotoOnCard,
        kLiveLocationHeadline,
        kLiveLocationWhyNotHere,
        kLiveLocationUsePhone,
        ...kLiveLocationSteps,
        kOtpWhatItIs,
        kOtpCloseProves,
        kChainProves,
        kChainDoesNotProve,
        kTimesAreSeparate,
        kAppendOnly,
        kDataStaysHere,
        kAssignmentLeavesOutCode,
        kTechnicianCannotJudge,
        kCloseIsProvisional,
        kClosedWithoutCodeMeaning,
      ];
      for (final text in all) {
        expect(
          text.runes.every((r) => r < 128),
          isTrue,
          reason: 'a non-ASCII glyph here triggers a font download: $text',
        );
        expect(text.trim(), isNotEmpty);
      }
    });
  });
}

/// Splits prose into rough sentences: on `.`, `!`, `?` and on markup and line
/// breaks, so a claim and a denial in two different sentences never count as
/// one. Good enough for a wording guard over Markdown and HTML.
List<String> _sentences(String source) => source
    .replaceAll('\n', ' ')
    .split(RegExp(r'(?<=[.!?])\s+|<[a-z/][^>]*>'))
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .toList();
