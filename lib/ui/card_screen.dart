/// The card the customer gets, exactly as they will read it.
///
/// This is the screen the whole tool exists for. It is read by somebody
/// deciding whether to let a stranger into their home, so the two sentences
/// about what it proves and what it does not sit at the top, in the same size
/// as everything else, and they come from `domain/disclosures.dart` so no
/// screen can quietly reword them.
///
/// It lives on the **office** device: the app has no way to put a screen on the
/// customer's phone, so the firm sends the card from their own phone and this
/// screen is the thing being sent.
library;

import 'package:flutter/material.dart';

import '../data/doorstep_store.dart';
import '../data/share_out.dart';
import '../domain/assignment.dart';
import '../domain/dates.dart';
import '../domain/disclosures.dart';
import '../domain/otp.dart';
import 'app_scope.dart';
import 'photo_image.dart';
import 'widgets.dart';

class CardScreen extends StatelessWidget {
  const CardScreen({required this.visitId, super.key});

  final String visitId;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final state = store.register.visitById(visitId);
    if (state == null) {
      return const _Missing();
    }
    final visit = state.visit;
    final technician = store.register.technicianById(visit.technicianId);
    final code = store.vault.codeFor(visitId);
    final photoPath = technician == null ? null : store.photoPath(technician);
    final cardText = code == null
        ? ''
        : customerCardText(
            firmName: store.firmName,
            technician: technician,
            visit: visit,
            code: code,
          );

    return Scaffold(
      appBar: AppBar(title: const Text('The customer card')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: <Widget>[
          const NoticeCard(
            title: 'This app cannot send this',
            lines: <String>[
              'Below is what the customer reads. Send it yourself from this '
                  'phone, with the photo attached, using Share. Nothing is '
                  'sent by the app, and nothing is marked sent until you say '
                  'so.',
            ],
          ),
          if (code == null)
            const NoticeCard(
              title: 'No code has been issued for this visit',
              tone: NoticeTone.warn,
              lines: <String>[
                'Go back and issue one. A card without a code tells the '
                    'customer who is coming but gives them nothing to close '
                    'the visit with.',
              ],
            ),

          // ---------------------------------------------- the card itself
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    kCardHeadline,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Photo(
                    path: photoPath,
                    hasPhoto: technician?.hasPhoto ?? false,
                  ),
                  const SizedBox(height: 14),
                  Field(
                    label: 'Name',
                    value: technician?.name ?? '',
                    big: true,
                  ),
                  Field(
                    label: 'ID number given by the firm (not an official ID)',
                    value: technician?.idNumber ?? '',
                  ),
                  Field(
                    label: 'What the visit is for',
                    value: visit.purpose.isEmpty
                        ? 'Service visit'
                        : visit.purpose,
                  ),
                  Field(label: 'Address', value: visit.address),
                  Field(
                    label: 'Appointment time, as stated by the firm',
                    value: visit.statedAt == null
                        ? ''
                        : stampLong(visit.statedAt!),
                  ),
                ],
              ),
            ),
          ),

          // -------------------------------------------- what it proves
          const NoticeCard(
            title: 'What this card proves',
            lines: <String>[kIdentityProves],
          ),
          const NoticeCard(
            title: 'What it does NOT prove',
            tone: NoticeTone.warn,
            lines: <String>[kIdentityDoesNotProve],
          ),
          NoticeCard(
            title: 'Before you open the door',
            tone: NoticeTone.warn,
            lines: <String>[
              kCompareYourself,
              if (technician == null || !technician.hasPhoto) kNoPhotoOnCard,
            ],
          ),

          // ----------------------------------------------------- the code
          if (code != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Your code for this visit',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      formatOtpForReading(code),
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Read it out only when you are satisfied the visit is '
                      'finished. The technician types it in to close the job. '
                      'Do not send it to anyone, and do not read it out to '
                      'somebody who telephones you.',
                      style: TextStyle(fontSize: 15, height: 1.4),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      kOtpCloseProves,
                      style: TextStyle(fontSize: 14, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),

          // -------------------------------------------- live location
          const NoticeCard(
            title: kLiveLocationHeadline,
            lines: <String>[kLiveLocationWhyNotHere, kLiveLocationUsePhone],
            bullets: kLiveLocationSteps,
          ),

          // ----------------------------------------------------- actions
          if (code != null) ...<Widget>[
            const SectionHeader('Send it'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: () async {
                      await store.markCardPrepared(visitId);
                      final problem = photoPath != null
                          ? await sharePhotoWithText(
                              photoPath: photoPath,
                              text: cardText,
                            )
                          : await shareText(cardText, subject: 'Your visit');
                      if (!context.mounted) return;
                      if (problem != null) showProblem(context, problem);
                    },
                    icon: const Icon(Icons.ios_share),
                    label: Text(
                      photoPath != null
                          ? 'Share the card and the photo'
                          : 'Share the card (no photo on file)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await store.markCardPrepared(visitId);
                      final problem = await copyText(cardText);
                      if (!context.mounted) return;
                      if (problem == null) {
                        showDone(context, 'The card text is on the clipboard.');
                      } else {
                        showProblem(context, problem);
                      }
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy the card text'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _showLinks(context, store, cardText),
                    icon: const Icon(Icons.link),
                    label: const Text('Make a WhatsApp or SMS link'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: state.cardMarkedSent
                        ? null
                        : () async {
                            await store.markCardSent(visitId, 'by hand');
                            if (!context.mounted) return;
                            showDone(
                              context,
                              'Recorded that you sent it. The app still has '
                              'not sent anything itself.',
                            );
                          },
                    icon: const Icon(Icons.done_all),
                    label: Text(
                      state.cardMarkedSent
                          ? 'Already marked sent by hand'
                          : 'I have sent it - mark it sent',
                    ),
                  ),
                ],
              ),
            ),
            NoticeCard(
              title: 'Prepared is not sent',
              lines: <String>[
                state.cardPrepared
                    ? 'The card was written out at '
                          '${stampLong(state.cardPreparedAt!)}.'
                    : 'The card has not been written out yet.',
                state.cardMarkedSent
                    ? 'A person marked it sent at '
                          '${stampLong(state.cardMarkedSentAt!)}. The app '
                          'cannot check that, and does not claim to.'
                    : 'Nobody has marked it sent. Until somebody does, treat '
                          'the customer as not told.',
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showLinks(
    BuildContext context,
    DoorstepStore store,
    String cardText,
  ) async {
    final controller = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final phone = controller.text;
          final wa = whatsAppLink(phone, cardText);
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Text(
                      'A link you tap yourself',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'The app does not open these and does not send anything. '
                      'Copy one and tap it on this phone, in your own WhatsApp '
                      'or messaging app, under your own name.',
                      style: TextStyle(fontSize: 15, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Customer number',
                        helperText:
                            'For WhatsApp, country code and number with no '
                            'plus, e.g. 919876543210',
                        helperMaxLines: 3,
                      ),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                    const SizedBox(height: 12),
                    if (phone.trim().isEmpty)
                      const Text('Type a number to make the links.')
                    else ...<Widget>[
                      if (wa == null)
                        const NoticeCard(
                          title: 'No WhatsApp link for that number',
                          tone: NoticeTone.warn,
                          lines: <String>[
                            'wa.me only accepts 8 to 15 digits with the '
                                'country code and no plus sign. Use the SMS '
                                'link or the share sheet instead - a link that '
                                'fails at the door is worse than none.',
                          ],
                        )
                      else
                        _LinkRow(label: 'WhatsApp', link: wa),
                      _LinkRow(label: 'SMS', link: smsLink(phone, cardText)),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    controller.dispose();
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.label, required this.link});

  final String label;
  final String link;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        SelectableText(
          link.length > 160 ? '${link.substring(0, 160)}...' : link,
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: () async {
            final problem = await copyText(link);
            if (!context.mounted) return;
            if (problem == null) {
              showDone(context, 'The $label link is on the clipboard.');
            } else {
              showProblem(context, problem);
            }
          },
          icon: const Icon(Icons.copy, size: 18),
          label: Text('Copy the $label link'),
        ),
      ],
    ),
  );
}

class _Photo extends StatelessWidget {
  const _Photo({required this.path, required this.hasPhoto});

  final String? path;
  final bool hasPhoto;

  @override
  Widget build(BuildContext context) {
    // A card with no photo must not look like a card with one, so the empty
    // state says so in words rather than showing a grey silhouette.
    if (!hasPhoto || path == null) {
      return const PhotoMissingBox(message: 'NO PHOTO ATTACHED');
    }
    return localPhoto(path!) ??
        const PhotoMissingBox(
          message:
              'This platform cannot show a stored photo, so there is nothing '
              'here to compare a face against.',
        );
  }
}

class _Missing extends StatelessWidget {
  const _Missing();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('The customer card')),
    body: const NoticeCard(
      title: 'That visit is not in this register',
      tone: NoticeTone.bad,
      lines: <String>[
        'Nothing is being shown, because showing a half-built card would be '
            'worse than showing none.',
      ],
    ),
  );
}
