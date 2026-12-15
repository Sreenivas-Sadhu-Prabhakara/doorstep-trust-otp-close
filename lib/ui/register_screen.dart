/// The register itself, and the chain check over it.
library;

import 'package:flutter/material.dart';

import '../data/share_out.dart';
import '../domain/assignment.dart';
import '../domain/dates.dart';
import '../domain/disclosures.dart';
import '../domain/events.dart';
import 'app_scope.dart';
import 'widgets.dart';

class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final register = store.register;
    final check = register.verify();
    final dangling = register.danglingCorrections();

    return Scaffold(
      appBar: AppBar(
        title: const Text('The register'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Share the register as text',
            icon: const Icon(Icons.ios_share),
            onPressed: () async {
              final text = registerAsText(register, firmName: store.firmName);
              final problem = await shareTextFile(
                'doorstep-register-${fileStamp(DateTime.now())}.txt',
                text,
              );
              if (!context.mounted) return;
              if (problem != null) showProblem(context, problem);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: <Widget>[
          NoticeCard(
            title: check.intact
                ? 'Chain intact across ${check.eventCount} event(s)'
                : 'CHAIN BROKEN at event ${check.brokenAtPosition}',
            tone: check.intact ? NoticeTone.neutral : NoticeTone.bad,
            lines: <String>[
              if (!check.intact) check.detail,
              if (!check.intact)
                'Event id ${check.brokenEventId}. Everything from here on is '
                    'suspect. Do not rely on this file.',
              kChainProves,
            ],
          ),
          const NoticeCard(
            title: 'What the chain does NOT show',
            tone: NoticeTone.warn,
            lines: <String>[kChainDoesNotProve],
          ),
          if (dangling.isNotEmpty)
            NoticeCard(
              title: '${dangling.length} correction(s) point at nothing',
              tone: NoticeTone.bad,
              lines: <String>[
                'A correction names the event it supersedes. These name events '
                    'that are not in this register, which means two files have '
                    'been joined up wrongly or something is missing. The '
                    'replay below ignores them, so what you see may be '
                    'incomplete.',
                for (final event in dangling)
                  '${event.id} claims to supersede ${event.supersedesId}',
              ],
            ),
          const NoticeCard(
            title: 'Nothing here can be edited or deleted',
            lines: <String>[kAppendOnly, kTimesAreSeparate],
          ),
          if (register.events.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 24, 16, 8),
              child: Text(
                'The register is empty. Nothing has been recorded on this '
                'device yet.',
                style: TextStyle(fontSize: 16),
              ),
            ),
          for (var i = 0; i < register.events.length; i++)
            _EventTile(index: i, event: register.events[i]),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.index, required this.event});

  final int index;
  final VisitEvent event;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final alarming =
        event.kind == EventKind.closedWithoutCode ||
        event.kind == EventKind.codeMismatched;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  '#${index + 1}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    event.kind.label,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: alarming ? scheme.error : scheme.onSurface,
                    ),
                  ),
                ),
                Text(
                  event.side.label,
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Field(label: 'RECORDED', value: stampExact(event.recordedAt)),
            if (event.statedAt != null)
              Field(label: 'STATED', value: stampLong(event.statedAt!)),
            if (event.personName.isNotEmpty)
              Field(label: 'Name', value: event.personName),
            if (event.idNumber.isNotEmpty)
              Field(label: 'Firm ID number', value: event.idNumber),
            if (event.address.isNotEmpty)
              Field(label: 'Address', value: event.address),
            if (event.submittedCode.isNotEmpty)
              Field(
                label: 'Code typed in (attempt ${event.attempt})',
                value: event.submittedCode,
              ),
            if (event.note.isNotEmpty) Field(label: 'Note', value: event.note),
            if (event.supersedesId.isNotEmpty)
              Field(label: 'Supersedes', value: event.supersedesId),
            if (event.photoSha256.isNotEmpty)
              Field(label: 'Photo sha256', value: event.photoSha256),
            Text(
              'hash ${event.hash}',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
            Text(
              'form ${event.version}',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
