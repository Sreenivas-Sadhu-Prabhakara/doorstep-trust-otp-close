/// Every layout this tool writes out, in one file.
///
/// Three things leave the office device and one comes back:
///
/// * the **customer card** - plain text the firm sends the customer;
/// * the **assignment handout** - what the technician's app imports, carrying
///   no code and nothing a code could be worked out from;
/// * the **close report** - what the technician's app hands back;
/// * the **register export** - a plain-text copy of the whole register.
///
/// **These are this tool's own working layouts.** There is no standard here,
/// nobody prescribes them, and no other software reads them. They are kept in
/// this one file so that changing one is a single edit (trap 2), and the UI and
/// the README say the same thing: do not treat a handout or a close report as a
/// document anyone else will accept.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dart:convert';

import 'dates.dart';
import 'disclosures.dart';
import 'events.dart';
import 'otp.dart';
import 'register.dart';

/// Shown in the UI wherever one of these files is produced, and repeated in the
/// README and the docs page.
const String kOwnLayoutNotice =
    "This is this tool's own working layout, not a standard and not a form "
    'anyone prescribes. Only this app reads it. Do not file it, and do not '
    'expect other software to accept it.';

/// The format tag on a handout. Bumped if the layout ever changes.
const String kAssignmentFormat = 'doorstep-assignment-v1';

/// The format tag on a close report.
const String kCloseReportFormat = 'doorstep-close-report-v1';

// ---------------------------------------------------------------- the card

/// The message the firm prepares for the customer.
///
/// Prepared, never sent: this app makes no network call of any kind. It writes
/// the words, the firm sends them from their own phone, and only a person can
/// mark it sent (trap 1).
///
/// [code] is the issued code. This is the one and only place a code is written
/// into text, and that text goes to the **customer**.
String customerCardText({
  required String firmName,
  required Technician? technician,
  required Visit visit,
  required String code,
}) {
  final b = StringBuffer();
  b.writeln('$kCardHeadline:');
  b.writeln();
  b.writeln('Name:  ${technician?.name ?? '(not recorded)'}');
  b.writeln(
    'ID no: ${technician?.idNumber ?? '(not recorded)'} (issued by '
    '${firmName.isEmpty ? 'the firm' : firmName}, not an official ID)',
  );
  b.writeln(
    'Photo: ${technician != null && technician.hasPhoto ? 'attached separately - compare it yourself' : 'NOT attached'}',
  );
  b.writeln(
    'Visit: ${visit.purpose.isEmpty ? 'service visit' : visit.purpose}',
  );
  b.writeln('At:    ${visit.address}');
  b.writeln(
    'Time:  ${visit.statedAt == null ? '(not stated)' : stampLong(visit.statedAt!)} (as stated by the firm)',
  );
  b.writeln();
  b.writeln('Your code for this visit: ${formatOtpForReading(code)}');
  b.writeln(
    'Read it out only when you are satisfied the visit is finished. The '
    'technician types it in to close the job. Do not send it to anyone, and '
    'do not read it out over the phone to someone who calls you.',
  );
  b.writeln();
  b.writeln('WHAT THIS CARD PROVES');
  b.writeln(kIdentityProves);
  b.writeln();
  b.writeln('WHAT IT DOES NOT PROVE');
  b.writeln(kIdentityDoesNotProve);
  b.writeln();
  b.writeln(kCompareYourself);
  if (technician == null || !technician.hasPhoto) {
    b.writeln();
    b.writeln(kNoPhotoOnCard);
  }
  b.writeln();
  b.writeln('BEFORE THEY ARRIVE');
  b.writeln(kLiveLocationUsePhone);
  for (final step in kLiveLocationSteps) {
    b.writeln('- $step');
  }
  return b.toString();
}

/// A `wa.me` link that opens WhatsApp with the card already typed.
///
/// The firm taps it on their own phone; this app never opens it by itself and
/// never sends anything. [phone] must already be in international form without
/// a plus, e.g. `919876543210` - `wa.me` rejects anything else, so a number
/// that is not all digits returns null and the UI says to use the share sheet
/// instead, rather than handing over a link that will fail at the door.
String? whatsAppLink(String phone, String message) {
  final digits = phone.replaceAll(RegExp(r'[\s\-()+]'), '');
  if (!RegExp(r'^[0-9]{8,15}$').hasMatch(digits)) return null;
  return 'https://wa.me/$digits?text=${Uri.encodeComponent(message)}';
}

/// An `sms:` link with the card as the body, for a phone with no WhatsApp.
String smsLink(String phone, String message) {
  final digits = phone.replaceAll(RegExp(r'[\s()-]'), '');
  return 'sms:$digits?body=${Uri.encodeComponent(message)}';
}

// ----------------------------------------------------------- the assignment

/// What the office hands a technician for one visit.
///
/// Note the fields that are **not** here: no code, no hash of a code, no
/// commitment to a code, no salt, nothing derived from one. A technician's app
/// is given no way to work out or check the code - that is the whole point, and
/// `test/otp_secrecy_test.dart` asserts it over the encoded text.
class Assignment {
  const Assignment({
    required this.visitId,
    required this.technicianId,
    required this.technicianName,
    required this.technicianIdNumber,
    required this.customerName,
    required this.address,
    required this.purpose,
    required this.statedAt,
    required this.firmName,
  });

  final String visitId;
  final String technicianId;
  final String technicianName;
  final String technicianIdNumber;
  final String customerName;
  final String address;
  final String purpose;

  /// The stated appointment time, as the firm typed it.
  final DateTime? statedAt;

  final String firmName;

  /// Builds a handout from a visit in the office register.
  static Assignment fromVisit({
    required Visit visit,
    required Technician? technician,
    required String firmName,
  }) => Assignment(
    visitId: visit.id,
    technicianId: visit.technicianId,
    technicianName: technician?.name ?? '',
    technicianIdNumber: technician?.idNumber ?? '',
    customerName: visit.customerName,
    address: visit.address,
    purpose: visit.purpose,
    statedAt: visit.statedAt,
    firmName: firmName,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'format': kAssignmentFormat,
    'visitId': visitId,
    'technicianId': technicianId,
    'technicianName': technicianName,
    'technicianIdNumber': technicianIdNumber,
    'customerName': customerName,
    'address': address,
    if (purpose.isNotEmpty) 'purpose': purpose,
    if (statedAt != null) 'statedAt': statedAt!.toUtc().toIso8601String(),
    'firmName': firmName,
  };

  /// The handout as text, for the clipboard or the share sheet.
  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Reads a handout back, or throws [FormatException] saying exactly what is
  /// wrong with it. A technician who pastes the wrong thing is told so (trap
  /// 11); nothing is guessed and no field is defaulted into place.
  static Assignment decode(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Nothing was pasted in.');
    }
    Object? raw;
    try {
      raw = jsonDecode(trimmed);
    } on FormatException catch (e) {
      throw FormatException(
        'That is not an assignment handout - it is not even a complete record '
        '(${e.message}). Copy the whole handout, from the first { to the '
        'last }.',
      );
    }
    if (raw is! Map) {
      throw const FormatException('That is not an assignment handout.');
    }
    final format = raw['format'];
    if (format != kAssignmentFormat) {
      throw FormatException(
        format == kCloseReportFormat
            ? 'That is a close report, not an assignment handout. A close '
                  'report goes back to the office, not into a phone.'
            : 'That says it is "$format". This app only reads '
                  '$kAssignmentFormat handouts.',
      );
    }
    final visitId = raw['visitId'];
    if (visitId is! String || visitId.isEmpty) {
      throw const FormatException(
        'The handout has no visit number, so nothing recorded against it could '
        'be matched back to a visit.',
      );
    }
    final customerName = raw['customerName'];
    final address = raw['address'];
    if (customerName is! String || customerName.trim().isEmpty) {
      throw const FormatException('The handout names no customer.');
    }
    if (address is! String || address.trim().isEmpty) {
      throw const FormatException('The handout has no address.');
    }
    final statedAt = raw['statedAt'];
    return Assignment(
      visitId: visitId,
      technicianId: _text(raw['technicianId']),
      technicianName: _text(raw['technicianName']),
      technicianIdNumber: _text(raw['technicianIdNumber']),
      customerName: customerName,
      address: address,
      purpose: _text(raw['purpose']),
      statedAt: statedAt is String ? DateTime.tryParse(statedAt) : null,
      firmName: _text(raw['firmName']),
    );
  }
}

// --------------------------------------------------------- the close report

/// What a technician's app hands back to the office.
///
/// It carries the technician-side events for one visit, exactly as they were
/// written, plus the head hash of the technician's own chain so the two
/// registers can be tied together. The office re-seals these events into its
/// own chain on import, which gives them new hashes - the original head hash is
/// recorded alongside, so the technician's copy can still be checked against it.
class CloseReport {
  const CloseReport({
    required this.visitId,
    required this.events,
    required this.technicianChainHead,
  });

  final String visitId;

  /// Arrival, submissions and any close-without-code, oldest first.
  final List<VisitEvent> events;

  /// The last hash in the technician's own register when the report was made.
  final String technicianChainHead;

  /// Builds a report for [visitId] out of a technician's register.
  static CloseReport fromRegister({
    required Register register,
    required String visitId,
  }) {
    const reportable = <EventKind>{
      EventKind.arrivalRecorded,
      EventKind.codeSubmitted,
      EventKind.closedWithoutCode,
      EventKind.correction,
    };
    return CloseReport(
      visitId: visitId,
      events: register.events
          .where((e) => e.visitId == visitId && reportable.contains(e.kind))
          .toList(growable: false),
      technicianChainHead: register.headHash,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'format': kCloseReportFormat,
    'visitId': visitId,
    'technicianChainHead': technicianChainHead,
    'events': events.map((e) => e.toJson()).toList(),
  };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Reads a report back, or throws [FormatException] naming the problem.
  static CloseReport decode(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Nothing was pasted in.');
    }
    Object? raw;
    try {
      raw = jsonDecode(trimmed);
    } on FormatException catch (e) {
      throw FormatException(
        'That is not a close report - it is not a complete record '
        '(${e.message}). Copy the whole report, from the first { to the '
        'last }.',
      );
    }
    if (raw is! Map) {
      throw const FormatException('That is not a close report.');
    }
    final format = raw['format'];
    if (format != kCloseReportFormat) {
      throw FormatException(
        format == kAssignmentFormat
            ? 'That is an assignment handout, not a close report. It is the '
                  'file this office sent out, not the one that comes back.'
            : 'That says it is "$format". This app only reads '
                  '$kCloseReportFormat reports.',
      );
    }
    final visitId = raw['visitId'];
    if (visitId is! String || visitId.isEmpty) {
      throw const FormatException('The report names no visit.');
    }
    final rawEvents = raw['events'];
    if (rawEvents is! List || rawEvents.isEmpty) {
      throw const FormatException(
        'The report carries no events at all, so there is nothing in it to '
        'record. Nothing has been imported.',
      );
    }
    final events = <VisitEvent>[];
    for (var i = 0; i < rawEvents.length; i++) {
      final event = VisitEvent.fromJson(rawEvents[i], index: i);
      if (event.visitId != visitId) {
        throw FormatException(
          'Event ${i + 1} in the report is for visit "${event.visitId}", not '
          'for "$visitId". Nothing has been imported.',
        );
      }
      events.add(event);
    }
    return CloseReport(
      visitId: visitId,
      events: events,
      technicianChainHead: _text(raw['technicianChainHead']),
    );
  }
}

// -------------------------------------------------------- register as text

/// The whole register as readable text, for printing or handing to a lawyer.
///
/// Carries no issued code: codes are not in the register at all (see
/// [CodeVault]), so there is nothing here to redact.
String registerAsText(Register register, {String firmName = ''}) {
  final check = register.verify();
  final b = StringBuffer()
    ..writeln('Doorstep visit register')
    ..writeln(
      'Kept by: ${firmName.isEmpty ? register.side.label : firmName} '
      '(${register.side.label} side)',
    )
    ..writeln('Events: ${register.events.length}')
    ..writeln(
      'Chain: ${check.intact ? 'intact' : 'BROKEN at event ${check.brokenAtPosition}'}',
    )
    ..writeln(
      'Canonical form: ${register.events.isEmpty ? '-' : register.events.first.version}',
    )
    ..writeln()
    ..writeln(kChainProves)
    ..writeln(kChainDoesNotProve)
    ..writeln()
    ..writeln(kTimesAreSeparate)
    ..writeln()
    ..writeln(kOwnLayoutNotice)
    ..writeln()
    ..writeln('---');
  for (var i = 0; i < register.events.length; i++) {
    final e = register.events[i];
    b
      ..writeln()
      ..writeln('#${i + 1}  ${e.kind.label}  [${e.side.label}]')
      ..writeln('    recorded ${stampLong(e.recordedAt)}');
    if (e.statedAt != null) {
      b.writeln('    stated   ${stampLong(e.statedAt!)}');
    }
    if (e.visitId.isNotEmpty) b.writeln('    visit    ${e.visitId}');
    if (e.personName.isNotEmpty) b.writeln('    name     ${e.personName}');
    if (e.idNumber.isNotEmpty) b.writeln('    id no    ${e.idNumber}');
    if (e.address.isNotEmpty) b.writeln('    address  ${e.address}');
    if (e.note.isNotEmpty) b.writeln('    note     ${e.note}');
    if (e.submittedCode.isNotEmpty) {
      b.writeln('    typed in ${e.submittedCode} (attempt ${e.attempt})');
    }
    if (e.photoSha256.isNotEmpty) b.writeln('    photo    ${e.photoSha256}');
    if (e.supersedesId.isNotEmpty) {
      b.writeln('    replaces ${e.supersedesId}');
    }
    b.writeln('    hash     ${e.hash}');
  }
  return b.toString();
}

String _text(Object? v) => v is String ? v : '';
