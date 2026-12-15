/// Which side of the job this device is.
///
/// This is the first screen, and it is not a preference. In technician mode the
/// store holds no code vault at all, which is what keeps a visit code out of a
/// technician's reach - so the choice has to be made before anything is
/// recorded, and changing it later erases what is here.
library;

import 'package:flutter/material.dart';

import '../data/doorstep_store.dart';
import '../domain/disclosures.dart';
import 'app_scope.dart';
import 'widgets.dart';

class RoleScreen extends StatelessWidget {
  const RoleScreen({this.changing = false, super.key});

  /// True when a role is already set and this is a change, which wipes.
  final bool changing;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(changing ? 'Change this device' : 'Doorstep')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Which phone is this?',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'One device, one side. This is not a display setting: a '
              'technician device holds no visit codes at all, and that is the '
              'only reason a technician cannot read one. Install the app twice '
              '- once in the office, once on each technician phone.',
              style: TextStyle(fontSize: 15, height: 1.45),
            ),
          ),
          const SizedBox(height: 16),
          _RoleCard(
            title: 'The office',
            body:
                'Writes down technicians, books visits, issues the code to the '
                'customer, and checks the code a technician submits. Keeps the '
                'register.',
            icon: Icons.business_outlined,
            onPick: () => _pick(context, store, DeviceRole.office),
          ),
          _RoleCard(
            title: "A technician's phone",
            body:
                'Takes in assignments, records arrival, and submits the code '
                'the customer reads out. Holds no codes and cannot tell you '
                'whether a code was right.',
            icon: Icons.handyman_outlined,
            onPick: () => _pick(context, store, DeviceRole.technician),
          ),
          const SizedBox(height: 8),
          const NoticeCard(
            title: 'Why a technician device cannot check a code',
            lines: <String>[kTechnicianCannotJudge],
          ),
          const NoticeCard(
            title: 'Where the data goes',
            lines: <String>[kDataStaysHere],
          ),
          if (changing)
            const NoticeCard(
              title: 'Changing this erases everything here',
              tone: NoticeTone.bad,
              lines: <String>[
                'The register, the photos and any codes on this device are '
                    'deleted. There is no copy anywhere else, because this app '
                    'has no server. Export anything you need first.',
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _pick(
    BuildContext context,
    DoorstepStore store,
    DeviceRole role,
  ) async {
    if (changing) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Erase everything on this device?'),
          content: Text(
            'Making this ${role.label} device deletes the register, the photos '
            'and any codes held here. There is no copy anywhere else.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep it'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Erase and change'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await store.chooseRole(role);
    if (context.mounted && changing) Navigator.pop(context);
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.title,
    required this.body,
    required this.icon,
    required this.onPick,
  });

  final String title;
  final String body;
  final IconData icon;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 32, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(body, style: const TextStyle(fontSize: 15, height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
