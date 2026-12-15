/// One event in the register, and the canonical form it hashes under.
///
/// The register is append-only (trap 4): there is no edit and no delete, and
/// the stage a visit has reached is **replayed** from these events rather than
/// stored as a mutable status field. A mistake is fixed by appending a
/// [EventKind.correction] that names the event it supersedes; both stay
/// visible.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'hash_chain.dart';

/// Which side of the job wrote the event.
///
/// Stored because the firm's register and a technician's register are different
/// files on different devices, and a close report merged back into the firm's
/// register must keep saying where each line came from.
enum RecordSide {
  firm('firm', 'Office'),
  technician('technician', 'Technician');

  const RecordSide(this.code, this.label);

  final String code;
  final String label;

  static RecordSide fromCode(String? code) =>
      code == 'technician' ? RecordSide.technician : RecordSide.firm;
}

/// What an event records.
enum EventKind {
  /// The firm wrote down a technician: name, ID number, photo.
  technicianRecorded('technician-recorded', 'Technician recorded'),

  /// A visit was put in the book for a customer.
  visitScheduled('visit-scheduled', 'Visit scheduled'),

  /// A code was issued for the visit. The code itself is never in the event.
  codeIssued('code-issued', 'Code issued to customer'),

  /// The customer's card was written out, ready for the firm to send.
  cardPrepared('card-prepared', 'Card prepared'),

  /// A person said they had sent the card. The app cannot know this itself.
  cardMarkedSent('card-marked-sent', 'Card marked sent by hand'),

  /// The handout for the technician was produced.
  assignmentHandedOut('assignment-handed-out', 'Assignment handed out'),

  /// The technician said they had arrived.
  arrivalRecorded('arrival-recorded', 'Arrival recorded'),

  /// The technician typed in a code the customer read out.
  codeSubmitted('code-submitted', 'Code submitted by technician'),

  /// The technician ended the visit with no code, with a reason.
  closedWithoutCode('closed-without-code', 'Closed WITHOUT a code'),

  /// The office compared a submitted code with the issued one: it matched.
  codeMatched('code-matched', 'Code checked: matched'),

  /// The office compared a submitted code with the issued one: it did not.
  codeMismatched('code-mismatched', 'Code checked: DID NOT match'),

  /// Supersedes an earlier event. The earlier event stays in the register.
  correction('correction', 'Correction');

  const EventKind(this.code, this.label);

  final String code;
  final String label;

  /// Reads a stored code back, or null for one this build does not know.
  ///
  /// Null rather than a default: an unknown event kind is a file from a newer
  /// build or a damaged one, and the register says so loudly instead of
  /// quietly treating it as something else (trap 11).
  static EventKind? fromCode(String? code) {
    for (final k in EventKind.values) {
      if (k.code == code) return k;
    }
    return null;
  }
}

/// The only events a correction may supersede.
///
/// Everything else - a code submission, an office verdict, an issue, a card
/// marked sent - stands as written. A submission in particular must be
/// untouchable: a correction that could change the digits or the attempt number
/// would let whoever holds the phone retry for ever, and the attempt limit is
/// the only thing standing between a stranger and a one-in-a-million guess.
const Set<EventKind> correctableKinds = <EventKind>{
  EventKind.technicianRecorded,
  EventKind.visitScheduled,
  EventKind.arrivalRecorded,
  EventKind.closedWithoutCode,
};

/// One line in the register.
///
/// The field list below is the **canonical form** of `doorstep-entry-v1` and its
/// order is frozen. A later version adds a field by adding a new version tag in
/// `hash_chain.dart`, leaving events already written hashing as v1 (trap 13).
class VisitEvent {
  /// Throws [ArgumentError] when the event would carry an issued code, or when
  /// an attempt number and a submitted code disagree.
  ///
  /// The first of those is the tool's whole security property, so it is checked
  /// in the constructor rather than trusted to the callers: there is no way to
  /// build an event that carries the code the firm issued.
  VisitEvent({
    required this.id,
    required this.kind,
    required this.side,
    required this.recordedAt,
    this.version = currentChainVersion,
    this.visitId = '',
    this.technicianId = '',
    this.statedAt,
    this.personName = '',
    this.idNumber = '',
    this.address = '',
    this.note = '',
    this.submittedCode = '',
    this.attempt = 0,
    this.photoSha256 = '',
    this.supersedesId = '',
    this.prevHash = '',
    String? hash,
  }) : hash = hash ?? '' {
    if (id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (kind == EventKind.codeIssued && submittedCode.isNotEmpty) {
      throw ArgumentError.value(
        submittedCode,
        'submittedCode',
        'an issued code must never be written into the register: it is held '
            'apart from the chain so the register can be exported and read by '
            'anyone without handing over the code',
      );
    }
    if (kind == EventKind.codeSubmitted) {
      if (submittedCode.isEmpty) {
        throw ArgumentError.value(
          submittedCode,
          'submittedCode',
          'a submission must record what was typed in',
        );
      }
      if (attempt < 1) {
        throw ArgumentError.value(
          attempt,
          'attempt',
          'a submission must record which attempt it was',
        );
      }
    }
    if (kind == EventKind.correction) {
      if (supersedesId.isEmpty) {
        throw ArgumentError.value(
          supersedesId,
          'supersedesId',
          'a correction must name the event it supersedes',
        );
      }
      // A correction may never carry code material. Without this, a technician
      // could append a correction that rewrites a wrong attempt into another
      // guess and walk straight past the attempt limit.
      if (submittedCode.isNotEmpty || attempt != 0) {
        throw ArgumentError.value(
          submittedCode,
          'submittedCode',
          'a correction cannot change what was typed in or which attempt it '
              'was: that would turn the attempt limit into a formality. Only '
              '${correctableKinds.map((k) => k.code).join(', ')} can be '
              'corrected.',
        );
      }
    }
  }

  final String id;

  /// The canonical form this event was hashed under. See `hash_chain.dart`.
  final String version;

  final EventKind kind;
  final RecordSide side;

  /// **This device's clock when the event was written.** Never a time anyone
  /// typed in. Kept apart from [statedAt] on purpose (trap 4).
  final DateTime recordedAt;

  /// **What somebody typed in as when the thing happened**, or null. The
  /// arrival time and the visit window live here, and the app always labels
  /// them as stated rather than recorded.
  final DateTime? statedAt;

  /// The visit this is about. Empty for [EventKind.technicianRecorded].
  final String visitId;

  /// The technician this is about, where there is one.
  final String technicianId;

  /// A person's name as the firm typed it: the technician on a
  /// [EventKind.technicianRecorded], the customer on a
  /// [EventKind.visitScheduled]. Never normalised or transliterated.
  final String personName;

  /// The firm's own ID or employee number for a technician. It is the firm's
  /// number, not an official one, and the card says so.
  final String idNumber;

  /// The visit address, as the firm typed it.
  final String address;

  /// Free text: what the visit is for, the reason a close had no code, or why
  /// a correction was needed.
  final String note;

  /// **Only ever a code a technician typed in**, never a code the firm issued.
  /// Enforced in the constructor.
  final String submittedCode;

  /// Which submission this was, 1-based. Zero when the event is not one.
  final int attempt;

  /// sha256 of the photo bytes this event records, binding the image to the
  /// chain so it cannot be swapped afterwards without the chain breaking.
  final String photoSha256;

  /// The event this one supersedes, for a correction.
  final String supersedesId;

  /// The hash of the event before this one in the register. Empty for the
  /// first.
  final String prevHash;

  /// This event's own hash over [canonicalFields]. Empty only on an event that
  /// has not been appended to a register yet.
  final String hash;

  /// The frozen field order of `doorstep-entry-v1`. Do not reorder; add a new
  /// version tag instead.
  List<String> get canonicalFields => <String>[
    id,
    kind.code,
    side.code,
    recordedAt.toUtc().toIso8601String(),
    statedAt?.toUtc().toIso8601String() ?? '',
    visitId,
    technicianId,
    personName,
    idNumber,
    address,
    note,
    submittedCode,
    attempt.toString(),
    photoSha256,
    supersedesId,
  ];

  /// This event's hash given the hash before it.
  String hashWith(String previousHash) => chainHash(
    version: version,
    prevHash: previousHash,
    fields: canonicalFields,
  );

  /// A copy carrying its place in the chain. Used only when appending.
  VisitEvent sealed({required String prevHash}) =>
      _copy(prevHash: prevHash, hash: hashWith(prevHash));

  VisitEvent _copy({required String prevHash, required String hash}) =>
      VisitEvent(
        id: id,
        kind: kind,
        side: side,
        recordedAt: recordedAt,
        version: version,
        visitId: visitId,
        technicianId: technicianId,
        statedAt: statedAt,
        personName: personName,
        idNumber: idNumber,
        address: address,
        note: note,
        submittedCode: submittedCode,
        attempt: attempt,
        photoSha256: photoSha256,
        supersedesId: supersedesId,
        prevHash: prevHash,
        hash: hash,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'v': version,
    'kind': kind.code,
    'side': side.code,
    'recordedAt': recordedAt.toUtc().toIso8601String(),
    if (statedAt != null) 'statedAt': statedAt!.toUtc().toIso8601String(),
    if (visitId.isNotEmpty) 'visitId': visitId,
    if (technicianId.isNotEmpty) 'technicianId': technicianId,
    if (personName.isNotEmpty) 'personName': personName,
    if (idNumber.isNotEmpty) 'idNumber': idNumber,
    if (address.isNotEmpty) 'address': address,
    if (note.isNotEmpty) 'note': note,
    if (submittedCode.isNotEmpty) 'submittedCode': submittedCode,
    if (attempt != 0) 'attempt': attempt,
    if (photoSha256.isNotEmpty) 'photoSha256': photoSha256,
    if (supersedesId.isNotEmpty) 'supersedesId': supersedesId,
    'prevHash': prevHash,
    'hash': hash,
  };

  /// Reads an event back, or throws [FormatException] naming what is wrong.
  ///
  /// It throws rather than returning null and letting the caller drop the line:
  /// a register with a line silently missing would verify as a broken chain
  /// with no explanation, and a half-read register must never read as a
  /// complete one (trap 11).
  static VisitEvent fromJson(Object? raw, {required int index}) {
    if (raw is! Map) {
      throw FormatException('event $index is not a record');
    }
    final id = raw['id'];
    if (id is! String || id.isEmpty) {
      throw FormatException('event $index has no id');
    }
    final kind = EventKind.fromCode(raw['kind'] as String?);
    if (kind == null) {
      throw FormatException(
        'event $index has an event kind this app does not know '
        '("${raw['kind']}"). It was probably written by a newer version; '
        'update the app rather than trusting what you see.',
      );
    }
    final version = raw['v'];
    if (version is! String || !knownChainVersions.contains(version)) {
      throw FormatException(
        'event $index was hashed under a canonical form this app does not '
        'know ("${raw['v']}"); update the app rather than trusting the chain.',
      );
    }
    final recordedAt = DateTime.tryParse(
      raw['recordedAt'] is String ? raw['recordedAt'] as String : '',
    );
    if (recordedAt == null) {
      throw FormatException('event $index has no usable recorded time');
    }
    final statedRaw = raw['statedAt'];
    final attempt = raw['attempt'];
    return VisitEvent(
      id: id,
      version: version,
      kind: kind,
      side: RecordSide.fromCode(raw['side'] as String?),
      recordedAt: recordedAt,
      statedAt: statedRaw is String ? DateTime.tryParse(statedRaw) : null,
      visitId: _text(raw['visitId']),
      technicianId: _text(raw['technicianId']),
      personName: _text(raw['personName']),
      idNumber: _text(raw['idNumber']),
      address: _text(raw['address']),
      note: _text(raw['note']),
      submittedCode: _text(raw['submittedCode']),
      attempt: attempt is int ? attempt : 0,
      photoSha256: _text(raw['photoSha256']),
      supersedesId: _text(raw['supersedesId']),
      prevHash: _text(raw['prevHash']),
      hash: _text(raw['hash']),
    );
  }

  static String _text(Object? v) => v is String ? v : '';
}
