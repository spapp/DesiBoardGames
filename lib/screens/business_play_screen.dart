import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../games/business/business_board.dart';
import '../games/business/business_engine.dart';
import '../games/business/business_session.dart';
import '../games/race/race.dart' show Seat;
import '../l10n/l10n.dart';
import '../services/ads.dart';
import '../widgets/art.dart';
import '../widgets/brass.dart';
import '../widgets/business_board.dart';
import '../widgets/common.dart';
import '../widgets/petals.dart';
import '../widgets/room.dart';
import '../widgets/scene_art.dart';
import 'business_sheets.dart';
import 'race_setup_screen.dart';

class BusinessPlayScreen extends ConsumerStatefulWidget {
  const BusinessPlayScreen({super.key});

  @override
  ConsumerState<BusinessPlayScreen> createState() => _BusinessPlayScreenState();
}

class _BusinessPlayScreenState extends ConsumerState<BusinessPlayScreen> {
  late final BusinessController _controller = ref.read(
    businessProvider.notifier,
  );
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.enter();
    });
  }

  @override
  void dispose() {
    // After this frame: a provider cannot change while widgets are removed.
    final controller = _controller;
    Future.microtask(controller.leave);
    super.dispose();
  }

  Future<void> _afterMatch(VoidCallback then) async {
    if (_leaving) return;
    _leaving = true;
    await ref.read(adsProvider).afterMatch();
    _leaving = false;
    if (mounted) then();
  }

  void _again(BusinessGame game) => _controller.begin(
    BusinessSetup(seats: game.seats, level: game.level, quick: game.quick),
  );

  Future<void> _restart(BusinessGame game) async {
    if (await confirmRestart(context) && mounted) _again(game);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(businessProvider);
    if (session == null) return const Scaffold();
    return GameRoom(
      kind: GameKind.business,
      builder: (context) => _page(context, session),
    );
  }

  Widget _page(BuildContext context, BusinessSession session) {
    final words = context.words;
    final sprites = ref.watch(sceneSpritesProvider).value;
    final sheet = sprites?.business;
    final game = session.game;
    final players = [
      for (var p = 0; p < BusinessGame.players; p++)
        if (game.seats[p] != Seat.off) p,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(words.business),
        actions: [
          if (game.quick && !session.over) _Clock(clock: _controller.clock),
          if (!session.over)
            IconButton(
              tooltip: words.restart,
              onPressed: () => _restart(game),
              icon: const Icon(Icons.refresh_rounded),
            ),
          IconButton(
            tooltip: words.rules,
            onPressed: () => context.push('/business/rules'),
            icon: const Icon(Icons.help_outline_rounded),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                // The board is as wide as the screen. What is left below it
                // holds the buttons; if that is too little they go inside.
                const names = 60.0;
                final below =
                    box.maxHeight - names - box.maxWidth / BusinessView.aspect;
                final inside = !session.over && below < 204;
                final keep = session.over ? 330 : (inside ? 58 : 204);
                final width = min(
                  min(
                    box.maxWidth,
                    (box.maxHeight - names - keep) * BusinessView.aspect,
                  ),
                  820.0,
                ).clamp(250.0, 820.0);
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Column(
                      mainAxisAlignment: inside
                          ? MainAxisAlignment.spaceEvenly
                          : MainAxisAlignment.spaceBetween,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Column(
                              children: [
                                _names(context, session, players, sheet),
                                const SizedBox(height: 6),
                                SizedBox(
                                  width: width,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      BusinessBoardView(
                                        game: game,
                                        shown: session.shown,
                                        active: session.active,
                                        rolling:
                                            session.stage ==
                                            BusinessStage.rolling,
                                        die: sprites?.die,
                                        sheet: sheet,
                                        diceUp: inside ? 2.1 : 0,
                                        onSquare: (s) =>
                                            showDeed(context, game, s),
                                      ),
                                      if (inside)
                                        _middle(context, session, width),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            Positioned.fill(
                              child: CoinFlight(
                                payments: session.payments,
                                sheet: sheet,
                                place: (p, size) => p < 0
                                    ? Offset(size.width / 2, size.height * 0.6)
                                    : Offset(
                                        size.width *
                                            (players.indexOf(p) + 0.5) /
                                            players.length,
                                        28,
                                      ),
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            4,
                            16,
                            inside ? 2 : 12,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: session.over
                                ? _result(context, session, sheet)
                                : inside
                                ? _says(context, session, small: true)
                                : _panel(context, session, below < 236),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (session.over && game.seats[game.ranking.first] == Seat.person)
            const Positioned.fill(child: Petals()),
        ],
      ),
    );
  }

  Widget _names(
    BuildContext context,
    BusinessSession session,
    List<int> players,
    ui.Image? sheet,
  ) => SizedBox(
    height: 54,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          for (final p in players)
            Expanded(
              child: _Name(
                player: p,
                computer: session.game.seats[p] == Seat.computer,
                cash: session.cash[p],
                lit: !session.over && p == session.active,
                out: session.game.ranking.contains(p) && !session.over,
                sheet: sheet,
              ),
            ),
        ],
      ),
    ),
  );

  String _name(BuildContext context, int p) => colorNames(context.words)[p];

  /// What happened, or what to do now.
  String _message(BuildContext context, BusinessSession s) {
    final words = context.words;
    final game = s.game;
    final who = _name(context, s.active);
    final note = s.note;
    String tell(String text, {int amount = 0, String b = ''}) => text
        .replaceAll('{a}', note == null ? who : _name(context, note.player))
        .replaceAll('{b}', b)
        .replaceAll('{n}', rupees(amount));
    if (note != null && (s.stage == BusinessStage.paying)) {
      final n = note.amount;
      switch (note.event) {
        case BusinessEvent.rent:
          return tell(
            words.msgRent,
            amount: n,
            b: note.to >= 0 ? _name(context, note.to) : '',
          );
        case BusinessEvent.bought:
          return tell(
            words.msgBought,
            b: words[businessBoard[s.shown[note.player]].id],
          );
        case BusinessEvent.salary:
          return tell(words.msgSalary, amount: n);
        case BusinessEvent.received:
          return tell(words.msgGets, amount: n);
        case BusinessEvent.paid:
          return tell(
            note.to >= 0 ? words['msgPaysAll'] : words.msgPays,
            amount: n,
          );
        case BusinessEvent.lockedUp:
          return tell(words.msgLocked);
        case BusinessEvent.stillLocked:
          return tell(words.msgStill);
        case BusinessEvent.freed:
          return tell(words.msgFreed);
        case BusinessEvent.rest:
          return tell(words.msgRest);
        case BusinessEvent.broke:
          return tell(words.msgBroke);
        case BusinessEvent.gotPass:
          return tell(words['msgPass']);
        case BusinessEvent.none:
          break;
      }
    }
    String plain(String text) => text.replaceAll('{a}', who);
    if (!s.personsTurn) return plain(words.msgPlaying);
    return switch (game.phase) {
      BusinessPhase.debt => words.msgDebt.replaceAll('{n}', rupees(game.debt)),
      BusinessPhase.roll when game.locked[game.turn] > 0 => words.msgDouble,
      BusinessPhase.roll when game.again => words.extraTurn,
      BusinessPhase.roll => plain(words.msgThrow),
      _ => plain(words.msgPlaying),
    };
  }

  Widget _says(
    BuildContext context,
    BusinessSession session, {
    required bool small,
  }) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: BoxConstraints(minHeight: small ? 40 : 56),
        alignment: Alignment.center,
        child: Text(
          _message(context, session),
          textAlign: TextAlign.center,
          maxLines: 3,
          style: small ? text.titleMedium : text.titleLarge,
        ),
      ),
    );
  }

  /// A choice about a city, or a surprise card; null when there is neither.
  Widget? _choice(BuildContext context, BusinessSession session) {
    final words = context.words;
    final game = session.game;
    final mine = session.personsTurn;
    final phase = game.phase;
    if (session.stage == BusinessStage.billing) {
      final visitor = session.active;
      return RentBill(
        game: game,
        visitor: visitor,
        token: BusinessTokenView(
          player: game.billTo,
          sheet: ref.watch(sceneSpritesProvider).value?.business,
        ),
        onPay: game.seats[visitor] == Seat.person
            ? _controller.settleBill
            : null,
      );
    }
    if (!session.still) return null;
    // Both kinds of decision are shown to everybody, computer's turn or not.
    if (phase == BusinessPhase.buy) {
      return DeedCard(
        square: game.place[game.turn],
        game: game,
        compact: true,
        actions: !mine
            ? null
            : [
                (words.bizLeave, _controller.pass, false),
                (
                  words.bizBuy,
                  game.cash[game.turn] >= game.here.price
                      ? _controller.buy
                      : null,
                  true,
                ),
              ],
      );
    }
    if (phase == BusinessPhase.card) {
      return SurpriseCard(
        key: ValueKey((game.nextCard, game.nextChest)),
        text: words['card${game.card}'],
        treasure: game.here.kind == SquareKind.chest,
        onOk: mine ? _controller.takeCard : null,
      );
    }
    return null;
  }

  String _bail(Words words, BusinessSession s) => s.game.passes[s.game.turn] > 0
      ? words['bizUsePass']
      : words.bizBail.replaceAll('{n}', rupees(Bank.bail));

  bool _canBail(BusinessSession s) =>
      s.personsTurn &&
      s.still &&
      s.game.phase == BusinessPhase.roll &&
      s.game.locked[s.game.turn] > 0 &&
      s.game.canPayBail;

  /// The one big button: throw the dice, or pay what is owed.
  Widget _main(BuildContext context, BusinessSession session) {
    final words = context.words;
    final game = session.game;
    return session.still && game.phase == BusinessPhase.debt
        ? FilledButton(
            onPressed: game.canPayDebt ? _controller.payDebt : null,
            child: Text('${words.bizPay} ${rupees(game.debt)}'),
          )
        : BrassButton(label: words.rollNow, onPressed: _controller.roll);
  }

  VoidCallback? _manage(BuildContext context, BusinessSession s) =>
      s.personsTurn && s.game.owned(s.game.turn).isNotEmpty
      ? () => unawaited(showProperties(context))
      : null;

  /// On short screens everything to press lies in the middle of the board.
  Widget _middle(BuildContext context, BusinessSession session, double width) {
    final words = context.words;
    final choice = _choice(context, session);
    if (choice != null) {
      return SizedBox(width: min(width - 24, 400), child: choice);
    }
    if (!session.personsTurn) return const SizedBox.shrink();
    Widget link(String label, VoidCallback? act) => Expanded(
      child: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          disabledForegroundColor: const Color(0x80FFFFFF),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: const Size(48, 48),
        ),
        onPressed: act,
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 3,
          style: const TextStyle(height: 1.15, fontSize: 14),
        ),
      ),
    );
    final middle = BusinessView.middle;
    final left = BusinessView.spot(middle.topLeft).dx * width;
    final foot = BusinessView.spot(middle.bottomCenter).dy * width;
    return Positioned(
      left: left + 8,
      right: left + 8,
      bottom: width / BusinessView.aspect - foot + 4,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _main(context, session),
          Row(
            children: [
              link(words.bizManage, _manage(context, session)),
              if (_canBail(session))
                link(_bail(words, session), _controller.payBail),
            ],
          ),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context, BusinessSession session, bool small) {
    final words = context.words;
    final choice = _choice(context, session);
    if (choice != null) return choice;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _says(context, session, small: small),
        SizedBox(height: small ? 2 : 6),
        Visibility(
          visible: session.personsTurn,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: Row(
            children: [
              SizedBox(
                width: 104,
                child: ToolButton(
                  icon: Icons.holiday_village_rounded,
                  label: words.bizManage,
                  onPressed: _manage(context, session),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _main(context, session)),
            ],
          ),
        ),
        if (_canBail(session))
          TextButton(
            onPressed: _controller.payBail,
            child: Text(_bail(words, session)),
          ),
      ],
    );
  }

  Widget _result(
    BuildContext context,
    BusinessSession session,
    ui.Image? sheet,
  ) {
    final words = context.words;
    final game = session.game;
    final first = game.ranking.first;
    final people = game.seats.where((s) => s == Seat.person).length;
    return ResultPanel(
      title: people == 1
          ? (game.seats[first] == Seat.person ? words.youWin : words.youLose)
          : words.gameOver,
      detail: Column(
        children: [
          for (final (i, p) in game.ranking.indexed)
            SizedBox(
              height: 34,
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${i + 1}.',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  SizedBox.square(
                    dimension: 34,
                    child: BusinessTokenView(player: p, sheet: sheet),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _name(context, p),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    rupees(game.worth(p)),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
        ],
      ),
      onAgain: () => _afterMatch(() => _again(game)),
      onHome: () => _afterMatch(() => context.go('/')),
      ink: roomInk(GameKind.business),
    );
  }
}

/// A player's token, colour and cash. The cash counts up or down.
class _Name extends StatelessWidget {
  const _Name({
    required this.player,
    required this.computer,
    required this.cash,
    required this.lit,
    required this.out,
    required this.sheet,
  });

  final int player;
  final bool computer;
  final int cash;
  final bool lit;
  final bool out;
  final ui.Image? sheet;

  @override
  Widget build(BuildContext context) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    final paint = playerPaints[player];
    final name = colorNames(words)[player];
    return Semantics(
      label:
          '$name, ${computer ? words.computer : words.person}, ${rupees(cash)}',
      excludeSemantics: true,
      child: Opacity(
        opacity: out ? 0.35 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.fromLTRB(2, 2, 5, 2),
          decoration: BoxDecoration(
            color: lit
                ? Color.lerp(paint.color, Colors.black, 0.35)
                : const Color(0x66041A10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: lit ? Room.brass : const Color(0x33FFF4DC),
              width: 2,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 34,
                child: BusinessTokenView(player: player, sheet: sheet),
              ),
              const SizedBox(width: 2),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          Text(
                            name,
                            style: text.bodyMedium?.copyWith(
                              height: 1.15,
                              fontSize: 13,
                            ),
                          ),
                          if (computer) ...[
                            const SizedBox(width: 3),
                            const Icon(Icons.computer_rounded, size: 13),
                          ],
                        ],
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: cash.toDouble()),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 700),
                        builder: (context, v, _) => Text(
                          rupees(v.round()),
                          style: text.titleMedium?.copyWith(
                            height: 1.15,
                            fontSize: 16,
                            color: Room.brass,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Time left in a quick match.
class _Clock extends StatelessWidget {
  const _Clock({required this.clock});

  final ValueNotifier<int> clock;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: clock,
    builder: (context, played, _) {
      final left = max(0, Bank.quickSeconds - played);
      final seconds = '${left % 60}'.padLeft(2, '0');
      return Center(
        child: Text(
          '${left ~/ 60}:$seconds',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: left < 60 ? const Color(0xFFFF9C80) : Room.brass,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      );
    },
  );
}
