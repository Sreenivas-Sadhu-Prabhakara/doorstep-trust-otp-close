import 'dart:convert';

import 'package:doorstep/domain/events.dart';
import 'package:doorstep/domain/register.dart';
import 'package:flutter_test/flutter_test.dart';

VisitEvent _event(
  EventKind kind, {
  String id = 'e1',
  String visitId = 'v1',
  RecordSide side = RecordSide.firm,
  DateTime? at,
  DateTime? statedAt,
  String personName = '',
  String idNumber = '',
  String address = '',
  String note = '',
  String submittedCode = '',
  int attempt = 0,
  String technicianId = '',
  String supersedesId = '',
  String photoSha256 = '',
}) => VisitEvent(
  id: id,
  kind: kind,
  side: side,
  recordedAt: at ?? DateTime(2026, 12, 15, 9),
  statedAt: statedAt,
  visitId: visitId,
  technicianId: technicianId,
  personName: personName,
  idNumber: idNumber,
  address: address,
  note: note,
  submittedCode: submittedCode,
  attempt: attempt,
  supersedesId: supersedesId,
  photoSha256: photoSha256,
);

Register _withVisit({String visitId = 'v1'}) => Register.emptyFirm
    .appended(
      _event(
        EventKind.technicianRecorded,
        id: 'e-tech',
        visitId: '',
        technicianId: 't1',
        personName: 'Arun Kumar',
        idNumber: 'SCS-114',
        photoSha256: 'abc123',
      ),
    )
    .appended(
      _event(
        EventKind.visitScheduled,
        id: 'e-visit',
        visitId: visitId,
        technicianId: 't1',
        personName: 'Mrs R Iyer',
        address: '14 Shanti Nagar',
        note: 'AC service',
        statedAt: DateTime(2026, 12, 18, 10, 30),
      ),
    );

void main() {
  group('the chain (trap 5)', () {
    test('an untouched register verifies', () {
      final check = _withVisit().verify();
      expect(check.intact, isTrue);
      expect(check.eventCount, 2);
      expect(check.brokenAtIndex, -1);
    });

    test('an empty register verifies', () {
      expect(Register.emptyFirm.verify().intact, isTrue);
    });

    test('altering a stored event breaks the chain and names it', () {
      // Round-trip through JSON, change one field in the stored record, and
      // read it back: exactly what somebody editing the file would do.
      final register = _withVisit();
      final raw = jsonDecode(jsonEncode(register.toJson())) as Map;
      final events = raw['events'] as List;
      (events[1] as Map)['address'] = '14 Shanti Nagar, flat 9';
      final tampered = Register.fromJson(raw);

      final check = tampered.verify();
      expect(check.intact, isFalse);
      expect(check.brokenAtIndex, 1);
      expect(check.brokenAtPosition, 2);
      expect(check.brokenEventId, 'e-visit');
      expect(check.detail, contains('altered'));
    });

    test('dropping an event breaks the chain', () {
      final register = _withVisit().appended(
        _event(EventKind.codeIssued, id: 'e-code'),
      );
      final raw = jsonDecode(jsonEncode(register.toJson())) as Map;
      (raw['events'] as List).removeAt(1);
      final check = Register.fromJson(raw).verify();
      expect(check.intact, isFalse);
      expect(check.brokenAtIndex, 1);
      expect(check.detail, contains('removed, reordered or altered'));
    });

    test('reordering two events breaks the chain', () {
      final register = _withVisit().appended(
        _event(EventKind.codeIssued, id: 'e-code'),
      );
      final raw = jsonDecode(jsonEncode(register.toJson())) as Map;
      final events = raw['events'] as List;
      final moved = events.removeAt(2);
      events.insert(1, moved);
      expect(Register.fromJson(raw).verify().intact, isFalse);
    });

    test('a register from a canonical form this build does not know is '
        'refused, not read as broken', () {
      final raw = jsonDecode(jsonEncode(_withVisit().toJson())) as Map;
      ((raw['events'] as List)[0] as Map)['v'] = 'doorstep-entry-v9';
      expect(
        () => Register.fromJson(raw),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('update the app'),
          ),
        ),
      );
    });
  });

  group('append-only (trap 4)', () {
    test('there is no edit or delete on a register', () {
      // The only public way to change one is appended(). If that ever gains a
      // sibling, this test is where to argue about it.
      final register = _withVisit();
      final again = register.appended(_event(EventKind.codeIssued, id: 'e3'));
      expect(
        register.events,
        hasLength(2),
        reason: 'the original is unchanged',
      );
      expect(again.events, hasLength(3));
    });

    test('an issued code can never be written into an event', () {
      expect(
        () => VisitEvent(
          id: 'x',
          kind: EventKind.codeIssued,
          side: RecordSide.firm,
          recordedAt: DateTime(2026),
          visitId: 'v1',
          submittedCode: '123456',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('a submission must say what was typed and which attempt it was', () {
      expect(
        () => VisitEvent(
          id: 'x',
          kind: EventKind.codeSubmitted,
          side: RecordSide.technician,
          recordedAt: DateTime(2026),
          visitId: 'v1',
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => VisitEvent(
          id: 'x',
          kind: EventKind.codeSubmitted,
          side: RecordSide.technician,
          recordedAt: DateTime(2026),
          visitId: 'v1',
          submittedCode: '123456',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('a correction must name what it supersedes', () {
      expect(
        () => VisitEvent(
          id: 'x',
          kind: EventKind.correction,
          side: RecordSide.firm,
          recordedAt: DateTime(2026),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('recorded and stated times stay apart', () {
      final state = _withVisit().visitById('v1')!;
      expect(state.visit.statedAt, DateTime(2026, 12, 18, 10, 30));
      expect(state.visit.scheduledAt, DateTime(2026, 12, 15, 9));
      expect(state.visit.statedAt, isNot(state.visit.scheduledAt));
    });
  });

  group('corrections supersede, they do not overwrite', () {
    test('the replay uses the correction and both events remain', () {
      final register = _withVisit().appended(
        _event(
          EventKind.correction,
          id: 'e-fix',
          visitId: '',
          technicianId: 't1',
          personName: 'Arun Kumar Nair',
          idNumber: 'SCS-114',
          photoSha256: 'def456',
          supersedesId: 'e-tech',
          note: 'surname was missing',
        ),
      );
      final technician = register.technicianById('t1')!;
      expect(technician.name, 'Arun Kumar Nair');
      expect(technician.photoSha256, 'def456');
      expect(register.events, hasLength(3), reason: 'the original is still in');
      expect(register.verify().intact, isTrue);
    });

    test('a correction of a correction is followed', () {
      final register = _withVisit()
          .appended(
            _event(
              EventKind.correction,
              id: 'fix1',
              visitId: '',
              technicianId: 't1',
              personName: 'Arun K',
              supersedesId: 'e-tech',
              note: 'first fix',
            ),
          )
          .appended(
            _event(
              EventKind.correction,
              id: 'fix2',
              visitId: '',
              technicianId: 't1',
              personName: 'Arun Kumar Nair',
              supersedesId: 'fix1',
              note: 'second fix',
            ),
          );
      expect(register.technicianById('t1')!.name, 'Arun Kumar Nair');
    });

    test('a correction can never carry code material', () {
      // Otherwise a technician appends a "correction" to a wrong attempt,
      // changes the digits, and guesses for ever past the attempt limit.
      expect(
        () => _event(
          EventKind.correction,
          id: 'sneaky',
          submittedCode: '481920',
          supersedesId: 'sub1',
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _event(
          EventKind.correction,
          id: 'sneaky',
          attempt: 1,
          supersedesId: 'sub1',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('a submission replays as written even if something supersedes it', () {
      // Belt and braces: the constructor already refuses a correction carrying
      // code material, and the replay ignores corrections to a submission too.
      final register = _withVisit()
          .appended(
            _event(
              EventKind.arrivalRecorded,
              id: 'arr',
              side: RecordSide.technician,
            ),
          )
          .appended(
            _event(
              EventKind.codeSubmitted,
              id: 'sub1',
              side: RecordSide.technician,
              submittedCode: '111111',
              attempt: 1,
            ),
          )
          .appended(
            _event(
              EventKind.correction,
              id: 'sneaky',
              side: RecordSide.technician,
              supersedesId: 'sub1',
              note: 'I typed it wrong',
            ),
          );
      final attempts = register.visitById('v1')!.attempts;
      expect(attempts, hasLength(1));
      expect(attempts.single.submittedCode, '111111');
      expect(attempts.single.attempt, 1);
      expect(register.visitById('v1')!.attemptsLeft, 2);
    });

    test('only four kinds of event can be corrected at all', () {
      expect(correctableKinds, <EventKind>{
        EventKind.technicianRecorded,
        EventKind.visitScheduled,
        EventKind.arrivalRecorded,
        EventKind.closedWithoutCode,
      });
      expect(correctableKinds, isNot(contains(EventKind.codeSubmitted)));
      expect(correctableKinds, isNot(contains(EventKind.codeMatched)));
      expect(correctableKinds, isNot(contains(EventKind.codeMismatched)));
    });

    test('a correction pointing at nothing is reported, not swallowed', () {
      final register = _withVisit().appended(
        _event(
          EventKind.correction,
          id: 'orphan',
          visitId: 'v1',
          supersedesId: 'an-event-that-is-not-here',
          note: 'from another file',
        ),
      );
      final dangling = register.danglingCorrections();
      expect(dangling, hasLength(1));
      expect(dangling.single.id, 'orphan');
    });
  });

  group('the outcome (trap 11)', () {
    Register submit(Register r, {required int attempt, required String code}) =>
        r.appended(
          _event(
            EventKind.codeSubmitted,
            id: 'sub$attempt',
            side: RecordSide.technician,
            submittedCode: code,
            attempt: attempt,
          ),
        );

    test('a booked visit with nothing back is not closed', () {
      final state = _withVisit().visitById('v1')!;
      expect(state.outcome, CloseOutcome.notClosed);
      expect(state.outcome.isCompletedWithCode, isFalse);
    });

    test('an unchecked submission is NOT closed', () {
      final register = submit(
        _withVisit().appended(
          _event(
            EventKind.arrivalRecorded,
            id: 'arr',
            side: RecordSide.technician,
          ),
        ),
        attempt: 1,
        code: '111111',
      );
      final state = register.visitById('v1')!;
      expect(state.outcome, CloseOutcome.codeSubmittedNotChecked);
      expect(state.outcome.isCompletedWithCode, isFalse);
      expect(state.outcome.needsAttention, isTrue);
      expect(state.uncheckedAttempts, hasLength(1));
    });

    test('a matched submission is the one completed outcome', () {
      final register = submit(
        _withVisit(),
        attempt: 1,
        code: '111111',
      ).appended(_event(EventKind.codeMatched, id: 'ok', attempt: 1));
      final state = register.visitById('v1')!;
      expect(state.outcome, CloseOutcome.closedWithCode);
      expect(state.outcome.isCompletedWithCode, isTrue);
      expect(state.outcome.needsAttention, isFalse);
      expect(state.attempts.single.verdict, AttemptVerdict.matched);
    });

    test('a checked mismatch is not closed and is not a success', () {
      final register = submit(
        _withVisit(),
        attempt: 1,
        code: '111111',
      ).appended(_event(EventKind.codeMismatched, id: 'no', attempt: 1));
      final state = register.visitById('v1')!;
      expect(state.outcome, CloseOutcome.codeCheckedMismatch);
      expect(state.outcome.isCompletedWithCode, isFalse);
      expect(state.outcome.needsAttention, isTrue);
    });

    test('closed with no code is not a completed visit', () {
      final register = _withVisit().appended(
        _event(
          EventKind.closedWithoutCode,
          id: 'noc',
          side: RecordSide.technician,
          note: 'nobody was in',
        ),
      );
      final state = register.visitById('v1')!;
      expect(state.outcome, CloseOutcome.closedWithoutCode);
      expect(state.outcome.isCompletedWithCode, isFalse);
      expect(state.closeReason, 'nobody was in');
    });

    test('an unchecked submission outranks a close with no code', () {
      // Three wrong tries then a no-code close: one of those codes might still
      // be the right one, so the visit is pending, never failed and never
      // closed, until the office has looked.
      var register = _withVisit();
      for (var i = 1; i <= 3; i++) {
        register = submit(register, attempt: i, code: '11111$i');
      }
      register = register.appended(
        _event(
          EventKind.closedWithoutCode,
          id: 'noc',
          side: RecordSide.technician,
          note: 'customer could not find the message',
        ),
      );
      expect(
        register.visitById('v1')!.outcome,
        CloseOutcome.codeSubmittedNotChecked,
      );

      // Once every try is checked and none matched, the no-code close stands.
      for (var i = 1; i <= 3; i++) {
        register = register.appended(
          _event(EventKind.codeMismatched, id: 'bad$i', attempt: i),
        );
      }
      expect(register.visitById('v1')!.outcome, CloseOutcome.closedWithoutCode);
    });

    test('a late match still wins over earlier mismatches', () {
      var register = submit(_withVisit(), attempt: 1, code: '111111');
      register = submit(register, attempt: 2, code: '222222');
      register = register
          .appended(_event(EventKind.codeMismatched, id: 'b1', attempt: 1))
          .appended(_event(EventKind.codeMatched, id: 'g2', attempt: 2));
      expect(register.visitById('v1')!.outcome, CloseOutcome.closedWithCode);
    });

    test('exactly one of the five outcomes counts as completed', () {
      final completed = CloseOutcome.values
          .where((o) => o.isCompletedWithCode)
          .toList();
      expect(completed, <CloseOutcome>[CloseOutcome.closedWithCode]);
      // And no two outcomes share a label, so none can be mistaken for another
      // on a screen.
      expect(
        CloseOutcome.values.map((o) => o.label).toSet(),
        hasLength(CloseOutcome.values.length),
      );
    });
  });

  group('attempts and the limit', () {
    test('attempts left counts down and never goes negative', () {
      var register = _withVisit().appended(
        _event(
          EventKind.arrivalRecorded,
          id: 'arr',
          side: RecordSide.technician,
        ),
      );
      expect(register.visitById('v1')!.attemptsLeft, 3);
      expect(register.visitById('v1')!.canSubmitCode, isTrue);

      for (var i = 1; i <= 4; i++) {
        register = register.appended(
          _event(
            EventKind.codeSubmitted,
            id: 'sub$i',
            side: RecordSide.technician,
            submittedCode: '00000$i',
            attempt: i,
          ),
        );
      }
      expect(register.visitById('v1')!.attemptsLeft, 0);
      expect(register.visitById('v1')!.canSubmitCode, isFalse);
    });

    test('no submission is allowed before an arrival is recorded', () {
      expect(_withVisit().visitById('v1')!.canSubmitCode, isFalse);
    });

    test('a matched code stops further submissions', () {
      final register = _withVisit()
          .appended(
            _event(
              EventKind.arrivalRecorded,
              id: 'arr',
              side: RecordSide.technician,
            ),
          )
          .appended(
            _event(
              EventKind.codeSubmitted,
              id: 's1',
              side: RecordSide.technician,
              submittedCode: '111111',
              attempt: 1,
            ),
          )
          .appended(_event(EventKind.codeMatched, id: 'ok', attempt: 1));
      expect(register.visitById('v1')!.canSubmitCode, isFalse);
    });
  });

  group('reading a register back', () {
    test('a round trip keeps every event and still verifies', () {
      final register = _withVisit().appended(
        _event(EventKind.codeIssued, id: 'e-code'),
      );
      final back = Register.fromJson(jsonDecode(jsonEncode(register.toJson())));
      expect(back.events, hasLength(3));
      expect(back.verify().intact, isTrue);
      expect(back.visitById('v1')!.visit.customerName, 'Mrs R Iyer');
      expect(back.side, RecordSide.firm);
    });

    test('a damaged event stops the read rather than vanishing', () {
      final raw = jsonDecode(jsonEncode(_withVisit().toJson())) as Map;
      ((raw['events'] as List)[1] as Map).remove('id');
      expect(() => Register.fromJson(raw), throwsA(isA<FormatException>()));
    });

    test('an unknown event kind stops the read', () {
      final raw = jsonDecode(jsonEncode(_withVisit().toJson())) as Map;
      ((raw['events'] as List)[1] as Map)['kind'] = 'something-new';
      expect(
        () => Register.fromJson(raw),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('does not know'),
          ),
        ),
      );
    });

    test('a file that is not a register is refused by name', () {
      expect(
        () => Register.fromJson(<String, dynamic>{'format': 'something-else'}),
        throwsA(isA<FormatException>()),
      );
      expect(() => Register.fromJson('nope'), throwsA(isA<FormatException>()));
    });
  });

  group('the code vault is separate from the register', () {
    test('it holds codes and refuses a malformed one', () {
      const vault = CodeVault();
      expect(vault.codeFor('v1'), isNull);
      final filled = vault.withCode('v1', '481920');
      expect(filled.codeFor('v1'), '481920');
      expect(filled.has('v1'), isTrue);
      expect(
        () => vault.withCode('v1', '48192'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('re-issuing replaces the code', () {
      final vault = const CodeVault()
          .withCode('v1', '111111')
          .withCode('v1', '222222');
      expect(vault.codeFor('v1'), '222222');
      expect(vault.length, 1);
    });

    test('a stored vault drops anything that is not a code', () {
      final vault = CodeVault.fromJson(<String, dynamic>{
        'v1': '481920',
        'v2': 'not-a-code',
        'v3': 7,
      });
      expect(vault.codeFor('v1'), '481920');
      expect(vault.codeFor('v2'), isNull);
      expect(vault.codeFor('v3'), isNull);
    });
  });

  test('visits needing attention come first', () {
    final register = _withVisit()
        .appended(
          _event(
            EventKind.visitScheduled,
            id: 'e-visit-2',
            visitId: 'v2',
            technicianId: 't1',
            personName: 'Mr D Cruz',
            address: '9 Mabini St',
            at: DateTime(2026, 12, 16, 9),
          ),
        )
        .appended(
          _event(
            EventKind.closedWithoutCode,
            id: 'noc',
            visitId: 'v1',
            side: RecordSide.technician,
            note: 'nobody was in',
          ),
        );
    final visits = register.visits();
    expect(
      visits.first.visit.id,
      'v1',
      reason:
          'needs attention, even though '
          'v2 was booked later',
    );
    expect(visits.last.visit.id, 'v2');
  });
}
