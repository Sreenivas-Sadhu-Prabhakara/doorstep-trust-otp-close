import 'package:doorstep/domain/assignment.dart';
import 'package:doorstep/domain/disclosures.dart';
import 'package:doorstep/domain/events.dart';
import 'package:doorstep/domain/register.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

Visit _visit({String purpose = 'Air-conditioner service'}) => Visit(
  id: 'v1',
  technicianId: 't1',
  customerName: 'Mrs R Iyer',
  address: '14 Shanti Nagar, Bengaluru 560027',
  purpose: purpose,
  statedAt: DateTime(2026, 12, 18, 10, 30),
  scheduledAt: DateTime(2026, 12, 15, 9),
  sourceEventId: 'e-visit',
);

Technician _technician({bool withPhoto = true}) => Technician(
  id: 't1',
  name: 'Arun Kumar',
  idNumber: 'SCS-114',
  photoSha256: withPhoto ? 'abc123' : '',
  recordedAt: DateTime(2026, 12, 15, 9),
  sourceEventId: 'e-tech',
);

void main() {
  group('the customer card', () {
    test('says what it proves and what it does not, in full', () {
      final text = customerCardText(
        firmName: 'Shree Cooling Services',
        technician: _technician(),
        visit: _visit(),
        code: '481920',
      );
      expect(text, contains(kIdentityProves));
      expect(text, contains(kIdentityDoesNotProve));
      expect(text, contains(kCompareYourself));
      expect(text, contains('Arun Kumar'));
      expect(text, contains('SCS-114'));
      expect(text, contains('not an official ID'));
      expect(text, contains('481 920'));
    });

    test('points at the phone for live location, and never fakes one', () {
      final text = customerCardText(
        firmName: 'Shree Cooling Services',
        technician: _technician(),
        visit: _visit(),
        code: '481920',
      );
      expect(text, contains(kLiveLocationUsePhone));
      expect(text, contains('Share live location'));
      expect(text, contains('Location sharing'));
      // The card must never suggest this app is tracking anybody.
      expect(text.toLowerCase(), isNot(contains('tracking')));
      expect(text.toLowerCase(), isNot(contains('we will share')));
    });

    test('a card with no photo says so in those words', () {
      final text = customerCardText(
        firmName: 'Shree Cooling Services',
        technician: _technician(withPhoto: false),
        visit: _visit(),
        code: '481920',
      );
      expect(text, contains('NOT attached'));
      expect(text, contains(kNoPhotoOnCard));
    });

    test('a card with no technician at all does not invent one', () {
      final text = customerCardText(
        firmName: '',
        technician: null,
        visit: _visit(),
        code: '481920',
      );
      expect(text, contains('(not recorded)'));
      expect(text, contains(kNoPhotoOnCard));
      expect(text, contains('the firm'));
    });

    test('an empty purpose falls back to plain words, not a blank', () {
      final text = customerCardText(
        firmName: 'Shree',
        technician: _technician(),
        visit: _visit(purpose: ''),
        code: '481920',
      );
      expect(text, contains('service visit'));
    });
  });

  group('the links the firm taps', () {
    test('a WhatsApp link is built only for a number wa.me accepts', () {
      expect(
        whatsAppLink('919876543210', 'hello'),
        startsWith('https://wa.me/919876543210?text='),
      );
      expect(
        whatsAppLink('+91 98765 43210', 'hello'),
        contains('wa.me/919876543210'),
      );
      expect(whatsAppLink('98765', 'hello'), isNull, reason: 'too short');
      expect(whatsAppLink('', 'hello'), isNull);
      expect(whatsAppLink('not a number', 'hello'), isNull);
      expect(
        whatsAppLink('9198765432109876', 'hello'),
        isNull,
        reason: 'too long for an international number',
      );
    });

    test('the message is percent-encoded so nothing is lost', () {
      final link = whatsAppLink('919876543210', 'a & b = c?')!;
      expect(link, contains('a%20%26%20b%20%3D%20c%3F'));
      expect(link, isNot(contains(' ')));
    });

    test('an SMS link is offered for any number', () {
      expect(smsLink('09171234567', 'hi'), startsWith('sms:09171234567?body='));
    });
  });

  group('the assignment handout', () {
    test('round-trips through its text form', () {
      final out = Assignment.fromVisit(
        visit: _visit(),
        technician: _technician(),
        firmName: 'Shree Cooling Services',
      );
      final back = Assignment.decode(out.encode());
      expect(back.visitId, 'v1');
      expect(back.customerName, 'Mrs R Iyer');
      expect(back.address, contains('Shanti Nagar'));
      expect(back.technicianName, 'Arun Kumar');
      expect(back.firmName, 'Shree Cooling Services');
    });

    test('a parse failure says exactly what is wrong (trap 11)', () {
      expect(
        () => Assignment.decode(''),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('Nothing was pasted in'),
          ),
        ),
      );
      expect(
        () => Assignment.decode('{not json'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('not even a complete record'),
          ),
        ),
      );
      expect(
        () => Assignment.decode('{"format":"something-else"}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('only reads'),
          ),
        ),
      );
      expect(
        () => Assignment.decode('{"format":"$kAssignmentFormat"}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('no visit number'),
          ),
        ),
      );
      expect(
        () => Assignment.decode(
          '{"format":"$kAssignmentFormat","visitId":"v1","customerName":"A"}',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('no address'),
          ),
        ),
      );
    });

    test('pasting a close report into the handout box says which is which', () {
      expect(
        () => Assignment.decode('{"format":"$kCloseReportFormat"}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('That is a close report'),
          ),
        ),
      );
    });
  });

  group('the close report', () {
    test('carries only the technician-side events for one visit', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      await phone.recordArrival(booked.visitId);
      await phone.submitCode(booked.visitId, '123456');

      final report = CloseReport.fromRegister(
        register: phone.register,
        visitId: booked.visitId,
      );
      final kinds = report.events.map((e) => e.kind).toSet();
      expect(kinds, <EventKind>{
        EventKind.arrivalRecorded,
        EventKind.codeSubmitted,
      });
      expect(report.technicianChainHead, isNotEmpty);
      expect(report.events.every((e) => e.visitId == booked.visitId), isTrue);
    });

    test('round-trips and refuses a mixed-up one', () async {
      final booked = await bookVisit();
      final phone = await technicianStore();
      await phone.importAssignment(booked.handout);
      await phone.recordArrival(booked.visitId);
      final text = CloseReport.fromRegister(
        register: phone.register,
        visitId: booked.visitId,
      ).encode();

      final back = CloseReport.decode(text);
      expect(back.visitId, booked.visitId);
      expect(back.events, hasLength(1));

      expect(
        () => CloseReport.decode(
          text.replaceFirst(
            '"visitId": "${booked.visitId}"',
            '"visitId": "vX"',
          ),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('an empty report is refused rather than read as a quiet visit', () {
      expect(
        () => CloseReport.decode(
          '{"format":"$kCloseReportFormat","visitId":"v1","events":[]}',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('carries no events at all'),
          ),
        ),
      );
    });

    test('pasting a handout into the report box says which is which', () {
      expect(
        () => CloseReport.decode('{"format":"$kAssignmentFormat"}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('That is an assignment handout'),
          ),
        ),
      );
    });
  });

  group('the register as text', () {
    test(
      'states what the chain does and does not show, and carries no code',
      () async {
        final booked = await bookVisit();
        final text = registerAsText(
          booked.office.register,
          firmName: booked.office.firmName,
        );
        expect(text, contains(kChainProves));
        expect(text, contains(kChainDoesNotProve));
        expect(text, contains(kTimesAreSeparate));
        expect(text, contains(kOwnLayoutNotice));
        expect(text, contains('Chain: intact'));
        expect(text, contains('doorstep-entry-v1'));
        expect(
          text,
          isNot(contains(booked.code)),
          reason:
              'an issued code is never in the register, so never in its text',
        );
      },
    );

    test('a broken chain is named in the text form too', () {
      final register = Register.emptyFirm.appended(
        VisitEvent(
          id: 'e1',
          kind: EventKind.visitScheduled,
          side: RecordSide.firm,
          recordedAt: DateTime(2026, 12, 15, 9),
          visitId: 'v1',
          personName: 'A',
          address: 'B',
        ),
      );
      final broken = Register(
        events: <VisitEvent>[
          VisitEvent(
            id: register.events.first.id,
            kind: register.events.first.kind,
            side: register.events.first.side,
            recordedAt: register.events.first.recordedAt,
            visitId: 'v1',
            personName: 'SOMEBODY ELSE',
            address: 'B',
            prevHash: '',
            hash: register.events.first.hash,
          ),
        ],
      );
      expect(registerAsText(broken), contains('BROKEN at event 1'));
    });
  });

  test('the layout notice says it is this tool own format', () {
    expect(kOwnLayoutNotice, contains('not a standard'));
    expect(kOwnLayoutNotice, contains('Do not file it'));
  });
}
