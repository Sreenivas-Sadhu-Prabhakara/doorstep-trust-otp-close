/// The one register this device holds, and every way to add to it.
///
/// ## One device, one side
///
/// A device is either the **office** or a **technician**, chosen on first run
/// and stored. That is not a cosmetic switch: in technician mode this store
/// holds no [CodeVault] at all and never writes one, so there is nothing on the
/// device for a code to be read out of. Changing the role erases everything
/// held here, because a technician's phone must not inherit the office's codes.
///
/// All the rules live in `lib/domain/`. This class only decides *when* to
/// append and where new ids come from.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/assignment.dart';
import '../domain/events.dart';
import '../domain/hash_chain.dart';
import '../domain/otp.dart';
import '../domain/register.dart';
import 'visit_file.dart';

/// Which side of the job this device is.
enum DeviceRole {
  /// Not chosen yet. The app asks before anything can be recorded.
  unchosen('unchosen', 'Not chosen yet'),

  /// The service firm's own phone or tablet. Issues codes, keeps the register.
  office('office', 'Office'),

  /// A technician's phone. Holds assignments and submits codes, nothing else.
  technician('technician', 'Technician');

  const DeviceRole(this.code, this.label);

  final String code;
  final String label;

  static DeviceRole fromCode(String? code) {
    for (final r in DeviceRole.values) {
      if (r.code == code) return r;
    }
    return DeviceRole.unchosen;
  }

  RecordSide get side =>
      this == DeviceRole.technician ? RecordSide.technician : RecordSide.firm;
}

/// What came of submitting a code. Never says whether it was right.
class SubmitResult {
  const SubmitResult.recorded({
    required this.attempt,
    required this.attemptsLeft,
  }) : refusal = '';

  const SubmitResult.refused(this.refusal) : attempt = 0, attemptsLeft = 0;

  /// Which attempt this was, 1-based. Zero when refused.
  final int attempt;

  final int attemptsLeft;

  /// Why nothing was recorded. Empty when it was.
  final String refusal;

  bool get ok => refusal.isEmpty;
}

/// What came of importing a close report at the office.
class ImportResult {
  const ImportResult.done({required this.summary, required this.outcome})
    : problem = '';

  const ImportResult.failed(this.problem) : summary = '', outcome = null;

  /// Loud, exact, and the only thing shown when an import fails (trap 11).
  final String problem;

  /// What was recorded, in plain words.
  final String summary;

  /// Where the visit stands now that the report is in.
  final CloseOutcome? outcome;

  bool get ok => problem.isEmpty;
}

/// Holds this device's register and writes every change straight to it.
class DoorstepStore extends ChangeNotifier {
  DoorstepStore(this._file);

  /// A store with no device folder, for tests and for the web build.
  DoorstepStore.inMemory() : _file = null;

  final VisitFile? _file;

  DeviceRole _role = DeviceRole.unchosen;
  DeviceRole get role => _role;

  Register _register = Register.emptyFirm;
  Register get register => _register;

  CodeVault _vault = const CodeVault();

  /// The codes this office issued. Always empty on a technician device, and
  /// there is no code path that fills it there.
  CodeVault get vault =>
      _role == DeviceRole.office ? _vault : const CodeVault();

  String _firmName = '';
  String get firmName => _firmName;

  /// Set when the stored file could not be read. While this is non-empty the
  /// store refuses to append: writing onto a register that failed to load would
  /// quietly throw away whatever was in it.
  String _loadProblem = '';
  String get loadProblem => _loadProblem;

  bool get readOnly => _loadProblem.isNotEmpty;

  /// Set when the last write did not land, so the UI can say so instead of
  /// pretending a visit was recorded.
  String _saveProblem = '';
  String get saveProblem => _saveProblem;

  bool get storageAvailable => _file?.available ?? false;

  String get storageProblem =>
      _file?.problem ??
      'This copy of the app is keeping nothing: the register is in memory only '
          'and disappears when the app closes.';

  String get storageLocation => _file?.location ?? 'memory only';

  int _sequence = 0;

  /// Ids only have to be unique inside one device's register, so the clock plus
  /// a counter is enough and keeps the app free of another dependency.
  String _newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  // ------------------------------------------------------------------ load

  Future<void> load() async {
    final raw = await _file?.read();
    if (raw == null || raw.trim().isEmpty) {
      notifyListeners();
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('the stored file is not a record');
      }
      _role = DeviceRole.fromCode(decoded['role'] as String?);
      _firmName = decoded['firmName'] is String
          ? decoded['firmName'] as String
          : '';
      _register = Register.fromJson(decoded['register']);
      _vault = _role == DeviceRole.office
          ? CodeVault.fromJson(decoded['codes'])
          : const CodeVault();
      _loadProblem = '';
    } on FormatException catch (e) {
      _register = Register.emptyFirm;
      _vault = const CodeVault();
      _loadProblem =
          'The register stored on this device could not be read: ${e.message} '
          'Nothing has been loaded and nothing new can be recorded until this '
          'is sorted out, because writing now would throw away whatever is '
          'still in the file.';
    } on Object catch (e) {
      _register = Register.emptyFirm;
      _vault = const CodeVault();
      _loadProblem =
          'The register stored on this device could not be read ($e). Nothing '
          'has been loaded and nothing new can be recorded.';
    }
    notifyListeners();
  }

  Map<String, dynamic> _toJson() => <String, dynamic>{
    'format': 'doorstep-device-v1',
    'role': _role.code,
    if (_firmName.isNotEmpty) 'firmName': _firmName,
    'register': _register.toJson(),
    // A technician device never stores a codes map - not even an empty one.
    if (_role == DeviceRole.office) 'codes': _vault.toJson(),
  };

  Future<void> _save() async {
    final ok = await _file?.write(jsonEncode(_toJson())) ?? false;
    final problem = ok
        ? ''
        : 'This device would not store the last change, so it exists only on '
              'this screen. Do not rely on it.';
    if (problem != _saveProblem) {
      _saveProblem = problem;
    }
    notifyListeners();
  }

  /// Appends one event and saves. The only way into the register.
  Future<VisitEvent?> _append(VisitEvent event) async {
    if (readOnly) return null;
    final next = _register.appended(event);
    _register = next;
    await _save();
    return next.events.last;
  }

  // ------------------------------------------------------------------ setup

  /// Sets the role. Changing an already-chosen role erases everything held
  /// here, including any codes, because the two sides must never share a
  /// device's data.
  Future<void> chooseRole(DeviceRole role) async {
    if (role == DeviceRole.unchosen || role == _role) return;
    final changing = _role != DeviceRole.unchosen;
    if (changing) {
      await _file?.wipe();
      _register = Register(side: role.side);
      _vault = const CodeVault();
      _loadProblem = '';
    } else {
      _register = Register(side: role.side, events: _register.events);
    }
    _role = role;
    await _save();
  }

  Future<void> setFirmName(String name) async {
    _firmName = name.trim();
    await _save();
  }

  // ----------------------------------------------------------- office side

  /// Writes down a technician. [photoBytes] is optional; a technician with no
  /// photo is recorded as such and the card says so.
  Future<Technician?> recordTechnician({
    required String name,
    required String idNumber,
    List<int>? photoBytes,
  }) async {
    if (_role != DeviceRole.office) return null;
    if (name.trim().isEmpty) return null;
    var photoHash = '';
    if (photoBytes != null && photoBytes.isNotEmpty) {
      photoHash = sha256OfBytes(photoBytes);
      final saved = await _file?.savePhoto('$photoHash.jpg', photoBytes);
      if (saved == null) photoHash = '';
    }
    final id = _newId('t');
    final event = await _append(
      VisitEvent(
        id: _newId('e'),
        kind: EventKind.technicianRecorded,
        side: RecordSide.firm,
        recordedAt: DateTime.now(),
        technicianId: id,
        personName: name.trim(),
        idNumber: idNumber.trim(),
        photoSha256: photoHash,
      ),
    );
    if (event == null) return null;
    return _register.technicianById(id);
  }

  /// Replaces a technician's details with a correction. The original stays.
  Future<void> correctTechnician({
    required Technician technician,
    required String name,
    required String idNumber,
    required String reason,
    List<int>? photoBytes,
  }) async {
    if (_role != DeviceRole.office) return;
    var photoHash = technician.photoSha256;
    if (photoBytes != null && photoBytes.isNotEmpty) {
      photoHash = sha256OfBytes(photoBytes);
      final saved = await _file?.savePhoto('$photoHash.jpg', photoBytes);
      if (saved == null) photoHash = technician.photoSha256;
    }
    await _append(
      VisitEvent(
        id: _newId('e'),
        kind: EventKind.correction,
        side: RecordSide.firm,
        recordedAt: DateTime.now(),
        technicianId: technician.id,
        personName: name.trim(),
        idNumber: idNumber.trim(),
        photoSha256: photoHash,
        note: reason.trim(),
        supersedesId: technician.sourceEventId,
      ),
    );
  }

  /// Puts a visit in the book. Returns the new visit id, or null.
  Future<String?> scheduleVisit({
    required String technicianId,
    required String customerName,
    required String address,
    required String purpose,
    required DateTime? statedAt,
  }) async {
    if (_role != DeviceRole.office) return null;
    if (customerName.trim().isEmpty || address.trim().isEmpty) return null;
    final id = _newId('v');
    final event = await _append(
      VisitEvent(
        id: _newId('e'),
        kind: EventKind.visitScheduled,
        side: RecordSide.firm,
        recordedAt: DateTime.now(),
        visitId: id,
        technicianId: technicianId,
        personName: customerName.trim(),
        address: address.trim(),
        note: purpose.trim(),
        statedAt: statedAt,
      ),
    );
    return event == null ? null : id;
  }

  /// Issues a fresh code for [visitId] and returns it.
  ///
  /// The code goes into the vault, never into the register: the register
  /// records only that a code was issued and when. Issuing again replaces the
  /// code and records a second issue, so a re-issue is visible.
  Future<String?> issueCode(String visitId) async {
    if (_role != DeviceRole.office) return null;
    if (_register.visitById(visitId) == null) return null;
    final code = generateOtp();
    _vault = _vault.withCode(visitId, code);
    final event = await _append(
      VisitEvent(
        id: _newId('e'),
        kind: EventKind.codeIssued,
        side: RecordSide.firm,
        recordedAt: DateTime.now(),
        visitId: visitId,
        note: 'a $otpLength-digit code was issued to the customer',
      ),
    );
    if (event == null) return null;
    return code;
  }

  Future<void> markCardPrepared(String visitId) => _appendForVisit(
    visitId,
    EventKind.cardPrepared,
    note: 'card written out, not sent by the app',
  );

  /// Records that a **person** said they had sent the card. The app cannot know
  /// this and never claims it (trap 1).
  Future<void> markCardSent(String visitId, String how) => _appendForVisit(
    visitId,
    EventKind.cardMarkedSent,
    note:
        'marked sent by hand via ${how.trim().isEmpty ? 'an unnamed channel' : how.trim()}',
  );

  Future<void> markAssignmentHandedOut(String visitId) => _appendForVisit(
    visitId,
    EventKind.assignmentHandedOut,
    note: 'handout produced, carrying no code',
  );

  Future<void> _appendForVisit(
    String visitId,
    EventKind kind, {
    String note = '',
  }) async {
    if (_role != DeviceRole.office) return;
    if (_register.visitById(visitId) == null) return;
    await _append(
      VisitEvent(
        id: _newId('e'),
        kind: kind,
        side: RecordSide.firm,
        recordedAt: DateTime.now(),
        visitId: visitId,
        note: note,
      ),
    );
  }

  /// Takes a close report back in, records what it says, and compares each
  /// submitted code against the one this office issued.
  ///
  /// This is the only place a code is ever compared. It is never done on the
  /// technician's device, because a device that can answer "wrong, try again"
  /// has to hold something to check against.
  Future<ImportResult> importCloseReport(String text) async {
    if (_role != DeviceRole.office) {
      return const ImportResult.failed(
        'Only the office device checks a close report.',
      );
    }
    if (readOnly) {
      return ImportResult.failed(_loadProblem);
    }
    CloseReport report;
    try {
      report = CloseReport.decode(text);
    } on FormatException catch (e) {
      return ImportResult.failed(e.message);
    }
    final state = _register.visitById(report.visitId);
    if (state == null) {
      return ImportResult.failed(
        'This office has no visit numbered "${report.visitId}". Nothing has '
        'been imported. Check that the report came from this office.',
      );
    }
    final issued = _vault.codeFor(report.visitId);
    final alreadyIn = state.attempts.map((a) => a.attempt).toSet();

    var copied = 0;
    var skipped = 0;
    for (final event in report.events) {
      if (event.kind == EventKind.codeSubmitted &&
          alreadyIn.contains(event.attempt)) {
        skipped++;
        continue;
      }
      await _append(
        VisitEvent(
          id: event.id,
          kind: event.kind,
          side: RecordSide.technician,
          recordedAt: event.recordedAt,
          version: event.version,
          visitId: event.visitId,
          technicianId: event.technicianId,
          statedAt: event.statedAt,
          personName: event.personName,
          idNumber: event.idNumber,
          address: event.address,
          note: event.note,
          submittedCode: event.submittedCode,
          attempt: event.attempt,
          photoSha256: event.photoSha256,
          supersedesId: event.supersedesId,
        ),
      );
      copied++;
    }

    // Now judge every submission this office has not judged yet.
    var matched = 0;
    var mismatched = 0;
    final fresh = _register.visitById(report.visitId);
    for (final attempt in fresh?.uncheckedAttempts ?? const <OtpAttempt>[]) {
      if (issued == null) break;
      final hit = otpMatches(issued, attempt.submittedCode);
      await _append(
        VisitEvent(
          id: _newId('e'),
          kind: hit ? EventKind.codeMatched : EventKind.codeMismatched,
          side: RecordSide.firm,
          recordedAt: DateTime.now(),
          visitId: report.visitId,
          attempt: attempt.attempt,
          note: hit
              ? 'attempt ${attempt.attempt} matched the code issued for this visit'
              : 'attempt ${attempt.attempt} did NOT match the code issued for this visit',
        ),
      );
      if (hit) {
        matched++;
      } else {
        mismatched++;
      }
    }

    final after = _register.visitById(report.visitId);
    final summary = StringBuffer()
      ..write('$copied event(s) recorded')
      ..write(skipped > 0 ? ', $skipped already here and left alone' : '')
      ..write('. ');
    if (issued == null) {
      summary.write(
        'No code was ever issued for this visit, so nothing could be checked. '
        'Any submission stays unchecked, and the visit is NOT closed.',
      );
    } else {
      summary.write('$matched matched, $mismatched did not match.');
    }
    summary
      ..write(' Chain: ')
      ..write(
        report.technicianChainHead.isEmpty
            ? 'the report carried no chain head.'
            : 'the technician register head was '
                  '${report.technicianChainHead.substring(0, report.technicianChainHead.length < 12 ? report.technicianChainHead.length : 12)}...',
      );

    return ImportResult.done(
      summary: summary.toString(),
      outcome: after?.outcome ?? CloseOutcome.notClosed,
    );
  }

  // ------------------------------------------------------- technician side

  /// Reads an assignment handout in and puts the visit in this phone's book.
  ///
  /// Throws [FormatException] with an exact message when the text is not a
  /// handout. It is not swallowed: a technician who pastes the wrong thing must
  /// be told, not left with an empty list that looks like a quiet day (trap 11).
  Future<String> importAssignment(String text) async {
    if (_role != DeviceRole.technician) {
      throw const FormatException(
        'Only a technician device takes assignments in.',
      );
    }
    if (readOnly) throw FormatException(_loadProblem);
    final assignment = Assignment.decode(text);
    if (_register.visitById(assignment.visitId) != null) {
      throw FormatException(
        'Visit "${assignment.visitId}" is already on this phone. Nothing has '
        'been imported again, so no record has been duplicated.',
      );
    }
    if (assignment.technicianId.isNotEmpty &&
        _register.technicianById(assignment.technicianId) == null) {
      await _append(
        VisitEvent(
          id: _newId('e'),
          kind: EventKind.technicianRecorded,
          side: RecordSide.technician,
          recordedAt: DateTime.now(),
          technicianId: assignment.technicianId,
          personName: assignment.technicianName,
          idNumber: assignment.technicianIdNumber,
          note: 'copied from the assignment handout',
        ),
      );
    }
    await _append(
      VisitEvent(
        id: _newId('e'),
        kind: EventKind.visitScheduled,
        side: RecordSide.technician,
        recordedAt: DateTime.now(),
        visitId: assignment.visitId,
        technicianId: assignment.technicianId,
        personName: assignment.customerName,
        address: assignment.address,
        note: assignment.purpose,
        statedAt: assignment.statedAt,
      ),
    );
    return assignment.visitId;
  }

  /// Records that the technician says they have arrived.
  ///
  /// [statedAt] is what they typed; the device clock is recorded separately and
  /// the two are always shown apart (trap 4).
  Future<void> recordArrival(String visitId, {DateTime? statedAt}) async {
    if (_role != DeviceRole.technician) return;
    final state = _register.visitById(visitId);
    if (state == null || state.arrived) return;
    await _append(
      VisitEvent(
        id: _newId('e'),
        kind: EventKind.arrivalRecorded,
        side: RecordSide.technician,
        recordedAt: DateTime.now(),
        visitId: visitId,
        statedAt: statedAt,
        note: 'technician recorded their own arrival',
      ),
    );
  }

  /// Records a code the customer read out. **Never says whether it is right.**
  ///
  /// There is nothing on this device to check it against, by design. The
  /// attempt is recorded, the count goes up, and the office compares it later.
  Future<SubmitResult> submitCode(String visitId, String raw) async {
    if (_role != DeviceRole.technician) {
      return const SubmitResult.refused(
        'Only a technician device submits a code.',
      );
    }
    if (readOnly) return SubmitResult.refused(_loadProblem);
    final state = _register.visitById(visitId);
    if (state == null) {
      return const SubmitResult.refused('That visit is not on this phone.');
    }
    if (!state.arrived) {
      return const SubmitResult.refused(
        'Record your arrival first, so the register shows the order things '
        'happened in.',
      );
    }
    if (state.closedWithoutCodeAt != null) {
      return const SubmitResult.refused(
        'This visit was already closed without a code. That close stays in the '
        'register; a code cannot be added to it afterwards.',
      );
    }
    if (state.attemptsLeft <= 0) {
      return SubmitResult.refused(
        'All $maxOtpAttempts attempts for this visit have been used. Close the '
        'visit without a code and write down what happened; the office will '
        'take it from there.',
      );
    }
    final code = normaliseOtpInput(raw);
    if (!isWellFormedOtp(code)) {
      return SubmitResult.refused(
        'A visit code is exactly $otpLength digits. Nothing has been recorded, '
        'and this did not use up an attempt.',
      );
    }
    final attempt = state.attempts.length + 1;
    final event = await _append(
      VisitEvent(
        id: _newId('e'),
        kind: EventKind.codeSubmitted,
        side: RecordSide.technician,
        recordedAt: DateTime.now(),
        visitId: visitId,
        submittedCode: code,
        attempt: attempt,
        note: 'typed in from what the customer read out',
      ),
    );
    if (event == null) {
      return const SubmitResult.refused(
        'The attempt could not be written down, so it has not been recorded.',
      );
    }
    final after = _register.visitById(visitId);
    return SubmitResult.recorded(
      attempt: attempt,
      attemptsLeft: after?.attemptsLeft ?? 0,
    );
  }

  /// Ends a visit with no code and a reason. Not a completed visit (trap 11).
  Future<String?> closeWithoutCode(String visitId, String reason) async {
    if (_role != DeviceRole.technician) return 'Only a technician can do this.';
    if (readOnly) return _loadProblem;
    final state = _register.visitById(visitId);
    if (state == null) return 'That visit is not on this phone.';
    if (state.closedWithoutCodeAt != null) {
      return 'This visit is already closed without a code.';
    }
    if (reason.trim().length < 5) {
      return 'Write down what happened. A close with no code is only worth '
          'anything with a reason beside it.';
    }
    await _append(
      VisitEvent(
        id: _newId('e'),
        kind: EventKind.closedWithoutCode,
        side: RecordSide.technician,
        recordedAt: DateTime.now(),
        visitId: visitId,
        note: reason.trim(),
      ),
    );
    return null;
  }

  // ----------------------------------------------------------------- both

  /// Appends a correction naming the event it supersedes.
  ///
  /// Returns a problem when the event may not be corrected. A code submission
  /// and an office verdict are never correctable - see [correctableKinds].
  Future<String?> appendCorrection({
    required VisitEvent original,
    required String reason,
    String note = '',
  }) async {
    if (readOnly) return _loadProblem;
    if (reason.trim().isEmpty) {
      return 'A correction needs a reason beside it.';
    }
    if (!correctableKinds.contains(original.kind)) {
      return 'A "${original.kind.label}" event cannot be corrected. It stands '
          'as it was written. Record what happened as a new event instead.';
    }
    await _append(
      VisitEvent(
        id: _newId('e'),
        kind: EventKind.correction,
        side: _role.side,
        recordedAt: DateTime.now(),
        visitId: original.visitId,
        technicianId: original.technicianId,
        statedAt: original.statedAt,
        personName: original.personName,
        idNumber: original.idNumber,
        address: original.address,
        note: note.trim().isEmpty ? reason.trim() : note.trim(),
        photoSha256: original.photoSha256,
        supersedesId: original.id,
      ),
    );
    return null;
  }

  /// Full path of a technician's photo on this device, or null.
  String? photoPath(Technician technician) =>
      technician.hasPhoto ? _file?.photoPath(technician.photoFile) : null;

  /// Erases everything this app holds here. There is no copy anywhere else.
  Future<void> wipeEverything() async {
    await _file?.wipe();
    _register = Register(side: _role.side);
    _vault = const CodeVault();
    _loadProblem = '';
    _saveProblem = '';
    notifyListeners();
  }
}
