import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../games/carrom/carrom_ai.dart';
import '../games/carrom/carrom_engine.dart';
import '../games/carrom/carrom_physics.dart';
import '../games/carrom/carrom_session.dart';
import '../l10n/l10n.dart';
import '../widgets/carrom_board.dart';
import '../widgets/common.dart';
import '../widgets/room.dart';
import '../widgets/scene_art.dart';

class CarromSetupScreen extends ConsumerStatefulWidget {
  const CarromSetupScreen({super.key});

  @override
  ConsumerState<CarromSetupScreen> createState() => _CarromSetupScreenState();
}

class _CarromSetupScreenState extends ConsumerState<CarromSetupScreen> {
  late CarromSetup _setup =
      ref.read(carromProvider)?.setup ?? const CarromSetup();

  @override
  Widget build(BuildContext context) =>
      GameRoom(kind: GameKind.carrom, builder: _page);

  Widget _page(BuildContext context) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    final sheet = ref.watch(sceneSpritesProvider).value?.carrom;
    Widget coin(int piece) => CarromPieceView(piece: piece, sheet: sheet);
    return Scaffold(
      appBar: AppBar(title: Text(words['carrom'])),
      body: PageBody(
        bottom: FilledButton(
          onPressed: () {
            ref.read(carromProvider.notifier).begin(_setup.copyWith(first: 0));
            context.pushReplacement('/carrom/play');
          },
          child: Text(words.start),
        ),
        children: [
          const SizedBox(height: 8),
          Choice<CarromMode>(
            title: words['crMode'],
            value: _setup.mode,
            options: {
              CarromMode.classic: (words['crClassic'], coin(Piece.queen)),
              CarromMode.points: (words['crPoints'], coin(0)),
              CarromMode.pool: (words['crPool'], coin(9)),
            },
            onChanged: (v) => setState(() => _setup = _setup.copyWith(mode: v)),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Text(
              words[switch (_setup.mode) {
                CarromMode.classic => 'crClassicLine',
                CarromMode.points => 'crPointsLine',
                CarromMode.pool => 'crPoolLine',
              }],
              style: text.bodyLarge,
            ),
          ),
          Choice<bool>(
            title: words.opponent,
            value: _setup.computer,
            options: {
              true: (words.computer, null),
              false: (words.friend, null),
            },
            onChanged: (v) =>
                setState(() => _setup = _setup.copyWith(computer: v)),
          ),
          if (_setup.computer)
            Choice<CarromLevel>(
              title: words.level,
              value: _setup.level,
              options: {
                CarromLevel.easy: (words.easy, null),
                CarromLevel.medium: (words.medium, null),
                CarromLevel.hard: (words.hard, null),
              },
              onChanged: (v) =>
                  setState(() => _setup = _setup.copyWith(level: v)),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.menu_book_rounded),
              onPressed: () => context.push('/carrom/rules'),
              label: Text(words.rules),
            ),
          ),
        ],
      ),
    );
  }
}
