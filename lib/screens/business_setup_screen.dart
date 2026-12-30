import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../app/store.dart';
import '../games/business/business_engine.dart';
import '../games/business/business_session.dart';
import '../games/race/race.dart' show Seat;
import '../l10n/l10n.dart';
import '../widgets/business_board.dart';
import '../widgets/common.dart';
import '../widgets/room.dart';
import '../widgets/scene_art.dart';
import 'business_book_screen.dart';
import 'race_setup_screen.dart';

class BusinessSetupScreen extends ConsumerStatefulWidget {
  const BusinessSetupScreen({super.key});

  @override
  ConsumerState<BusinessSetupScreen> createState() =>
      _BusinessSetupScreenState();
}

class _BusinessSetupScreenState extends ConsumerState<BusinessSetupScreen> {
  late final BusinessGame? _last = ref.read(businessProvider)?.game;
  late final List<Seat> _seats = [
    ...?_last?.seats,
    if (_last == null) ...const BusinessSetup().seats,
  ];
  late BusinessLevel _level = _last?.level ?? BusinessLevel.medium;
  late bool _quick = _last?.quick ?? true;

  bool get _canStart =>
      _seats.where((s) => s != Seat.off).length >= 2 &&
      _seats.contains(Seat.person);

  /// The rulebook comes first, unless the player has switched that off.
  Future<void> _start() async {
    if (!ref.read(storeProvider).flag(skipBookKey)) {
      final ready = await context.push<bool>('/business/book');
      if (ready != true || !mounted) return;
    }
    ref
        .read(businessProvider.notifier)
        .begin(BusinessSetup(seats: [..._seats], level: _level, quick: _quick));
    context.pushReplacement('/business/play');
  }

  @override
  Widget build(BuildContext context) =>
      GameRoom(kind: GameKind.business, builder: _page);

  Widget _page(BuildContext context) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    final sheet = ref.watch(sceneSpritesProvider).value?.business;
    return Scaffold(
      appBar: AppBar(title: Text(words.business)),
      body: PageBody(
        bottom: FilledButton(
          onPressed: _canStart ? _start : null,
          child: Text(words.start),
        ),
        children: [
          const SizedBox(height: 8),
          Text(words.seats, style: text.titleLarge),
          Text(words.seatsHint, style: text.bodyLarge),
          const SizedBox(height: 12),
          for (final row in const [(0, 1), (3, 2)])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, p) in [row.$1, row.$2].indexed) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(
                        child: SeatTile(
                          seat: _seats[p],
                          color: colorNames(words)[p],
                          picture: BusinessTokenView(player: p, sheet: sheet),
                          onTap: () => setState(
                            () => _seats[p] =
                                Seat.values[(_seats[p].index + 1) %
                                    Seat.values.length],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (!_canStart) Text(words.seatsNeed, style: text.bodyLarge),
          const SizedBox(height: 8),
          Choice<bool>(
            title: words.bizLength,
            value: _quick,
            options: {
              true: (words.bizQuick, null),
              false: (words.bizFull, null),
            },
            onChanged: (v) => setState(() => _quick = v),
          ),
          if (_seats.contains(Seat.computer))
            Choice<BusinessLevel>(
              title: words.level,
              value: _level,
              options: {
                BusinessLevel.easy: (words.easy, null),
                BusinessLevel.medium: (words.medium, null),
                BusinessLevel.hard: (words.hard, null),
              },
              onChanged: (v) => setState(() => _level = v),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.menu_book_rounded),
              onPressed: () => context.push('/business/rules'),
              label: Text(words['bookTitle']),
            ),
          ),
        ],
      ),
    );
  }
}
