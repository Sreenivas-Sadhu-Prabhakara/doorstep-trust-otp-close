/// Every form in the app: the bottom sheets that take something in.
///
/// They are kept together because they share one rule - nothing reaches the
/// register until the button is pressed, and a refusal is shown in full rather
/// than reduced to a red outline.
library;

import 'package:flutter/material.dart';

import '../data/doorstep_store.dart';
import '../data/share_out.dart';
import '../domain/assignment.dart';
import '../domain/dates.dart';
import '../domain/disclosures.dart';
import '../domain/otp.dart';
import '../domain/register.dart';
import 'app_scope.dart';
import 'widgets.dart';

Future<T?> _sheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: builder,
    );

class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------- technician

/// Add a technician, or correct one. A correction never overwrites: it is a
/// new event naming the one it supersedes, and both stay in the register.
Future<void> openTechnicianSheet(
  BuildContext context, {
  Technician? technician,
}) => _sheet<void>(context, (_) => _TechnicianSheet(technician: technician));

class _TechnicianSheet extends StatefulWidget {
  const _TechnicianSheet({this.technician});

  final Technician? technician;

  @override
  State<_TechnicianSheet> createState() => _TechnicianSheetState();
}

class _TechnicianSheetState extends State<_TechnicianSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.technician?.name ?? '',
  );
  late final TextEditingController _idNumber = TextEditingController(
    text: widget.technician?.idNumber ?? '',
  );
  final TextEditingController _reason = TextEditingController();
  List<int>? _photo;
  String _photoProblem = '';
  bool _busy = false;

  bool get _correcting => widget.technician != null;

  @override
  void dispose() {
    _name.dispose();
    _idNumber.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _takePhoto({required bool fromCamera}) async {
    final shot = await CameraScope.of(context).pick(fromCamera: fromCamera);
    if (!mounted) return;
    setState(() {
      _photoProblem = shot.problem;
      if (shot.hasPhoto) _photo = shot.bytes;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final canSave =
        _name.text.trim().isNotEmpty &&
        (!_correcting || _reason.text.trim().isNotEmpty) &&
        !_busy;
    return _SheetBody(
      title: _correcting ? 'Correct this technician' : 'Add a technician',
      children: <Widget>[
        const NoticeCard(
          title: 'What goes on the card',
          lines: <String>[kIdentityProves, kIdentityDoesNotProve],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Name, as the customer will see it',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _idNumber,
          decoration: const InputDecoration(
            labelText: 'Your own staff or ID number',
            helperText: 'Your firm number. Not an official identity number.',
            helperMaxLines: 3,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _takePhoto(fromCamera: true),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Camera'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _takePhoto(fromCamera: false),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Choose'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _photo != null
              ? 'A photo is attached. The customer compares it themselves.'
              : _correcting && widget.technician!.hasPhoto
              ? 'The photo already on file stays unless you attach another.'
              : 'No photo yet. A card with no photo says so, in those words.',
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        if (_photoProblem.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          NoticeCard(
            title: 'The photo could not be taken',
            tone: NoticeTone.warn,
            lines: <String>[_photoProblem],
          ),
        ],
        if (_correcting) ...<Widget>[
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Why this correction is needed',
              helperText:
                  'The original stays in the register. This is written beside '
                  'it as the replacement.',
              helperMaxLines: 3,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: canSave
              ? () async {
                  setState(() => _busy = true);
                  if (_correcting) {
                    await store.correctTechnician(
                      technician: widget.technician!,
                      name: _name.text,
                      idNumber: _idNumber.text,
                      reason: _reason.text,
                      photoBytes: _photo,
                    );
                  } else {
                    await store.recordTechnician(
                      name: _name.text,
                      idNumber: _idNumber.text,
                      photoBytes: _photo,
                    );
                  }
                  if (context.mounted) Navigator.pop(context);
                }
              : null,
          child: Text(_correcting ? 'Record the correction' : 'Add'),
        ),
        if (_correcting && _reason.text.trim().isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('A correction needs a reason beside it.'),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------- new visit

Future<void> openNewVisitSheet(BuildContext context) =>
    _sheet<void>(context, (_) => const _NewVisitSheet());

class _NewVisitSheet extends StatefulWidget {
  const _NewVisitSheet();

  @override
  State<_NewVisitSheet> createState() => _NewVisitSheetState();
}

class _NewVisitSheetState extends State<_NewVisitSheet> {
  final TextEditingController _customer = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _purpose = TextEditingController();
  final TextEditingController _when = TextEditingController();
  String _technicianId = '';
  bool _busy = false;

  @override
  void dispose() {
    _customer.dispose();
    _address.dispose();
    _purpose.dispose();
    _when.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final technicians = store.register.technicians();
    final whenText = _when.text.trim();
    final statedAt = parseStatedTime(whenText);
    final whenBad = whenText.isNotEmpty && statedAt == null;
    final canSave =
        _customer.text.trim().isNotEmpty &&
        _address.text.trim().isNotEmpty &&
        _technicianId.isNotEmpty &&
        !whenBad &&
        !_busy;

    return _SheetBody(
      title: 'New visit',
      children: <Widget>[
        TextField(
          controller: _customer,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Customer name'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _address,
          minLines: 2,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Address'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _purpose,
          decoration: const InputDecoration(
            labelText: 'What the visit is for',
            helperText: 'Shown on the card, so the customer knows why.',
            helperMaxLines: 2,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _when,
          decoration: InputDecoration(
            labelText: 'Appointment time you are telling the customer',
            helperText: kStatedTimeHint,
            errorText: whenBad
                ? 'That is not a date and time this app can read. Write it '
                      'like ${kStatedTimeHint.substring(6)}, with both a date '
                      'and a time.'
                : null,
            errorMaxLines: 3,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        const Text(
          'Who the firm is assigning',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        if (technicians.isEmpty)
          const Text(
            'No technicians written down yet. Close this and add one first.',
            style: TextStyle(fontSize: 15, height: 1.4),
          ),
        // Every option carries its own explicit value - the technician's id,
        // never a label - so nothing here can submit its own label text, and
        // an id that is not in this register cannot be chosen at all (trap 12).
        RadioGroup<String>(
          groupValue: _technicianId,
          onChanged: (value) => setState(() => _technicianId = value ?? ''),
          child: Column(
            children: <Widget>[
              for (final technician in technicians)
                RadioListTile<String>(
                  value: technician.id,
                  title: Text(technician.name),
                  subtitle: Text(
                    'Firm ID ${technician.idNumber.isEmpty ? '(none)' : technician.idNumber}'
                    '${technician.hasPhoto ? '' : ' - NO PHOTO on file'}',
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: canSave
              ? () async {
                  setState(() => _busy = true);
                  final id = await store.scheduleVisit(
                    technicianId: _technicianId,
                    customerName: _customer.text,
                    address: _address.text,
                    purpose: _purpose.text,
                    statedAt: statedAt,
                  );
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  if (id == null) {
                    showProblem(
                      context,
                      'The visit could not be written down, so it has not been '
                      'recorded. Check the banner on the first screen.',
                    );
                  }
                }
              : null,
          child: const Text('Book the visit'),
        ),
      ],
    );
  }
}

// ------------------------------------------------- take in an assignment

Future<void> openImportAssignmentSheet(BuildContext context) =>
    _sheet<void>(context, (_) => const _ImportAssignmentSheet());

class _ImportAssignmentSheet extends StatefulWidget {
  const _ImportAssignmentSheet();

  @override
  State<_ImportAssignmentSheet> createState() => _ImportAssignmentSheetState();
}

class _ImportAssignmentSheetState extends State<_ImportAssignmentSheet> {
  final TextEditingController _text = TextEditingController();
  String _problem = '';
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return _SheetBody(
      title: 'Take in an assignment',
      children: <Widget>[
        const NoticeCard(
          title: 'What the office sends you',
          lines: <String>[kAssignmentLeavesOutCode, kOwnLayoutNotice],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _text,
          minLines: 5,
          maxLines: 10,
          decoration: const InputDecoration(
            labelText: 'Paste the handout here',
          ),
          onChanged: (_) => setState(() => _problem = ''),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final text = await pasteText();
            if (!mounted) return;
            setState(() {
              _problem = '';
              if (text != null) _text.text = text;
            });
          },
          icon: const Icon(Icons.paste),
          label: const Text('Paste from the clipboard'),
        ),
        if (_problem.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          NoticeCard(
            title: 'Nothing was taken in',
            tone: NoticeTone.bad,
            lines: <String>[_problem],
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy || _text.text.trim().isEmpty
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    await store.importAssignment(_text.text);
                    if (context.mounted) Navigator.pop(context);
                  } on FormatException catch (e) {
                    if (mounted) {
                      setState(() {
                        _problem = e.message;
                        _busy = false;
                      });
                    }
                  }
                },
          child: const Text('Take it in'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------- check a close report

Future<void> openImportReportSheet(BuildContext context) =>
    _sheet<void>(context, (_) => const _ImportReportSheet());

class _ImportReportSheet extends StatefulWidget {
  const _ImportReportSheet();

  @override
  State<_ImportReportSheet> createState() => _ImportReportSheetState();
}

class _ImportReportSheetState extends State<_ImportReportSheet> {
  final TextEditingController _text = TextEditingController();
  ImportResult? _result;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final result = _result;
    return _SheetBody(
      title: 'Check a close report',
      children: <Widget>[
        const NoticeCard(
          title: 'This is where a code is checked',
          lines: <String>[
            'The technician phone cannot do this. It records what was typed '
                'in; this is where it is compared with the code this office '
                'issued.',
            kOtpCloseProves,
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _text,
          minLines: 5,
          maxLines: 10,
          decoration: const InputDecoration(
            labelText: 'Paste the close report here',
          ),
          onChanged: (_) => setState(() => _result = null),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final text = await pasteText();
            if (!mounted) return;
            setState(() {
              _result = null;
              if (text != null) _text.text = text;
            });
          },
          icon: const Icon(Icons.paste),
          label: const Text('Paste from the clipboard'),
        ),
        if (result != null && !result.ok) ...<Widget>[
          const SizedBox(height: 12),
          NoticeCard(
            title: 'Nothing was imported',
            tone: NoticeTone.bad,
            lines: <String>[result.problem],
          ),
        ],
        if (result != null && result.ok) ...<Widget>[
          const SizedBox(height: 12),
          NoticeCard(
            title: 'Imported',
            tone: result.outcome!.isCompletedWithCode
                ? NoticeTone.neutral
                : NoticeTone.warn,
            lines: <String>[
              result.summary,
              '${result.outcome!.label}: ${result.outcome!.meaning}',
            ],
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy || _text.text.trim().isEmpty
              ? null
              : () async {
                  setState(() => _busy = true);
                  final outcome = await store.importCloseReport(_text.text);
                  if (mounted) {
                    setState(() {
                      _result = outcome;
                      _busy = false;
                    });
                  }
                },
          child: const Text('Check it'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------- submit the code

Future<void> openSubmitCodeSheet(BuildContext context, String visitId) =>
    _sheet<void>(context, (_) => _SubmitCodeSheet(visitId: visitId));

class _SubmitCodeSheet extends StatefulWidget {
  const _SubmitCodeSheet({required this.visitId});

  final String visitId;

  @override
  State<_SubmitCodeSheet> createState() => _SubmitCodeSheetState();
}

class _SubmitCodeSheetState extends State<_SubmitCodeSheet> {
  final TextEditingController _code = TextEditingController();
  SubmitResult? _result;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final state = store.register.visitById(widget.visitId);
    final result = _result;
    return _SheetBody(
      title: 'Type in the code the customer read out',
      children: <Widget>[
        const NoticeCard(
          title: 'This phone cannot tell you if it is right',
          lines: <String>[kTechnicianCannotJudge],
        ),
        const SizedBox(height: 12),
        Text(
          'Attempts left for this visit: ${state?.attemptsLeft ?? 0} of '
          '$maxOtpAttempts. Every attempt is written into the register, '
          'whether it turns out to be right or wrong.',
          style: const TextStyle(fontSize: 15, height: 1.4),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 11,
          style: const TextStyle(fontSize: 28, letterSpacing: 6),
          decoration: const InputDecoration(
            labelText: 'The code',
            counterText: '',
          ),
          onChanged: (_) => setState(() => _result = null),
        ),
        if (result != null && !result.ok) ...<Widget>[
          const SizedBox(height: 8),
          NoticeCard(
            title: 'Not recorded',
            tone: NoticeTone.bad,
            lines: <String>[result.refusal],
          ),
        ],
        if (result != null && result.ok) ...<Widget>[
          const SizedBox(height: 8),
          NoticeCard(
            title: 'Attempt ${result.attempt} written down',
            tone: NoticeTone.warn,
            lines: <String>[
              kCloseIsProvisional,
              'Attempts left: ${result.attemptsLeft}. Send the close report to '
                  'the office; they compare it with the code they issued.',
            ],
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy || _code.text.trim().isEmpty
              ? null
              : () async {
                  setState(() => _busy = true);
                  final outcome = await store.submitCode(
                    widget.visitId,
                    _code.text,
                  );
                  if (mounted) {
                    setState(() {
                      _result = outcome;
                      _busy = false;
                    });
                  }
                },
          child: const Text('Record this attempt'),
        ),
      ],
    );
  }
}

// -------------------------------------------------- close with no code

Future<void> openCloseWithoutCodeSheet(BuildContext context, String visitId) =>
    _sheet<void>(context, (_) => _CloseWithoutCodeSheet(visitId: visitId));

class _CloseWithoutCodeSheet extends StatefulWidget {
  const _CloseWithoutCodeSheet({required this.visitId});

  final String visitId;

  @override
  State<_CloseWithoutCodeSheet> createState() => _CloseWithoutCodeSheetState();
}

class _CloseWithoutCodeSheetState extends State<_CloseWithoutCodeSheet> {
  final TextEditingController _reason = TextEditingController();
  String _problem = '';
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return _SheetBody(
      title: 'Close this visit WITHOUT a code',
      children: <Widget>[
        const NoticeCard(
          title: 'This is not a completed visit',
          tone: NoticeTone.bad,
          lines: <String>[kClosedWithoutCodeMeaning],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reason,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'What happened',
            helperText:
                'Nobody was in, the customer had lost the code, the work could '
                'not be done - write what is true.',
            helperMaxLines: 3,
          ),
          onChanged: (_) => setState(() => _problem = ''),
        ),
        if (_problem.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          NoticeCard(
            title: 'Not recorded',
            tone: NoticeTone.bad,
            lines: <String>[_problem],
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  final problem = await store.closeWithoutCode(
                    widget.visitId,
                    _reason.text,
                  );
                  if (!mounted) return;
                  if (problem == null) {
                    if (context.mounted) Navigator.pop(context);
                  } else {
                    setState(() {
                      _problem = problem;
                      _busy = false;
                    });
                  }
                },
          child: const Text('Record the close with no code'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------- hand out / report

/// Shows a produced handout or report, with copy and share.
Future<void> openTextOutSheet(
  BuildContext context, {
  required String title,
  required String body,
  required String what,
}) => _sheet<void>(
  context,
  (_) => _SheetBody(
    title: title,
    children: <Widget>[
      NoticeCard(
        title: 'Read this before you send it',
        lines: <String>[what, kOwnLayoutNotice],
      ),
      const SizedBox(height: 12),
      SelectableText(body, style: const TextStyle(fontSize: 13, height: 1.4)),
      const SizedBox(height: 16),
      Row(
        children: <Widget>[
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final problem = await copyText(body);
                if (!context.mounted) return;
                if (problem == null) {
                  showDone(context, 'Copied.');
                } else {
                  showProblem(context, problem);
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copy'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: () async {
                final problem = await shareText(body, subject: title);
                if (!context.mounted) return;
                if (problem != null) showProblem(context, problem);
              },
              icon: const Icon(Icons.ios_share),
              label: const Text('Share'),
            ),
          ),
        ],
      ),
    ],
  ),
);

/// Produces the close report for a visit and shows it.
Future<void> showCloseReport(BuildContext context, String visitId) async {
  final store = StoreScope.of(context);
  final report = CloseReport.fromRegister(
    register: store.register,
    visitId: visitId,
  );
  if (report.events.isEmpty) {
    showProblem(
      context,
      'There is nothing to report for this visit yet: no arrival, no attempt '
      'and no close have been recorded.',
    );
    return;
  }
  if (!context.mounted) return;
  await openTextOutSheet(
    context,
    title: 'Close report',
    body: report.encode(),
    what:
        'Send this to the office. It carries what you recorded for this visit '
        'and nothing else. The office compares any code in it with the code '
        'they issued; until they do, this visit is not closed.',
  );
}
