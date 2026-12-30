import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../services/ads.dart';
import 'art.dart';
import 'board_theme.dart';

/// Keeps content readable on tablets and clear of the edges.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.bottom});

  final List<Widget> children;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    // With no button below, the list runs to the edge of the screen.
    final edge = bottom == null ? MediaQuery.paddingOf(context).bottom : 0.0;
    return SafeArea(
      bottom: bottom != null,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + edge),
                  children: children,
                ),
              ),
              if (bottom != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: SizedBox(width: double.infinity, child: bottom),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A question with a row of answers, one of them chosen.
class Choice<T> extends StatelessWidget {
  const Choice({
    super.key,
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final Map<T, (String, Widget?)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.bodyLarge?.copyWith(color: Hue.chalkDim)),
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, entry) in options.entries.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: _option(context, entry)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _option(BuildContext context, MapEntry<T, (String, Widget?)> entry) {
    final chosen = entry.key == value;
    final (label, picture) = entry.value;
    final name = Text(
      label,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontSize: 16.5, color: chosen ? Hue.night : Hue.chalk),
    );
    return Semantics(
      button: true,
      selected: chosen,
      child: Material(
        color: chosen ? Hue.turmeric : Hue.slateUp,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onChanged(entry.key),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (picture != null) ...[
                  SizedBox.square(dimension: 64, child: picture),
                  const SizedBox(height: 6),
                ],
                // Under a picture the name stays on one line: long Tamil words
                // would otherwise break in the middle.
                if (picture != null)
                  FittedBox(fit: BoxFit.scaleDown, child: name)
                else
                  name,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Plays a rewarded ad and says so if none could be shown.
Future<bool> watchAd(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final words = context.words;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  final navigator = Navigator.of(context, rootNavigator: true);
  final earned = await ref.read(adsProvider).watchForReward();
  if (navigator.mounted) navigator.pop();
  if (!earned) {
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(words.noAd)));
  }
  return earned;
}

Future<bool> confirmRestart(BuildContext context) async {
  final words = context.words;
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(
        words.restartAsk,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(words.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(words.restart),
        ),
      ],
    ),
  );
  return yes ?? false;
}

/// Icon over a word, for the row under a board.
class ToolButton extends StatelessWidget {
  const ToolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.badge,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    final picture = Icon(
      icon,
      size: 26,
      color: on ? Hue.chalk : const Color(0x73F5EFE2),
    );
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge != null && on)
              Badge(
                label: Text(badge!),
                backgroundColor: Hue.turmeric,
                textColor: Hue.night,
                child: picture,
              )
            else
              picture,
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: on ? Hue.chalk : const Color(0x73F5EFE2),
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The result of a match with what to do next.
class ResultPanel extends StatelessWidget {
  const ResultPanel({
    super.key,
    required this.title,
    required this.detail,
    required this.onAgain,
    required this.onHome,
    this.ink,
  });

  final String title;
  final Widget detail;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  /// Text colour inside a game's own room; null keeps the first design.
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final words = context.words;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineLarge
              ?.copyWith(color: ink ?? Hue.turmeric),
        ),
        const SizedBox(height: 4),
        detail,
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ink == null ? Hue.slateUp : Room.teak,
                  foregroundColor: Hue.chalk,
                ),
                onPressed: onHome,
                child: Text(words.home, textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: onAgain,
                child: Text(words.playAgain, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
