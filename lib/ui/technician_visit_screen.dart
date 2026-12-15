/// One visit, seen from the technician's phone.
///
/// Note what is missing: there is no code on this screen, no "check the code"
/// button and no "wrong code, try again". The phone records what the customer
/// read out and nothing more, because anything that could judge a code would
/// have to hold something a code can be worked out from.
library;

import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/disclosures.dart';
import '../domain/otp.dart';
import 'app_scope.dart';
import 'sheets.dart';
import 'widgets.dart';

class TechnicianVisitScreen extends StatelessWidget {
  const TechnicianVisitScreen({required this.visitId, super.key});

  final String visitId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final state = store.register.visitById(visitId);
    if (state == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Visit')),
        body: const NoticeCard(
          title: 'That visit is not on this phone',
          tone: NoticeTone.bad,
          lines: <String>['Nothing is being shown.'],
        ),
      );
    }
    final visit = state.visit;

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
                    label: 'Appointment time STATED by the office',
                    value: visit.statedAt == null
                        ? ''
                        : stampLong(visit.statedAt!),
                  ),
                ],
              ),
            ),
          ),

          // -------------------------------------------------------- arrival
          const SectionHeader('1. Arrival'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: state.arrived
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Field(
                          label: 'You STATED you arrived at',
                          value: state.arrivalStatedAt == null
                              ? '(none stated)'
                              : stampLong(state.arrivalStatedAt!),
                        ),
                        Field(
                          label: 'This phone RECORDED it at',
                          value: stampExact(state.arrivalRecordedAt!),
                        ),
                        const Text(
                          kAppendOnly,
                          style: TextStyle(fontSize: 14, height: 1.4),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Record your arrival before you ask for the code, so '
                          'the register shows the order things happened in. '
                          'Once recorded it cannot be changed, only corrected.',
                          style: TextStyle(fontSize: 15, height: 1.4),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => store.recordArrival(
                            visitId,
                            statedAt: DateTime.now(),
                          ),
                          icon: const Icon(Icons.door_front_door_outlined),
                          label: const Text('I have arrived'),
                        ),
                      ],
                    ),
            ),
          ),

          // ----------------------------------------------------------- code
          const SectionHeader('2. The code the customer reads out'),
          const NoticeCard(
            title: 'This phone cannot tell you if a code is right',
            lines: <String>[kTechnicianCannotJudge],
          ),
          for (final attempt in state.attempts)
            Card(
              child: ListTile(
                leading: const Icon(Icons.keyboard_outlined),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: FilledButton.icon(
              onPressed: state.canSubmitCode
                  ? () => openSubmitCodeSheet(context, visitId)
                  : null,
              icon: const Icon(Icons.pin_outlined),
              label: Text(
                state.attempts.isEmpty
                    ? 'Type in the code'
                    : 'Try again (${state.attemptsLeft} of $maxOtpAttempts left)',
              ),
            ),
          ),
          if (!state.arrived)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                'Record your arrival first.',
                style: TextStyle(fontSize: 14),
              ),
            ),
          if (state.arrived && state.attemptsLeft == 0)
            const NoticeCard(
              title: 'No attempts left',
              tone: NoticeTone.warn,
              lines: <String>[
                'All attempts for this visit have been used and every one of '
                    'them is in the register. Close the visit without a code '
                    'and write down what happened.',
              ],
            ),

          // ---------------------------------------------------------- close
          const SectionHeader('3. Finishing up'),
          if (state.closedWithoutCodeAt != null)
            NoticeCard(
              title: 'Closed with no code',
              tone: NoticeTone.bad,
              lines: <String>[
                kClosedWithoutCodeMeaning,
                'Reason recorded: ${state.closeReason}',
              ],
            ),
          if (state.attempts.isNotEmpty && state.uncheckedAttempts.isNotEmpty)
            const NoticeCard(
              title: 'Not a completed visit yet',
              tone: NoticeTone.warn,
              lines: <String>[kCloseIsProvisional],
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: () => showCloseReport(context, visitId),
                  icon: const Icon(Icons.outbox_outlined),
                  label: const Text('Send the close report to the office'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed:
                      state.closedWithoutCodeAt == null &&
                          !state.outcome.isCompletedWithCode
                      ? () => openCloseWithoutCodeSheet(context, visitId)
                      : null,
                  icon: const Icon(Icons.report_gmailerrorred_outlined),
                  label: const Text('Close WITHOUT a code'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
