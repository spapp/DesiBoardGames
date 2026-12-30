import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../app/store.dart';
import '../l10n/l10n.dart';
import '../widgets/art.dart';
import '../widgets/business_board.dart';
import '../widgets/common.dart';
import '../widgets/room.dart';
import '../widgets/scene_art.dart';

/// Set when the player does not want the rulebook before every match.
const skipBookKey = 'business.skipBook';

/// The rulebook of Business: the key points on top, all the rules below.
/// Before a match it has a Start button and answers true when it is pressed.
class BusinessBookScreen extends ConsumerStatefulWidget {
  const BusinessBookScreen({super.key, this.starts = false});

  final bool starts;

  @override
  ConsumerState<BusinessBookScreen> createState() => _BusinessBookScreenState();
}

class _BusinessBookScreenState extends ConsumerState<BusinessBookScreen> {
  static const _points = 8;
  late bool _skip = ref.read(storeProvider).flag(skipBookKey);

  @override
  Widget build(BuildContext context) =>
      GameRoom(kind: GameKind.business, builder: _page);

  Widget _page(BuildContext context) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    final ink = text.apply(bodyColor: Room.ink, displayColor: Room.ink);
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('${words.business} · ${words['bookTitle']}'),
        ),
      ),
      body: PageBody(
        bottom: widget.starts ? _start(context) : null,
        children: [
          Material(
            color: Room.ivory,
            elevation: 6,
            shadowColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Room.brass, width: 2),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(words['bookKey'], style: ink.titleLarge),
                  const SizedBox(height: 4),
                  for (var i = 0; i < _points; i++) _point(i, ink, words),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(words['bookAll'], style: text.titleLarge),
          for (final (i, rule) in GameKind.business.rules(words).indexed)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 34,
                    child: Text(
                      '${i + 1}.',
                      style: text.titleMedium?.copyWith(color: Room.brass),
                    ),
                  ),
                  Expanded(child: Text(rule, style: text.bodyLarge)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _point(int i, TextTheme ink, Words words) {
    final [title, line] = words['bookPoint$i'].split('#');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox.square(dimension: 46, child: _picture(i)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ink.titleMedium?.copyWith(height: 1.25)),
                Text(line, style: ink.bodyMedium?.copyWith(height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Things from the board itself, or a sign where there is none.
  Widget _picture(int i) {
    Widget sign(IconData icon, Color color) => DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: Room.brass, size: 28),
    );
    return switch (i) {
      0 => sign(Icons.emoji_events_rounded, const Color(0xFF0C5A3A)),
      1 => const BusinessThing(thing: BusinessThings.dice),
      2 => sign(Icons.location_city_rounded, const Color(0xFF0C5A3A)),
      3 => const BusinessThing(thing: BusinessThings.coin),
      4 => sign(Icons.holiday_village_rounded, const Color(0xFFB4501A)),
      5 => sign(Icons.question_mark_rounded, const Color(0xFF8E2F86)),
      6 => sign(Icons.account_balance_rounded, const Color(0xFF1C5FA8)),
      _ => sign(Icons.sell_rounded, const Color(0xFFC23A22)),
    };
  }

  Widget _start(BuildContext context) {
    final words = context.words;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          value: _skip,
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: Room.brass,
          checkColor: Room.ink,
          title: Text(
            words['bookSkip'],
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          onChanged: (v) {
            setState(() => _skip = v ?? false);
            unawaited(ref.read(storeProvider).setFlag(skipBookKey, _skip));
          },
        ),
        FilledButton(
          onPressed: () => context.pop(true),
          child: Text(words.start),
        ),
      ],
    );
  }
}

/// Small things of the board, for the rulebook.
enum BusinessThings {
  dice(5, 1, 8.8, 0.72),
  coin(BusinessArt.coin, 0, 22, 0.68);

  const BusinessThings(this.column, this.row, this.size, this.foot);

  final int column;
  final int row;

  /// Width of a whole board at this scale, and how far down the thing stands.
  final double size;
  final double foot;
}

class BusinessThing extends ConsumerWidget {
  const BusinessThing({super.key, required this.thing});

  final BusinessThings thing;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CustomPaint(
    painter: _ThingPainter(
      thing,
      ref.watch(sceneSpritesProvider).value?.business,
    ),
  );
}

class _ThingPainter extends CustomPainter {
  const _ThingPainter(this.thing, this.sheet);

  final BusinessThings thing;
  final ui.Image? sheet;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = this.sheet;
    if (sheet == null) return;
    BusinessArt.paint(
      canvas,
      sheet,
      thing.column,
      thing.row,
      Offset(size.width / 2, size.height * thing.foot),
      size.shortestSide * thing.size,
    );
  }

  @override
  bool shouldRepaint(_ThingPainter old) =>
      old.thing != thing || old.sheet != sheet;
}
