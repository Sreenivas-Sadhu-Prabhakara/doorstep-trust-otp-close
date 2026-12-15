/// The first screen after the role is set: the visits on this device.
library;

import 'package:flutter/material.dart';

import '../data/doorstep_store.dart';
import '../domain/dates.dart';
import '../domain/register.dart';
import 'about_screen.dart';
import 'app_scope.dart';
import 'card_screen.dart';
import 'register_screen.dart';
import 'sheets.dart';
import 'technician_visit_screen.dart';
import 'visit_screen.dart';
import 'widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final office = store.role == DeviceRole.office;
    final visits = store.register.visits();
    final attention = visits.where((v) => v.outcome.needsAttention).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(office ? 'Office' : 'My visits'),
        actions: <Widget>[
          IconButton(
            tooltip: 'The register',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
            ),
          ),
          IconButton(
            tooltip: 'About this tool',
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: office
          ? FloatingActionButton.extended(
              onPressed: () => openNewVisitSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('New visit'),
            )
          : FloatingActionButton.extended(
              onPressed: () => openImportAssignmentSheet(context),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Take in an assignment'),
            ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: <Widget>[
          if (store.readOnly)
            NoticeCard(
              title: 'The stored register could not be read',
              tone: NoticeTone.bad,
              lines: <String>[store.loadProblem],
            ),
          if (store.saveProblem.isNotEmpty)
            NoticeCard(
              title: 'The last change was not stored',
              tone: NoticeTone.bad,
              lines: <String>[store.saveProblem],
            ),
          if (!store.storageAvailable)
            NoticeCard(
              title: 'Nothing is being kept on this device',
              tone: NoticeTone.warn,
              lines: <String>[store.storageProblem],
            ),
          if (office && store.register.technicians().isEmpty)
            const NoticeCard(
              title: 'Write down a technician first',
              lines: <String>[
                'A visit card shows the name, photo and ID number of whoever '
                    'the firm says is coming. Add at least one technician '
                    'before booking a visit.',
              ],
            ),
          if (attention > 0)
            NoticeCard(
              title: '$attention visit(s) need looking at',
              tone: NoticeTone.warn,
              lines: const <String>[
                'A submitted code nobody has checked, a code that did not '
                    'match, or a visit closed with no code. None of these is a '
                    'completed visit. They are at the top of the list.',
              ],
            ),
          if (visits.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
              child: Text(
                office
                    ? 'No visits yet. Tap New visit to book one.'
                    : 'No assignments on this phone yet. Tap Take in an '
                          'assignment and paste what the office sent you.',
                style: const TextStyle(fontSize: 16, height: 1.4),
              ),
            ),
          for (final state in visits)
            _VisitTile(
              state: state,
              technician: store.register.technicianById(
                state.visit.technicianId,
              ),
              office: office,
            ),
          if (office) ...<Widget>[
            const SectionHeader('Technicians'),
            for (final technician in store.register.technicians())
              Card(
                child: ListTile(
                  leading: Icon(
                    technician.hasPhoto
                        ? Icons.photo_camera_outlined
                        : Icons.no_photography_outlined,
                  ),
                  title: Text(technician.name),
                  subtitle: Text(
                    'Firm ID ${technician.idNumber.isEmpty ? '(none)' : technician.idNumber}'
                    '${technician.hasPhoto ? '' : ' - no photo attached'}',
                  ),
                  onTap: () =>
                      openTechnicianSheet(context, technician: technician),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: OutlinedButton.icon(
                onPressed: () => openTechnicianSheet(context),
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Add a technician'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: OutlinedButton.icon(
                onPressed: () => openImportReportSheet(context),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Check a close report'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _VisitTile extends StatelessWidget {
  const _VisitTile({
    required this.state,
    required this.technician,
    required this.office,
  });

  final VisitState state;
  final Technician? technician;
  final bool office;

  @override
  Widget build(BuildContext context) {
    final visit = state.visit;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => office
                ? VisitScreen(visitId: visit.id)
                : TechnicianVisitScreen(visitId: visit.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                visit.customerName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(visit.address, style: const TextStyle(fontSize: 15)),
              const SizedBox(height: 2),
              Text(
                visit.statedAt == null
                    ? 'No appointment time stated'
                    : 'Stated for ${stampLong(visit.statedAt!)}',
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (technician != null)
                Text(
                  'Firm says: ${technician!.name}',
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 10),
              OutcomeChip(state.outcome),
              if (office && state.codeIssued) ...<Widget>[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => CardScreen(visitId: visit.id),
                    ),
                  ),
                  icon: const Icon(Icons.badge_outlined, size: 18),
                  label: const Text("The customer's card"),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
