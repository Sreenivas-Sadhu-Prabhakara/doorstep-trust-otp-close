/// Small pieces shared by the screens.
library;

import 'package:flutter/material.dart';

import '../domain/register.dart';
import 'theme.dart';

/// A block of plain words the app must not soften. Deliberately not collapsible
/// and not smaller than the text around it.
class NoticeCard extends StatelessWidget {
  const NoticeCard({
    required this.title,
    required this.lines,
    this.tone = NoticeTone.neutral,
    this.bullets = const <String>[],
    super.key,
  });

  final String title;
  final List<String> lines;
  final List<String> bullets;
  final NoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colour = switch (tone) {
      NoticeTone.neutral => scheme.outlineVariant,
      NoticeTone.warn => AppTheme.warn(context),
      NoticeTone.bad => scheme.error,
    };
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: colour,
          width: tone == NoticeTone.neutral ? 1 : 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: tone == NoticeTone.neutral ? scheme.onSurface : colour,
              ),
            ),
            const SizedBox(height: 6),
            for (final line in lines) ...<Widget>[
              Text(line, style: const TextStyle(fontSize: 15, height: 1.4)),
              const SizedBox(height: 6),
            ],
            for (final bullet in bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('-  ', style: TextStyle(fontSize: 15)),
                    Expanded(
                      child: Text(
                        bullet,
                        style: const TextStyle(fontSize: 15, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum NoticeTone { neutral, warn, bad }

/// Stands in for the technician's photo when there is none to show.
///
/// Deliberately loud and deliberately wordy: a card with no photo must never
/// look like a card with one, because the whole instruction to the customer is
/// "compare the photo yourself".
class PhotoMissingBox extends StatelessWidget {
  const PhotoMissingBox({required this.message, this.height = 180, super.key});

  final String message;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.error, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: scheme.error,
          ),
        ),
      ),
    );
  }
}

/// A label over a value, for the register and the card.
class Field extends StatelessWidget {
  const Field({
    required this.label,
    required this.value,
    this.big = false,
    super.key,
  });

  final String label;
  final String value;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value.isEmpty ? '(not recorded)' : value,
            style: TextStyle(
              fontSize: big ? 22 : 16,
              fontWeight: big ? FontWeight.w700 : FontWeight.w500,
              color: value.isEmpty ? scheme.onSurfaceVariant : scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// How a visit ended, shown the same way everywhere it appears.
///
/// Only [CloseOutcome.closedWithCode] gets the calm colour and the tick. The
/// other four are visibly not that, so a mismatch or a no-code close can never
/// be mistaken for a completed visit at a glance (trap 11).
class OutcomeChip extends StatelessWidget {
  const OutcomeChip(this.outcome, {this.showMeaning = false, super.key});

  final CloseOutcome outcome;
  final bool showMeaning;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = outcome.isCompletedWithCode;
    final bad =
        outcome == CloseOutcome.codeCheckedMismatch ||
        outcome == CloseOutcome.closedWithoutCode;
    final colour = done
        ? scheme.primary
        : bad
        ? scheme.error
        : AppTheme.warn(context);
    final icon = done
        ? Icons.check_circle_outline
        : bad
        ? Icons.report_gmailerrorred_outlined
        : Icons.hourglass_empty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colour, width: 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 18, color: colour),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  outcome.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colour,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showMeaning) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            outcome.meaning,
            style: const TextStyle(fontSize: 14, height: 1.4),
          ),
        ],
      ],
    );
  }
}

/// A heading inside a scroll view.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    ),
  );
}

/// Shows a problem that must not be missed, and stays until it is dismissed.
void showProblem(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 12),
        backgroundColor: Theme.of(context).colorScheme.errorContainer,
        showCloseIcon: true,
      ),
    );
}

/// Shows a plain confirmation.
void showDone(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
    );
}
