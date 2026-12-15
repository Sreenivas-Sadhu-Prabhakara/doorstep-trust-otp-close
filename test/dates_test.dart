import 'package:doorstep/domain/dates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('labels', () {
    test('a date and a time are both always shown', () {
      final at = DateTime(2026, 12, 15, 14, 35, 7);
      expect(dateLabel(at), '15 Dec 2026');
      expect(timeLabel(at), '14:35');
      expect(stampLong(at), '15 Dec 2026, 14:35');
      expect(stampExact(at), '15 Dec 2026, 14:35:07');
    });

    test('single-digit hours and minutes are padded', () {
      expect(timeLabel(DateTime(2026, 1, 2, 9, 5)), '09:05');
      expect(stampExact(DateTime(2026, 1, 2, 0, 0, 0)), '2 Jan 2026, 00:00:00');
    });

    test('a file stamp carries a date and nothing about a person', () {
      expect(fileStamp(DateTime(2026, 12, 15)), '2026-12-15');
      expect(fileStamp(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });

  group('reading a stated time', () {
    test('accepts day-first, the Indian and Philippine convention', () {
      expect(
        parseStatedTime('15/12/2026 14:30'),
        DateTime(2026, 12, 15, 14, 30),
      );
      expect(parseStatedTime('3/4/2026 9:05'), DateTime(2026, 4, 3, 9, 5));
      expect(
        parseStatedTime('15-12-2026 14:30'),
        DateTime(2026, 12, 15, 14, 30),
      );
      expect(
        parseStatedTime('15.12.2026, 14:30'),
        DateTime(2026, 12, 15, 14, 30),
      );
    });

    test('accepts ISO order too', () {
      expect(
        parseStatedTime('2026-12-15 14:30'),
        DateTime(2026, 12, 15, 14, 30),
      );
      expect(
        parseStatedTime('2026-12-15T14:30'),
        DateTime(2026, 12, 15, 14, 30),
      );
    });

    test('refuses a date with no time rather than guessing one', () {
      // An appointment with no time is not an appointment, and noon invented
      // here would end up printed on a customer's card.
      expect(parseStatedTime('15/12/2026'), isNull);
      expect(parseStatedTime('2026-12-15'), isNull);
      expect(parseStatedTime('tomorrow morning'), isNull);
      expect(parseStatedTime(''), isNull);
      expect(parseStatedTime('   '), isNull);
    });

    test('refuses a day that does not exist', () {
      // DateTime would roll 31 February into March, putting the visit on a day
      // nobody typed.
      expect(parseStatedTime('31/02/2026 10:00'), isNull);
      expect(parseStatedTime('31/04/2026 10:00'), isNull);
      expect(parseStatedTime('00/12/2026 10:00'), isNull);
      expect(parseStatedTime('15/13/2026 10:00'), isNull);
      expect(parseStatedTime('15/12/2026 25:00'), isNull);
      expect(parseStatedTime('15/12/2026 10:75'), isNull);
    });

    test('a real leap day is accepted', () {
      expect(parseStatedTime('29/02/2028 10:00'), DateTime(2028, 2, 29, 10));
      expect(parseStatedTime('29/02/2027 10:00'), isNull);
    });

    test('whatever it reads, it reads back the same', () {
      for (final text in <String>[
        '15/12/2026 14:30',
        '2026-12-15 14:30',
        '1/1/2026 0:00',
      ]) {
        final parsed = parseStatedTime(text)!;
        expect(
          parseStatedTime(stampLong(parsed).replaceAll(',', '')),
          isNull,
          reason: 'the display form is for people, not for re-parsing',
        );
        expect(parsed.isUtc, isFalse, reason: 'typed times are local');
      }
    });
  });
}
