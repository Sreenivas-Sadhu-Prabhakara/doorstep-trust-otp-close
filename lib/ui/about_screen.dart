/// What this tool is, and the longer list of what it is not.
library;

import 'package:flutter/material.dart';

import '../data/doorstep_store.dart';
import '../domain/assignment.dart';
import '../domain/disclosures.dart';
import '../domain/otp.dart';
import 'app_scope.dart';
import 'role_screen.dart';
import 'widgets.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final TextEditingController _firmName = TextEditingController(
    text: StoreScope.of(context).firmName,
  );

  @override
  void dispose() {
    _firmName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('About this tool')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text(
              'This device is: ${store.role.label}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: TextField(
              controller: _firmName,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Your firm name, as the customer knows it',
              ),
              onSubmitted: store.setFirmName,
            ),
          ),

          const NoticeCard(
            title: 'What the identity card proves',
            lines: <String>[kIdentityProves, kIdentityDoesNotProve],
          ),
          const NoticeCard(
            title: 'What the code close proves',
            lines: <String>[kOtpWhatItIs, kOtpCloseProves],
          ),
          const NoticeCard(
            title: 'Why a technician cannot read the code',
            lines: <String>[
              kAssignmentLeavesOutCode,
              kTechnicianCannotJudge,
              'That holds as long as the office app and the technician app are '
                  'on different devices, which is how it is meant to be used. '
                  'If you put both on one phone, everything is on that phone.',
            ],
          ),
          const NoticeCard(
            title: kLiveLocationHeadline,
            lines: <String>[kLiveLocationWhyNotHere, kLiveLocationUsePhone],
            bullets: kLiveLocationSteps,
          ),
          const NoticeCard(
            title: 'The register',
            lines: <String>[kAppendOnly, kChainProves, kChainDoesNotProve],
          ),
          NoticeCard(
            title: 'Where the data is, and who can read it',
            lines: <String>[
              kDataStaysHere,
              'On this device it sits at: ${store.storageLocation}',
              if (!store.storageAvailable) store.storageProblem,
            ],
          ),
          const NoticeCard(
            title: 'The files this app writes',
            lines: <String>[kOwnLayoutNotice],
          ),
          NoticeCard(
            title: 'What this tool does NOT do',
            tone: NoticeTone.warn,
            lines: const <String>[],
            bullets: <String>[
              'It checks nobody. There is no face check, no fingerprint, no '
                  'background check and no official record behind any name or '
                  'number on a card.',
              'It shares no live location, and it never will without a server. '
                  'Use the phone feature described above.',
              'It sends nothing. No SMS, no WhatsApp, no email, no network '
                  'call of any kind. Every message is prepared for a person to '
                  'send, and only a person can mark one sent.',
              'It syncs nothing. The office register and a technician register '
                  'are separate files on separate devices, joined only by the '
                  'handouts and reports you pass between them by hand. Two '
                  'devices cannot see each other.',
              'It does not back anything up. If a device is lost or wiped, its '
                  'register goes with it. Share the register out now and then.',
              'It does not prove any work was done, or done well. A matched '
                  'code shows that somebody at the premises gave a code at a '
                  'time.',
              'It does not stop a false entry being written. The chain shows '
                  'that a file has not been altered since, not that what it '
                  'says is true.',
              'A code is $otpLength digits, so a stranger guessing has roughly '
                  'a one in a million chance per try and gets '
                  '$maxOtpAttempts tries. That is not nothing, and it is not '
                  'security either.',
              'It is not a licence, a registration or a police verification, '
                  'and using it does not make a firm compliant with anything.',
            ],
          ),
          const NoticeCard(
            title: 'Part of Open MSME',
            lines: <String>[
              'Open-source tools for small businesses in India and the '
                  'Philippines. MIT licensed.',
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const RoleScreen(changing: true),
                ),
              ),
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Change which side this device is'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => _confirmWipe(context, store),
              icon: const Icon(Icons.delete_forever_outlined),
              label: const Text('Erase everything on this device'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmWipe(BuildContext context, DoorstepStore store) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Erase everything?'),
        content: const Text(
          'The register, the photos and any codes on this device are deleted. '
          'There is no copy anywhere else, because this app has no server.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Erase'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await store.wipeEverything();
    if (context.mounted) {
      showDone(context, 'Everything on this device has been erased.');
    }
  }
}
