import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/game_kind.dart';
import '../ludo/ludo_controller.dart';
import '../pachisi/pachisi_controller.dart';
import '../snakes/snakes_controller.dart';
import 'race_session.dart';

/// The race games share their screens; these pick the right one.
extension RaceGames on WidgetRef {
  RaceSession? watchRace(GameKind kind) => switch (kind) {
    GameKind.pachisi => watch(pachisiProvider),
    GameKind.snakes => watch(snakesProvider),
    _ => watch(ludoProvider),
  };

  RaceSession? readRace(GameKind kind) => switch (kind) {
    GameKind.pachisi => read(pachisiProvider),
    GameKind.snakes => read(snakesProvider),
    _ => read(ludoProvider),
  };

  RaceController race(GameKind kind) => switch (kind) {
    GameKind.pachisi => read(pachisiProvider.notifier),
    GameKind.snakes => read(snakesProvider.notifier),
    _ => read(ludoProvider.notifier),
  };
}
