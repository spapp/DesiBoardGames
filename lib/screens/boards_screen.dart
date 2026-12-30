import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/settings.dart';
import '../games/race/race.dart';
import '../l10n/l10n.dart';
import '../widgets/board_theme.dart';
import '../widgets/common.dart';
import '../widgets/pachisi_board.dart';

class BoardsScreen extends ConsumerWidget {
  const BoardsScreen({super.key});

  /// A few pieces under way, to show the cloth in use.
  static const _seats = [Seat.person, Seat.person, Seat.person, Seat.person];
  static const _tokens = [
    [-1, 30, 24, 80],
    [-1, 11, 83, 5],
    [-1, -1, 33, 62],
    [-1, 20, 79, 46],
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = context.words;
    final settings = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(title: Text('${words.boards} · ${words.pachisi}')),
      body: PageBody(
        children: [
          for (final look in BoardLook.values)
            _BoardTile(
              look: look,
              name: words[look.name],
              inUse: settings.board == look,
              open: settings.canUse(look),
              onTap: () => _choose(context, ref, look),
            ),
        ],
      ),
    );
  }

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    BoardLook look,
  ) async {
    final controller = ref.read(settingsProvider.notifier);
    if (ref.read(settingsProvider).canUse(look)) {
      return controller.setBoard(look);
    }
    if (await watchAd(context, ref)) await controller.unlock(look);
  }
}

class _BoardTile extends StatelessWidget {
  const _BoardTile({
    required this.look,
    required this.name,
    required this.inUse,
    required this.open,
    required this.onTap,
  });

  final BoardLook look;
  final String name;
  final bool inUse;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Hue.slateUp,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: inUse ? Hue.turmeric : Colors.transparent,
            width: 2.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: inUse ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                SizedBox(
                  width: 132,
                  child: IgnorePointer(
                    child: PachisiBoardView(
                      look: look,
                      seats: BoardsScreen._seats,
                      tokens: BoardsScreen._tokens,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: text.titleLarge),
                      const SizedBox(height: 6),
                      if (open)
                        Text(
                          inUse ? words.boardInUse : words.boardUse,
                          style: text.bodyLarge?.copyWith(
                            color: inUse ? Hue.turmeric : Hue.chalkDim,
                          ),
                        )
                      else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.play_circle_outline_rounded,
                              size: 22,
                              color: Hue.turmeric,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                words.boardWatch,
                                style: text.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
