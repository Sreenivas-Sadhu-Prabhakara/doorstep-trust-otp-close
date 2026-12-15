/// The test that holds this tool's one security property.
///
/// The claim is narrow and exact: **no technician-facing code path can obtain
/// or derive the visit code.** Not a hash of it, not a commitment to it, not a
/// salt, not a truncation - nothing it could be worked out from.
///
/// These run the real stores over a real handout and a real close report, and
/// then go looking for the code in every byte that ever reaches the technician
/// side. The whole point of the architecture is that there is nothing to find:
/// the code is compared only at the office, so the technician's device needs
/// nothing to check it against.
library;

import 'dart:convert';

import 'package:doorstep/data/doorstep_store.dart';
import 'package:doorstep/domain/assignment.dart';
import 'package:doorstep/domain/events.dart';
import 'package:doorstep/domain/hash_chain.dart';
import 'package:doorstep/domain/register.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

/// Every shape a six-digit code could be hidden in, for a given code.
///
/// Hunting for the digits alone is not enough: a commitment would be a hash, so
/// the search covers the hashes a lazy implementation would reach for.
List<String> _tracesOf(String code) => <String>[
  code,
  '${code.substring(0, 3)} ${code.substring(3)}',
  '${code.substring(0, 3)}-${code.substring(3)}',
  sha256OfText(code),
  sha256OfText(code).substring(0, 16),
  chainHash(version: currentChainVersion, prevHash: '', fields: <String>[code]),
  base64Encode(utf8.encode(code)),
];

void main() {
  group('the handout carries nothing a code can be worked out from', () {
    test('neither the code nor any hash of it appears in the text', () async {
      final booked = await bookVisit();
      final handout = booked.handout;
      for (final trace in _tracesOf(booked.code)) {
        expect(
          handout,
          isNot(contains(trace)),
          reason: 'the handout leaks something derived from the code',
        );
      }
    });

    test('the handout has no field that could hold a commitment', () async {
      final booked = await bookVisit();
      final decoded = jsonDecode(booked.handout) as Map<String, dynamic>;
      // An allow-list, not a deny-list: a field added later fails this test
      // until somebody has thought about what it carries.
      expect(decoded.keys.toSet(), <String>{
        'format',
        'visitId',
        'technicianId',
        'technicianName',
        'technicianIdNumber',
        'customerName',
        'address',
        'purpose',
        'statedAt',
        'firmName',
      });
    });

    test('it still carries what a technician actually needs', () async {
      final booked = await bookVisit();
      final assignment = Assignment.decode(booked.handout);
      expect(assignment.customerName, 'Mrs R Iyer');
      expect(assignment.address, contains('Shanti Nagar'));
      expect(assignment.technicianName, 'Arun Kumar');
      // Carried as UTC and shown in local time, so the same instant survives a
      // handout crossing a time zone.
      expect(
        assignment.statedAt!.isAtSameMomentAs(DateTime(2026, 12, 18, 10, 30)),
        isTrue,
      );
    });
  });

  group("nothing on the technician's device holds the code", () {
    test(
      'the whole technician store, serialised, contains no trace of it',
      () async {
        final booked = await bookVisit();
        final file = FakeVisitFile();
        final phone = await technicianStore(file);
        await phone.importAssignment(booked.handout);
        await phone.recordArrival(booked.visitId);
        // The technician submits the right code, read out by the customer.
        final result = await phone.submitCode(booked.visitId, booked.code);
        expect(result.ok, isTrue);

        // The submitted digits are legitimately in the register - the customer
        // said them out loud. What must not be there is anything the phone held
        // *before* that: a stored code, a hash, a commitment, a salt.
        final stored = jsonDecode(file.contents!) as Map<String, dynamic>;
        expect(
          stored.containsKey('codes'),
          isFalse,
          reason: 'a technician device must not even have a codes map',
        );
        expect(phone.vault.length, 0);
        expect(phone.vault.codeFor(booked.visitId), isNull);

        // Every hash-shaped trace must be absent from the whole file.
        for (final trace in _tracesOf(booked.code).skip(3)) {
          expect(file.contents, isNot(contains(trace)));
        }
      },
    );

    test(
      'before any submission there is no trace of the code at all',
      () async {
        final booked = await bookVisit();
        final file = FakeVisitFile();
        final phone = await technicianStore(file);
        await phone.importAssignment(booked.handout);
        await phone.recordArrival(booked.visitId);

        for (final trace in _tracesOf(booked.code)) {
          expect(
            file.contents,
            isNot(contains(trace)),
            reason: 'the code reached the phone before the customer said it',
          );
        }
      },
    );

    test('a technician store cannot be made to hold a code', () async {
      final phone = await technicianStore();
      // The office-only entry points all refuse on a technician device.
      expect(await phone.issueCode('v1'), isNull);
      expect(
        await phone.recordTechnician(name: 'Someone', idNumber: 'X'),
        isNull,
      );
      expect(
        await phone.scheduleVisit(
          technicianId: 't1',
          customerName: 'A',
          address: 'B',
          purpose: '',
          statedAt: null,
        ),
        isNull,
      );
      expect(phone.vault.length, 0);
    });

    test(
      'switching a device to technician erases the codes that were on it',
      () async {
        final file = FakeVisitFile();
        final booked = await bookVisit(store: await officeStore(file));
        expect(booked.office.vault.codeFor(booked.visitId), booked.code);

        await booked.office.chooseRole(DeviceRole.technician);
        expect(booked.office.vault.length, 0);
        expect(booked.office.register.events, isEmpty);
        expect(file.contents, isNot(contains(booked.code)));
      },
    );
  });

  group('the close report carries only what was typed in', () {
    test('it holds the submitted digits and no issued code', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      await phone.recordArrival(booked.visitId);
      await phone.submitCode(booked.visitId, '999999');

      final report = CloseReport.fromRegister(
        register: phone.register,
        visitId: booked.visitId,
      );
      final text = report.encode();
      expect(text, contains('999999'), reason: 'the attempt is recorded');
      for (final trace in _tracesOf(booked.code)) {
        expect(text, isNot(contains(trace)));
      }
    });
  });

  group('only the office can judge a code', () {
    test('a submission on the phone says nothing about being right', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      await phone.recordArrival(booked.visitId);

      final result = await phone.submitCode(booked.visitId, booked.code);
      expect(result.ok, isTrue);
      expect(result.attempt, 1);
      expect(result.attemptsLeft, 2);
      // The phone's own view of the visit is "not checked", even though the
      // code happens to be right.
      final state = phone.register.visitById(booked.visitId)!;
      expect(state.outcome, CloseOutcome.codeSubmittedNotChecked);
      expect(state.attempts.single.verdict, AttemptVerdict.notChecked);
      expect(state.outcome.isCompletedWithCode, isFalse);
    });

    test(
      'the office import is the only thing that produces a verdict',
      () async {
        final booked = await bookVisit();
        final phone = await technicianStore();
        await phone.importAssignment(booked.handout);
        await phone.recordArrival(booked.visitId);
        await phone.submitCode(booked.visitId, booked.code);

        final report = CloseReport.fromRegister(
          register: phone.register,
          visitId: booked.visitId,
        ).encode();

        final outcome = await booked.office.importCloseReport(report);
        expect(outcome.ok, isTrue, reason: outcome.problem);
        expect(outcome.outcome, CloseOutcome.closedWithCode);

        final state = booked.office.register.visitById(booked.visitId)!;
        expect(state.outcome.isCompletedWithCode, isTrue);
        expect(state.attempts.single.verdict, AttemptVerdict.matched);
        // And the verdict is itself an event, chained like everything else.
        expect(
          state.visit.id,
          booked.office.register.visitById(booked.visitId)!.visit.id,
        );
        expect(booked.office.register.verify().intact, isTrue);
      },
    );

    test('a wrong code is recorded as a mismatch, not as a close', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      await phone.recordArrival(booked.visitId);
      // A code that is definitely not the issued one.
      final wrong = booked.code == '000000' ? '111111' : '000000';
      await phone.submitCode(booked.visitId, wrong);

      final outcome = await booked.office.importCloseReport(
        CloseReport.fromRegister(
          register: phone.register,
          visitId: booked.visitId,
        ).encode(),
      );
      expect(outcome.ok, isTrue, reason: outcome.problem);
      expect(outcome.outcome, CloseOutcome.codeCheckedMismatch);
      expect(outcome.outcome!.isCompletedWithCode, isFalse);
      expect(outcome.summary, contains('0 matched, 1 did not match'));
    });

    test(
      'a report for a visit with no code issued stays unchecked, loudly',
      () async {
        final office = await officeStore();
        final technician = await office.recordTechnician(
          name: 'Arun Kumar',
          idNumber: 'SCS-114',
        );
        final visitId = await office.scheduleVisit(
          technicianId: technician!.id,
          customerName: 'Mrs R Iyer',
          address: '14 Shanti Nagar',
          purpose: 'AC service',
          statedAt: DateTime(2026, 12, 18, 10, 30),
        );
        final handout = Assignment.fromVisit(
          visit: office.register.visitById(visitId!)!.visit,
          technician: technician,
          firmName: office.firmName,
        ).encode();

        final phone = await technicianStore();
        await phone.importAssignment(handout);
        await phone.recordArrival(visitId);
        await phone.submitCode(visitId, '123456');

        final outcome = await office.importCloseReport(
          CloseReport.fromRegister(
            register: phone.register,
            visitId: visitId,
          ).encode(),
        );
        expect(outcome.ok, isTrue, reason: outcome.problem);
        expect(outcome.outcome, CloseOutcome.codeSubmittedNotChecked);
        expect(outcome.summary, contains('No code was ever issued'));
        expect(outcome.summary, contains('NOT closed'));
      },
    );

    test('importing the same report twice does not double-count', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      await phone.recordArrival(booked.visitId);
      await phone.submitCode(booked.visitId, booked.code);
      final report = CloseReport.fromRegister(
        register: phone.register,
        visitId: booked.visitId,
      ).encode();

      await booked.office.importCloseReport(report);
      final again = await booked.office.importCloseReport(report);
      expect(again.ok, isTrue, reason: again.problem);
      expect(again.summary, contains('already here'));
      final state = booked.office.register.visitById(booked.visitId)!;
      expect(state.attempts, hasLength(1));
      expect(state.outcome, CloseOutcome.closedWithCode);
    });

    test('a report for an unknown visit is refused loudly', () async {
      final office = await officeStore();
      final phone = await technicianStore();
      final other = await bookVisit();
      await phone.importAssignment(other.handout);
      await phone.recordArrival(other.visitId);
      await phone.submitCode(other.visitId, '123456');

      final outcome = await office.importCloseReport(
        CloseReport.fromRegister(
          register: phone.register,
          visitId: other.visitId,
        ).encode(),
      );
      expect(outcome.ok, isFalse);
      expect(outcome.problem, contains('has no visit numbered'));
      expect(
        office.register.events.where((e) => e.kind == EventKind.codeSubmitted),
        isEmpty,
      );
    });
  });

  group('the rate limit', () {
    test('three attempts, then no more, and every one is recorded', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      await phone.recordArrival(booked.visitId);

      for (var i = 1; i <= 3; i++) {
        final result = await phone.submitCode(booked.visitId, '00000$i');
        expect(result.ok, isTrue);
        expect(result.attempt, i);
      }
      final fourth = await phone.submitCode(booked.visitId, '000004');
      expect(fourth.ok, isFalse);
      expect(
        fourth.refusal,
        contains('attempts for this visit have been used'),
      );

      final state = phone.register.visitById(booked.visitId)!;
      expect(state.attempts, hasLength(3));
      expect(state.attemptsLeft, 0);
      expect(state.canSubmitCode, isFalse);
    });

    test(
      'a malformed code is refused and does not use up an attempt',
      () async {
        final booked = await bookVisit();
        final phone = await technicianStore();
        await phone.importAssignment(booked.handout);
        await phone.recordArrival(booked.visitId);

        final short = await phone.submitCode(booked.visitId, '1234');
        expect(short.ok, isFalse);
        expect(short.refusal, contains('did not use up an attempt'));
        expect(phone.register.visitById(booked.visitId)!.attemptsLeft, 3);
      },
    );

    test('spaces and dashes in a spoken code are accepted', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      await phone.recordArrival(booked.visitId);
      final spaced =
          '${booked.code.substring(0, 3)} ${booked.code.substring(3)}';
      final result = await phone.submitCode(booked.visitId, spaced);
      expect(result.ok, isTrue);
      expect(
        phone.register.visitById(booked.visitId)!.attempts.single.submittedCode,
        booked.code,
      );
    });

    test('a submission before arrival is refused', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      final result = await phone.submitCode(booked.visitId, '123456');
      expect(result.ok, isFalse);
      expect(result.refusal, contains('Record your arrival first'));
    });

    test('a code cannot be added after a close with no code', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      await phone.recordArrival(booked.visitId);
      expect(
        await phone.closeWithoutCode(booked.visitId, 'nobody was in'),
        isNull,
      );
      final result = await phone.submitCode(booked.visitId, booked.code);
      expect(result.ok, isFalse);
      expect(result.refusal, contains('already closed without a code'));
    });

    test('a close with no code needs a real reason', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      await phone.recordArrival(booked.visitId);
      expect(
        await phone.closeWithoutCode(booked.visitId, ' no '),
        contains('Write down what happened'),
      );
      expect(
        phone.register.visitById(booked.visitId)!.outcome,
        CloseOutcome.notClosed,
      );
    });
  });
}
