/// The register, and everything derived by replaying it.
///
/// Nothing here is a stored status. A visit's stage, its submissions, how many
/// attempts are left and whether it is closed are all **replayed** from the
/// event list every time they are asked for (trap 4), so there is no running
/// total to drift and no status field to be set by hand.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'events.dart';
import 'otp.dart';

/// A person the firm says they assigned, as the firm typed them in.
///
/// Everything on it is the firm's own assertion. Nothing has been checked
/// against any official record, and the card the customer sees says exactly
/// that - see `disclosures.dart`.
class Technician {
  const Technician({
    required this.id,
    required this.name,
    required this.idNumber,
    required this.photoSha256,
    required this.recordedAt,
    required this.sourceEventId,
  });

  final String id;

  /// As the firm typed it.
  final String name;

  /// The firm's own staff or ID number. Not an official identity number.
  final String idNumber;

  /// sha256 of the photo bytes, or empty when the firm attached none.
  final String photoSha256;

  /// When the firm wrote this down (device clock).
  final DateTime recordedAt;

  /// The event this was replayed from, so the register screen can link back.
  final String sourceEventId;

  bool get hasPhoto => photoSha256.isNotEmpty;

  /// The photo's file name on this device. Named after the bytes, never after
  /// the person, so no identifier ever appears in a file name (trap 9).
  String get photoFile => hasPhoto ? '$photoSha256.jpg' : '';
}

/// The scheduled facts of one visit, as the firm typed them in.
class Visit {
  const Visit({
    required this.id,
    required this.technicianId,
    required this.customerName,
    required this.address,
    required this.purpose,
    required this.statedAt,
    required this.scheduledAt,
    required this.sourceEventId,
  });

  final String id;
  final String technicianId;
  final String customerName;
  final String address;

  /// What the visit is for, free text. May be empty.
  final String purpose;

  /// **Stated** appointment time: what the firm typed in. Not a recorded time.
  final DateTime? statedAt;

  /// **Recorded** time the visit was put in the book (device clock).
  final DateTime scheduledAt;

  final String sourceEventId;
}

/// What the office found when it compared a submitted code with the issued one.
enum AttemptVerdict {
  /// Nobody has compared it yet. A submission starts here and a visit holding
  /// one is never shown as closed.
  notChecked('Not yet checked by the office'),

  matched('Matched the issued code'),

  mismatched('Did NOT match the issued code');

  const AttemptVerdict(this.label);

  final String label;
}

/// One code a technician typed in.
class OtpAttempt {
  const OtpAttempt({
    required this.attempt,
    required this.submittedCode,
    required this.recordedAt,
    required this.verdict,
    required this.sourceEventId,
  });

  /// 1-based: first, second, third.
  final int attempt;

  /// Exactly what was typed in, kept as typed.
  final String submittedCode;

  /// Device clock on the technician's phone when it was submitted.
  final DateTime recordedAt;

  final AttemptVerdict verdict;

  final String sourceEventId;
}

/// How a visit ended. **Only [closedWithCode] is a completed visit** (trap 11).
enum CloseOutcome {
  notClosed('Not closed', 'No code has been submitted and no close recorded.'),

  codeSubmittedNotChecked(
    'Code submitted, NOT yet checked',
    'A technician typed in a code. The office has not yet compared it with '
        'the code it issued, so this visit is not closed.',
  ),

  closedWithCode(
    'Closed with a matched code',
    'A code the office issued for this visit was submitted and the office '
        'confirmed it matched.',
  ),

  codeCheckedMismatch(
    'Code did NOT match',
    'Every code submitted was checked and none of them was the code issued '
        'for this visit. This is not a completed visit.',
  ),

  closedWithoutCode(
    'Closed WITHOUT a code',
    'The technician ended the visit with no code and recorded a reason. '
        'Nobody has checked that reason. This is not a completed visit.',
  );

  const CloseOutcome(this.label, this.meaning);

  /// Short label. Never softened, and never reused between two outcomes.
  final String label;

  /// One sentence of what it actually means, shown beside the label.
  final String meaning;

  /// **The** question this tool exists to answer honestly.
  ///
  /// True for exactly one of the five. A caller that wants "is this job done"
  /// must ask this and nothing else; there is deliberately no truthy grouping
  /// that lumps a mismatch or a reason-only close in with a real close.
  bool get isCompletedWithCode => this == CloseOutcome.closedWithCode;

  /// True where the outcome needs somebody to act: unchecked, mismatched, or
  /// closed with no code. Used to put these at the top of the firm's list
  /// rather than letting them sit quietly (trap 11).
  bool get needsAttention =>
      this == CloseOutcome.codeSubmittedNotChecked ||
      this == CloseOutcome.codeCheckedMismatch ||
      this == CloseOutcome.closedWithoutCode;
}

/// Everything about one visit, replayed from the register.
class VisitState {
  const VisitState({
    required this.visit,
    required this.outcome,
    required this.attempts,
    this.codeIssuedAt,
    this.cardPreparedAt,
    this.cardMarkedSentAt,
    this.assignmentHandedOutAt,
    this.arrivalRecordedAt,
    this.arrivalStatedAt,
    this.closedWithoutCodeAt,
    this.closeReason = '',
  });

  final Visit visit;
  final CloseOutcome outcome;

  /// Every submission, in the order they were made.
  final List<OtpAttempt> attempts;

  /// When a code was issued (device clock), or null if none has been.
  final DateTime? codeIssuedAt;

  final DateTime? cardPreparedAt;

  /// When a person said they had sent the card. The app cannot know this
  /// itself, so it is only ever "marked sent by hand" (trap 1).
  final DateTime? cardMarkedSentAt;

  final DateTime? assignmentHandedOutAt;

  /// Device clock when the arrival was written down.
  final DateTime? arrivalRecordedAt;

  /// The time the technician said they arrived. Kept apart from the recorded
  /// time on purpose (trap 4).
  final DateTime? arrivalStatedAt;

  final DateTime? closedWithoutCodeAt;

  /// The technician's reason for closing with no code. Unchecked.
  final String closeReason;

  bool get codeIssued => codeIssuedAt != null;
  bool get cardPrepared => cardPreparedAt != null;
  bool get cardMarkedSent => cardMarkedSentAt != null;
  bool get assignmentHandedOut => assignmentHandedOutAt != null;
  bool get arrived => arrivalRecordedAt != null;

  /// Submissions still allowed. Never negative.
  int get attemptsLeft {
    final left = maxOtpAttempts - attempts.length;
    return left < 0 ? 0 : left;
  }

  /// Whether the technician's app will take another code.
  ///
  /// Arrival first, attempts left, and nothing already settled. Once this is
  /// false the only way to end the visit is a close with no code and a reason.
  bool get canSubmitCode =>
      arrived &&
      attemptsLeft > 0 &&
      closedWithoutCodeAt == null &&
      !attempts.any((a) => a.verdict == AttemptVerdict.matched);

  /// Submissions the office has not compared yet.
  List<OtpAttempt> get uncheckedAttempts => attempts
      .where((a) => a.verdict == AttemptVerdict.notChecked)
      .toList(growable: false);
}

/// The result of re-walking the chain.
class ChainCheck {
  const ChainCheck.intact(this.eventCount)
    : brokenAtIndex = -1,
      brokenEventId = '',
      detail = '';

  const ChainCheck.broken({
    required this.eventCount,
    required this.brokenAtIndex,
    required this.brokenEventId,
    required this.detail,
  });

  final int eventCount;

  /// -1 when the chain is intact, otherwise the 0-based index of the first
  /// event whose stored hash does not match a recomputation.
  final int brokenAtIndex;

  final String brokenEventId;

  /// What exactly did not line up, for the screen that shows it.
  final String detail;

  bool get intact => brokenAtIndex < 0;

  /// 1-based, for a human reading the register.
  int get brokenAtPosition => brokenAtIndex + 1;
}

/// A register file: an ordered, hash-chained list of events.
///
/// Note what is **not** here: the codes the firm issued. Those live in
/// [CodeVault], which only the office side holds, so a register can be exported,
/// printed or handed to a technician without handing over a code.
class Register {
  const Register({
    this.side = RecordSide.firm,
    this.events = const <VisitEvent>[],
  });

  /// An empty office register.
  static const Register emptyFirm = Register();

  /// Whose file this is. Metadata for the screens and the exports.
  final RecordSide side;

  final List<VisitEvent> events;

  /// The hash of the last event, which the next event chains onto.
  String get headHash => events.isEmpty ? '' : events.last.hash;

  /// Appends [event], sealing it onto the chain. The only way in.
  Register appended(VisitEvent event) => Register(
    side: side,
    events: <VisitEvent>[
      ...events,
      event.sealed(prevHash: headHash),
    ],
  );

  /// Re-walks the chain and names the first event that does not line up.
  ///
  /// Catches an altered field, a dropped event and a reordered pair, because
  /// each changes a hash that every later event is built on.
  ChainCheck verify() {
    var previous = '';
    for (var i = 0; i < events.length; i++) {
      final event = events[i];
      if (event.prevHash != previous) {
        return ChainCheck.broken(
          eventCount: events.length,
          brokenAtIndex: i,
          brokenEventId: event.id,
          detail:
              'this event says it follows ${_short(event.prevHash)} but the '
              'event before it hashes to ${_short(previous)}. An event has '
              'been removed, reordered or altered at or before here.',
        );
      }
      final recomputed = event.hashWith(previous);
      if (recomputed != event.hash) {
        return ChainCheck.broken(
          eventCount: events.length,
          brokenAtIndex: i,
          brokenEventId: event.id,
          detail:
              'this event is stored with hash ${_short(event.hash)} but its '
              'contents hash to ${_short(recomputed)}. Its contents have been '
              'altered since it was written.',
        );
      }
      previous = event.hash;
    }
    return ChainCheck.intact(events.length);
  }

  static String _short(String hash) =>
      hash.isEmpty ? '(nothing)' : '${hash.substring(0, 12)}...';

  // ------------------------------------------------------------ corrections

  /// The event that stands in for [event], following a chain of corrections.
  ///
  /// A correction carries the replacement values and names the event it
  /// supersedes; both stay in the register, and the replay uses the last one.
  VisitEvent _effective(VisitEvent event) {
    var current = event;
    final seen = <String>{event.id};
    for (var hop = 0; hop < events.length; hop++) {
      VisitEvent? next;
      for (final candidate in events) {
        if (candidate.kind == EventKind.correction &&
            candidate.supersedesId == current.id) {
          next = candidate;
        }
      }
      if (next == null || !seen.add(next.id)) return current;
      current = next;
    }
    return current;
  }

  /// Events of [kind], each replaced by its latest correction, oldest first.
  ///
  /// Corrections themselves never show up here under their own kind: they are
  /// reached only through the event they supersede. A correction with a
  /// dangling [VisitEvent.supersedesId] reaches nothing, and is reported by
  /// [danglingCorrections] rather than silently dropped.
  List<VisitEvent> _live(EventKind kind) => events
      .where((e) => e.kind == kind)
      .map((e) => correctableKinds.contains(kind) ? _effective(e) : e)
      .toList(growable: false);

  /// Corrections whose superseded event is not in this register. They are shown
  /// in the register screen: a correction pointing at nothing means a file has
  /// been joined up wrongly, and that must not pass unseen (trap 11).
  List<VisitEvent> danglingCorrections() => events
      .where(
        (e) =>
            e.kind == EventKind.correction &&
            !events.any((other) => other.id == e.supersedesId),
      )
      .toList(growable: false);

  // ------------------------------------------------------------- technicians

  List<Technician> technicians() {
    final out = <Technician>[];
    for (final event in _live(EventKind.technicianRecorded)) {
      out.add(
        Technician(
          id: event.technicianId,
          name: event.personName,
          idNumber: event.idNumber,
          photoSha256: event.photoSha256,
          recordedAt: event.recordedAt,
          sourceEventId: event.id,
        ),
      );
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  Technician? technicianById(String id) {
    for (final t in technicians()) {
      if (t.id == id) return t;
    }
    return null;
  }

  // ------------------------------------------------------------------ visits

  /// Every visit, replayed. Ones needing attention first, then newest first.
  List<VisitState> visits() {
    final out = <VisitState>[];
    for (final event in _live(EventKind.visitScheduled)) {
      final state = _replayVisit(event);
      if (state != null) out.add(state);
    }
    out.sort((a, b) {
      final byAttention = (b.outcome.needsAttention ? 1 : 0).compareTo(
        a.outcome.needsAttention ? 1 : 0,
      );
      if (byAttention != 0) return byAttention;
      return b.visit.scheduledAt.compareTo(a.visit.scheduledAt);
    });
    return out;
  }

  VisitState? visitById(String id) {
    for (final event in _live(EventKind.visitScheduled)) {
      if (event.visitId == id) return _replayVisit(event);
    }
    return null;
  }

  VisitState? _replayVisit(VisitEvent scheduled) {
    if (scheduled.visitId.isEmpty) return null;
    final visit = Visit(
      id: scheduled.visitId,
      technicianId: scheduled.technicianId,
      customerName: scheduled.personName,
      address: scheduled.address,
      purpose: scheduled.note,
      statedAt: scheduled.statedAt,
      scheduledAt: scheduled.recordedAt,
      sourceEventId: scheduled.id,
    );

    DateTime? codeIssuedAt;
    DateTime? cardPreparedAt;
    DateTime? cardMarkedSentAt;
    DateTime? handedOutAt;
    DateTime? arrivalRecordedAt;
    DateTime? arrivalStatedAt;
    DateTime? closedWithoutCodeAt;
    var closeReason = '';
    final submissions = <VisitEvent>[];
    final verdicts = <int, AttemptVerdict>{};

    for (final raw in events) {
      if (raw.visitId != visit.id) continue;
      if (raw.kind == EventKind.correction) continue;
      // A correction stands in for the event it supersedes, in that event's
      // own role - but only for the kinds that may be corrected at all. A
      // submission and an office verdict always replay as written.
      final event = correctableKinds.contains(raw.kind) ? _effective(raw) : raw;
      switch (raw.kind) {
        case EventKind.codeIssued:
          codeIssuedAt = event.recordedAt;
        case EventKind.cardPrepared:
          cardPreparedAt = event.recordedAt;
        case EventKind.cardMarkedSent:
          cardMarkedSentAt = event.recordedAt;
        case EventKind.assignmentHandedOut:
          handedOutAt = event.recordedAt;
        case EventKind.arrivalRecorded:
          arrivalRecordedAt = event.recordedAt;
          arrivalStatedAt = event.statedAt;
        case EventKind.codeSubmitted:
          submissions.add(event);
        case EventKind.closedWithoutCode:
          closedWithoutCodeAt = event.recordedAt;
          closeReason = event.note;
        case EventKind.codeMatched:
          verdicts[event.attempt] = AttemptVerdict.matched;
        case EventKind.codeMismatched:
          verdicts[event.attempt] = AttemptVerdict.mismatched;
        case EventKind.technicianRecorded:
        case EventKind.visitScheduled:
        case EventKind.correction:
          break;
      }
    }

    submissions.sort((a, b) => a.attempt.compareTo(b.attempt));
    final attempts = submissions
        .map(
          (e) => OtpAttempt(
            attempt: e.attempt,
            submittedCode: e.submittedCode,
            recordedAt: e.recordedAt,
            verdict: verdicts[e.attempt] ?? AttemptVerdict.notChecked,
            sourceEventId: e.id,
          ),
        )
        .toList(growable: false);

    return VisitState(
      visit: visit,
      outcome: _outcome(
        attempts: attempts,
        closedWithoutCodeAt: closedWithoutCodeAt,
      ),
      attempts: attempts,
      codeIssuedAt: codeIssuedAt,
      cardPreparedAt: cardPreparedAt,
      cardMarkedSentAt: cardMarkedSentAt,
      assignmentHandedOutAt: handedOutAt,
      arrivalRecordedAt: arrivalRecordedAt,
      arrivalStatedAt: arrivalStatedAt,
      closedWithoutCodeAt: closedWithoutCodeAt,
      closeReason: closeReason,
    );
  }

  /// The one place an outcome is decided. The order is the point.
  ///
  /// A match wins, because that is the only completed visit. Failing that, an
  /// unchecked submission wins over everything else: one of those codes may yet
  /// be the right one, so the visit is pending, never closed and never failed.
  /// Only once every submission has been checked does a close with no code, or
  /// a mismatch, become the outcome.
  static CloseOutcome _outcome({
    required List<OtpAttempt> attempts,
    required DateTime? closedWithoutCodeAt,
  }) {
    if (attempts.any((a) => a.verdict == AttemptVerdict.matched)) {
      return CloseOutcome.closedWithCode;
    }
    if (attempts.any((a) => a.verdict == AttemptVerdict.notChecked)) {
      return CloseOutcome.codeSubmittedNotChecked;
    }
    if (closedWithoutCodeAt != null) return CloseOutcome.closedWithoutCode;
    if (attempts.any((a) => a.verdict == AttemptVerdict.mismatched)) {
      return CloseOutcome.codeCheckedMismatch;
    }
    return CloseOutcome.notClosed;
  }

  // ----------------------------------------------------------------- storage

  Map<String, dynamic> toJson() => <String, dynamic>{
    'format': 'doorstep-register-v1',
    'side': side.code,
    'events': events.map((e) => e.toJson()).toList(),
  };

  /// Reads a register back.
  ///
  /// Throws [FormatException] naming the event that could not be read, rather
  /// than dropping it: a register with a line missing is not a register, and a
  /// partly-read one must never look complete (trap 11).
  static Register fromJson(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('this is not a register file');
    }
    final format = raw['format'];
    if (format != 'doorstep-register-v1') {
      throw FormatException(
        'this file says it is "$format", which this app does not read. '
        'Only doorstep-register-v1 files can be opened here.',
      );
    }
    final rawEvents = raw['events'];
    if (rawEvents is! List) {
      throw const FormatException('the register file has no event list');
    }
    final events = <VisitEvent>[];
    for (var i = 0; i < rawEvents.length; i++) {
      events.add(VisitEvent.fromJson(rawEvents[i], index: i));
    }
    return Register(
      side: RecordSide.fromCode(raw['side'] as String?),
      events: events,
    );
  }
}

/// The codes the office issued, held apart from the register.
///
/// This is the only place an issued code exists, and it exists only on the
/// office's device. It is never put into an event, never put into a handout for
/// a technician, and never written into any export. That separation is the
/// tool's one security property, and `test/otp_secrecy_test.dart` holds it.
///
/// It is **not** encrypted. Anyone who can unlock the office device, or restore
/// its backup, can read every code in it - which the README says plainly.
class CodeVault {
  const CodeVault([this._codes = const <String, String>{}]);

  final Map<String, String> _codes;

  /// The code issued for [visitId], or null when none was.
  String? codeFor(String visitId) => _codes[visitId];

  bool has(String visitId) => _codes.containsKey(visitId);

  int get length => _codes.length;

  /// Stores [code] for [visitId]. Re-issuing replaces the old code, and the
  /// register records the re-issue as its own event.
  CodeVault withCode(String visitId, String code) {
    if (!isWellFormedOtp(code)) {
      throw ArgumentError.value(code, 'code', 'must be $otpLength digits');
    }
    return CodeVault(<String, String>{..._codes, visitId: code});
  }

  Map<String, dynamic> toJson() => <String, dynamic>{..._codes};

  static CodeVault fromJson(Object? raw) {
    if (raw is! Map) return const CodeVault();
    final out = <String, String>{};
    raw.forEach((key, value) {
      if (key is String && value is String && isWellFormedOtp(value)) {
        out[key] = value;
      }
    });
    return CodeVault(out);
  }
}
