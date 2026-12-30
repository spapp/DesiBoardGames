import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../games/race/race.dart';
import '../games/race/race_games.dart';
import '../l10n/l10n.dart';
import '../widgets/art.dart';
import '../widgets/board_theme.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import '../widgets/room.dart';

class RaceSetupScreen extends ConsumerStatefulWidget {
  const RaceSetupScreen({super.key, required this.kind});

  /// Ludo, Pachisi or Snakes & Ladders.
  final GameKind kind;

  @override
  ConsumerState<RaceSetupScreen> createState() => _RaceSetupScreenState();
}

class _RaceSetupScreenState extends ConsumerState<RaceSetupScreen> {
  late final List<Seat> _seats = [...?ref.readRace(widget.kind)?.game.seats];

  bool get _pachisi => widget.kind == GameKind.pachisi;

  @override
  void initState() {
    super.initState();
    if (_seats.isEmpty) {
      _seats.addAll(const [Seat.person, Seat.off, Seat.computer, Seat.off]);
    }
  }

  bool get _canStart =>
      _seats.where((s) => s != Seat.off).length >= 2 &&
      _seats.contains(Seat.person);

  @override
  Widget build(BuildContext context) =>
      GameRoom(kind: widget.kind, builder: _page);

  Widget _page(BuildContext context) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    final ink = roomInk(widget.kind);
    // Laid out like the corners of the board.
    final rows = _pachisi ? const [(3, 2), (0, 1)] : const [(0, 1), (3, 2)];
    return Scaffold(
      appBar: AppBar(title: Text(widget.kind.title(words))),
      body: PageBody(
        bottom: FilledButton(
          onPressed: _canStart
              ? () {
                  ref.race(widget.kind).begin([..._seats]);
                  context.pushReplacement('/${widget.kind.name}/play');
                }
              : null,
          child: Text(words.start),
        ),
        children: [
          SizedBox(height: 8 + garlandHeight(context, widget.kind)),
          Text(words.seats, style: text.titleLarge),
          Text(
            words.seatsHint,
            style: text.bodyLarge?.copyWith(color: ink ?? Hue.chalkDim),
          ),
          const SizedBox(height: 16),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _seat(context, row.$1)),
                    const SizedBox(width: 12),
                    Expanded(child: _seat(context, row.$2)),
                  ],
                ),
              ),
            ),
          if (!_canStart)
            Text(
              words.seatsNeed,
              style: text.bodyLarge?.copyWith(color: ink ?? Hue.turmeric),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => context.push('/${widget.kind.name}/rules'),
              child: Text(words.rules),
            ),
          ),
        ],
      ),
    );
  }

  Widget _seat(BuildContext context, int player) => SeatTile(
    seat: _seats[player],
    color: colorNames(context.words)[player],
    picture: CustomPaint(painter: PawnPainter(player)),
    onTap: () => setState(
      () => _seats[player] =
          Seat.values[(_seats[player].index + 1) % Seat.values.length],
    ),
  );
}

/// One place at the table; a tap changes who sits there.
class SeatTile extends StatelessWidget {
  const SeatTile({
    super.key,
    required this.seat,
    required this.color,
    required this.picture,
    required this.onTap,
  });

  final Seat seat;
  final String color;
  final Widget picture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final words = context.words;
    final empty = seat == Seat.off;
    final what = switch (seat) {
      Seat.person => words.person,
      Seat.computer => words.computer,
      Seat.off => words.off,
    };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: empty ? const Color(0xFFC9A877) : Room.brassEdge,
        width: 2,
      ),
    );
    return Semantics(
      button: true,
      child: Material(
        color: empty ? Room.ivory : const Color(0xFFFFE08A),
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Opacity(
                  opacity: empty ? 0.35 : 1,
                  child: SizedBox.square(dimension: 52, child: picture),
                ),
                const SizedBox(height: 8),
                Text(
                  what,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: Room.ink),
                ),
                Text(
                  color,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: Room.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

List<String> colorNames(Words w) => [w.red, w.green, w.yellow, w.blue];
