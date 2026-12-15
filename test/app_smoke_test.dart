/// Runs the real widget tree over a register held in a fake device folder.
///
/// These cover the rules that cannot be unit-tested: that the card a customer
/// reads carries the two sentences about what it proves and what it does not,
/// that the technician's screens never offer a verdict on a code, and that a
/// submitted-but-unchecked visit reads as not closed on both sides.
library;

import 'package:doorstep/data/doorstep_store.dart';
import 'package:doorstep/domain/disclosures.dart';
import 'package:doorstep/domain/register.dart';
import 'package:doorstep/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

Future<DoorstepStore> pumpApp(
  WidgetTester tester, {
  DoorstepStore? store,
}) async {
  // A cheap phone held in one hand at a front door.
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final built = store ?? DoorstepStore(FakeVisitFile());
  await built.load();
  await tester.pumpWidget(DoorstepApp(store: built));
  await tester.pumpAndSettle();
  return built;
}

Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a new device must say which side it is before anything else', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.text('Which phone is this?'), findsOneWidget);
    expect(find.text('The office'), findsOneWidget);
    expect(find.text("A technician's phone"), findsOneWidget);
    expect(
      find.textContaining('a technician device holds no visit codes at all'),
      findsOneWidget,
    );
    expect(find.text('New visit'), findsNothing);
  });

  testWidgets('the office is told to add a technician before booking', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('The office'));
    await tester.pumpAndSettle();

    expect(find.text('Office'), findsOneWidget);
    expect(find.text('Write down a technician first'), findsOneWidget);
    expect(find.text('New visit'), findsOneWidget);
    expect(find.textContaining('No visits yet'), findsOneWidget);
  });

  testWidgets('the customer card says what it proves and what it does not', (
    tester,
  ) async {
    final booked = await bookVisit(store: await officeStore());
    await pumpApp(tester, store: booked.office);

    await tester.tap(find.text("The customer's card"));
    await tester.pumpAndSettle();

    expect(find.text(kCardHeadline), findsWidgets);
    expect(find.text(kIdentityProves), findsOneWidget);
    expect(find.text(kIdentityDoesNotProve), findsOneWidget);
    expect(find.text('What it does NOT prove'), findsOneWidget);
    expect(find.text('Arun Kumar'), findsOneWidget);
    expect(find.text('SCS-114'), findsOneWidget);

    await scrollTo(tester, find.text(kCompareYourself));
    expect(find.text(kCompareYourself), findsOneWidget);
  });

  testWidgets('the card tells the customer to use their own live location', (
    tester,
  ) async {
    final booked = await bookVisit(store: await officeStore());
    await pumpApp(tester, store: booked.office);
    await tester.tap(find.text("The customer's card"));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.text(kLiveLocationHeadline));
    expect(find.text(kLiveLocationWhyNotHere), findsOneWidget);
    expect(
      find.textContaining('Share live location'),
      findsOneWidget,
      reason: 'the real phone feature, by name',
    );
    // There must be no control in this app that claims to share a location.
    expect(find.textContaining('Start sharing my location'), findsNothing);
    expect(find.textContaining('Share my live location'), findsNothing);
  });

  testWidgets('a card with no photo says so, loudly', (tester) async {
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
    await office.issueCode(visitId!);
    await pumpApp(tester, store: office);

    await tester.tap(find.text("The customer's card"));
    await tester.pumpAndSettle();

    expect(find.text('NO PHOTO ATTACHED'), findsOneWidget);
    await scrollTo(tester, find.textContaining(kNoPhotoOnCard));
    expect(find.textContaining(kNoPhotoOnCard), findsOneWidget);
  });

  testWidgets('the card is never shown as sent by the app', (tester) async {
    final booked = await bookVisit(store: await officeStore());
    await pumpApp(tester, store: booked.office);
    await tester.tap(find.text("The customer's card"));
    await tester.pumpAndSettle();

    expect(find.text('This app cannot send this'), findsOneWidget);
    await scrollTo(tester, find.text('Prepared is not sent'));
    expect(find.textContaining('Nobody has marked it sent'), findsOneWidget);
  });

  testWidgets('the technician screen offers no verdict on a code', (
    tester,
  ) async {
    final booked = await bookVisit(store: await officeStore());
    final phone = await technicianStore();
    await phone.importAssignment(booked.handout);
    await pumpApp(tester, store: phone);

    expect(find.text('My visits'), findsOneWidget);
    await tester.tap(find.text('Mrs R Iyer'));
    await tester.pumpAndSettle();

    expect(find.text(CloseOutcome.notClosed.label), findsOneWidget);
    expect(find.text(kTechnicianCannotJudge), findsOneWidget);
    // The arrival gate: no code can go in until arrival is recorded.
    expect(find.text('I have arrived'), findsOneWidget);
    final submit = find.widgetWithText(FilledButton, 'Type in the code');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    await tester.tap(find.text('I have arrived'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
  });

  testWidgets('a submitted code reads as not closed, not as done', (
    tester,
  ) async {
    final booked = await bookVisit(store: await officeStore());
    final phone = await technicianStore();
    await phone.importAssignment(booked.handout);
    await phone.recordArrival(booked.visitId);
    await pumpApp(tester, store: phone);

    await tester.tap(find.text('Mrs R Iyer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Type in the code'));
    await tester.pumpAndSettle();

    expect(find.text(kTechnicianCannotJudge), findsWidgets);
    await tester.enterText(find.byType(TextField).first, booked.code);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Record this attempt'));
    await tester.pumpAndSettle();

    // Even with the right code typed in, the phone says only that it is down.
    expect(find.text('Attempt 1 written down'), findsOneWidget);
    expect(find.text(kCloseIsProvisional), findsOneWidget);
    expect(find.textContaining('Correct'), findsNothing);
    expect(find.textContaining('Verified'), findsNothing);
    expect(find.textContaining('Closed with a matched code'), findsNothing);

    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();
    expect(find.text(CloseOutcome.codeSubmittedNotChecked.label), findsWidgets);
  });

  testWidgets('a close with no code is shown as not a completed visit', (
    tester,
  ) async {
    final booked = await bookVisit(store: await officeStore());
    final phone = await technicianStore();
    await phone.importAssignment(booked.handout);
    await phone.recordArrival(booked.visitId);
    await phone.closeWithoutCode(booked.visitId, 'Nobody was in at 10:30.');
    await pumpApp(tester, store: phone);

    expect(find.text(CloseOutcome.closedWithoutCode.label), findsOneWidget);
    await tester.tap(find.text('Mrs R Iyer'));
    await tester.pumpAndSettle();
    expect(find.text(CloseOutcome.closedWithoutCode.meaning), findsOneWidget);
    await scrollTo(tester, find.text('Closed with no code'));
    expect(find.text(kClosedWithoutCodeMeaning), findsOneWidget);
  });

  testWidgets('the register screen states what the chain cannot catch', (
    tester,
  ) async {
    final booked = await bookVisit(store: await officeStore());
    await pumpApp(tester, store: booked.office);

    await tester.tap(find.byIcon(Icons.receipt_long_outlined));
    await tester.pumpAndSettle();

    expect(find.textContaining('Chain intact across'), findsOneWidget);
    expect(find.text(kChainDoesNotProve), findsOneWidget);
    expect(find.text('What the chain does NOT show'), findsOneWidget);
    await scrollTo(tester, find.text(kAppendOnly));
    expect(find.text(kAppendOnly), findsOneWidget);
  });

  testWidgets('the about screen lists what the tool does not do', (
    tester,
  ) async {
    final booked = await bookVisit(store: await officeStore());
    await pumpApp(tester, store: booked.office);

    await tester.tap(find.byIcon(Icons.info_outline));
    await tester.pumpAndSettle();

    expect(find.text('This device is: Office'), findsOneWidget);
    await scrollTo(tester, find.text('What this tool does NOT do'));
    expect(find.textContaining('It checks nobody'), findsOneWidget);
    expect(find.textContaining('It shares no live location'), findsOneWidget);
    expect(find.textContaining('It sends nothing'), findsOneWidget);
    expect(find.textContaining('It syncs nothing'), findsOneWidget);
  });

  testWidgets(
    'a device that cannot keep anything says so on the first screen',
    (tester) async {
      final store = DoorstepStore(FakeVisitFile(available: false));
      await store.load();
      await store.chooseRole(DeviceRole.office);
      await pumpApp(tester, store: store);

      expect(find.text('Nothing is being kept on this device'), findsOneWidget);
      expect(find.text('The last change was not stored'), findsOneWidget);
    },
  );
}
