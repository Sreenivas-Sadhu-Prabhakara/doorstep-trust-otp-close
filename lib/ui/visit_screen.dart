/// One visit, seen from the office.
library;

import 'package:flutter/material.dart';

import '../domain/assignment.dart';
import '../domain/dates.dart';
import '../domain/disclosures.dart';
import '../domain/otp.dart';
import '../domain/register.dart';
import 'app_scope.dart';
import 'card_screen.dart';
import 'sheets.dart';
import 'widgets.dart';

class VisitScreen extends StatelessWidget {
  const VisitScreen({required this.visitId, super.key});

  final String visitId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final state = store.register.visitById(visitId);
    if (state == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Visit')),
        body: const NoticeCard(
          title: 'That visit is not in this register',
          tone: NoticeTone.bad,
          lines: <String>['Nothing is being shown.'],
        ),
      );
    }
    final visit = state.visit;
    final technician = store.register.technicianById(visit.technicianId);
    final code = store.vault.codeFor(visitId);

    return Scaffold(
      appBar: AppBar(title: Text(visit.customerName)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  OutcomeChip(state.outcome, showMeaning: true),
                  const SizedBox(height: 14),
                  Field(label: 'Customer', value: visit.customerName),
                  Field(label: 'Address', value: visit.address),
                  Field(label: 'What the visit is for', value: visit.purpose),
                  Field(
                    label: 'Appointment time STATED by the firm',
                    value: visit.statedAt == null
                        ? ''
                        : stampLong(visit.statedAt!),
                  ),
                  Field(
                    label: 'RECORDED in this register at',
                    value: stampExact(visit.scheduledAt),
                  ),
                  Field(
                    label: 'Firm says the technician is',
                    value: technician == null
                        ? ''
                        : '${technician.name}'
                              '${technician.idNumber.isEmpty ? '' : ' (firm ID ${technician.idNumber})'}'
                              '${technician.hasPhoto ? '' : ' - NO PHOTO on file'}',
                  ),
                ],
              ),
            ),
          ),

          const NoticeCard(
            title: 'Recorded time and stated time are not the same thing',
            lines: <String>[kTimesAreSeparate],
          ),

          // ------------------------------------------------------- the code
          SectionHeader('The visit code'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    code == null
                        ? 'No code issued yet'
                        : 'Issued, ends ${maskOtp(code)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    kOtpWhatItIs,
                    style: TextStyle(fontSize: 15, height: 1.4),
                  ),
                  if (state.codeIssued) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      'Recorded as issued at ${stampExact(state.codeIssuedAt!)}.',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () async {
                      final issued = await store.issueCode(visitId);
                      if (!context.mounted) return;
                      if (issued == null) {
                        showProblem(
                          context,
                          'No code could be issued. Check the banner on the '
                          'first screen.',
                        );
                        return;
                      }
                      await Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => CardScreen(visitId: visitId),
                        ),
                      );
                    },
                    icon: const Icon(Icons.pin_outlined),
                    label: Text(
                      code == null
                          ? 'Issue a code and open the card'
                          : 'Issue a NEW code (replaces the old one)',
                    ),
                  ),
                  if (code != null) ...<Widget>[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => CardScreen(visitId: visitId),
                        ),
                      ),
                      icon: const Icon(Icons.badge_outlined),
                      label: const Text("Open the customer's card"),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // -------------------------------------------------- the handout
          const SectionHeader('The technician handout'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    kAssignmentLeavesOutCode,
                    style: TextStyle(fontSize: 15, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final handout = Assignment.fromVisit(
                        visit: visit,
                        technician: technician,
                        firmName: store.firmName,
                      );
                      await store.markAssignmentHandedOut(visitId);
                      if (!context.mounted) return;
                      await openTextOutSheet(
                        context,
                        title: 'Assignment handout',
                        body: handout.encode(),
                        what:
                            'Send this to the technician. It carries no code '
                            'and nothing a code could be worked out from, so '
                            'it is safe to pass around.',
                      );
                    },
                    icon: const Icon(Icons.outbox_outlined),
                    label: const Text('Produce the handout'),
                  ),
                  if (state.assignmentHandedOut) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      'A handout was produced at '
                      '${stampExact(state.assignmentHandedOutAt!)}.',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // ------------------------------------------------------ the close
          const SectionHeader('The close'),
          if (state.attempts.isEmpty && state.closedWithoutCodeAt == null)
            const NoticeCard(
              title: 'Nothing has come back yet',
              lines: <String>[
                'No arrival, no code and no close have been recorded for this '
                    'visit. That is not the same as the visit having gone '
                    'well, and it is not the same as it having gone badly.',
              ],
            ),
          if (state.arrived)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Field(
                      label: 'Arrival time STATED by the technician',
                      value: state.arrivalStatedAt == null
                          ? '(none stated)'
                          : stampLong(state.arrivalStatedAt!),
                    ),
                    Field(
                      label: 'RECORDED on the technician phone at',
                      value: stampExact(state.arrivalRecordedAt!),
                    ),
                  ],
                ),
              ),
            ),
          for (final attempt in state.attempts)
            Card(
              child: ListTile(
                leading: Icon(switch (attempt.verdict) {
                  AttemptVerdict.matched => Icons.check_circle_outline,
                  AttemptVerdict.mismatched =>
                    Icons.report_gmailerrorred_outlined,
                  AttemptVerdict.notChecked => Icons.hourglass_empty,
                }),
                title: Text(
                  'Attempt ${attempt.attempt}: ${attempt.submittedCode}',
                ),
                subtitle: Text(
                  '${attempt.verdict.label}\n'
                  'Recorded ${stampExact(attempt.recordedAt)}',
                ),
                isThreeLine: true,
              ),
            ),
          if (state.closedWithoutCodeAt != null)
            NoticeCard(
              title: 'Closed with no code',
              tone: NoticeTone.bad,
              lines: <String>[
                kClosedWithoutCodeMeaning,
                'Reason given: ${state.closeReason}',
                'Recorded ${stampExact(state.closedWithoutCodeAt!)}.',
              ],
            ),
          if (state.attempts.isNotEmpty)
            const NoticeCard(
              title: 'What a matched code does and does not show',
              lines: <String>[kOtpCloseProves],
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: OutlinedButton.icon(
              onPressed: () => openImportReportSheet(context),
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Check a close report'),
            ),
          ),
        ],
      ),
    );
  }
}
