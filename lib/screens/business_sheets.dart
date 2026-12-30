import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../games/business/business_board.dart';
import '../games/business/business_engine.dart';
import '../games/business/business_session.dart';
import '../l10n/l10n.dart';
import '../widgets/art.dart';
import 'race_setup_screen.dart';

/// Colours of the eight groups, as printed on the board.
const groupColors = [
  Color(0xFF8A5A33),
  Color(0xFF2FA3D8),
  Color(0xFFE4559C),
  Color(0xFFF07F1A),
  Color(0xFFD32B2B),
  Color(0xFFE5B400),
  Color(0xFF2A9A4B),
  Color(0xFF2C4CC0),
];

/// Rupees with Indian commas: ₹1,20,000.
String rupees(int amount) {
  final digits = '${amount.abs()}';
  final sign = amount < 0 ? '-' : '';
  if (digits.length <= 3) return '$sign₹$digits';
  final last = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  parts.insert(0, rest);
  return '$sign₹${parts.join(',')},$last';
}

Color _bandOf(BoardSquare s) => switch (s.kind) {
  SquareKind.city => groupColors[s.group],
  SquareKind.hub => const Color(0xFF4F6B7D),
  SquareKind.utility => const Color(0xFF8A7A1E),
  SquareKind.card => const Color(0xFF8E2F86),
  SquareKind.chest => const Color(0xFF1C5FA8),
  SquareKind.start => const Color(0xFFC23A22),
  SquareKind.lockup => const Color(0xFF3F5470),
  SquareKind.fair => const Color(0xFF7A2C7E),
  SquareKind.caught => const Color(0xFFC26A12),
};

/// A paper card about one square, with buttons when there is a choice.
class DeedCard extends StatelessWidget {
  const DeedCard({
    super.key,
    required this.square,
    required this.game,
    this.compact = false,
    this.actions,
  });

  final int square;
  final BusinessGame game;

  /// Only the price and the rents that matter now.
  final bool compact;

  /// Label, action, and whether it is the main one.
  final List<(String, VoidCallback?, bool)>? actions;

  @override
  Widget build(BuildContext context) {
    final words = context.words;
    final theme = Theme.of(context).textTheme;
    final ink = theme.apply(bodyColor: Room.ink, displayColor: Room.ink);
    final s = businessBoard[square];
    final city = s.kind == SquareKind.city;
    final line = ink.bodyMedium?.copyWith(height: 1.3);
    Widget pair(String a, String b, {bool strong = false}) => Row(
      children: [
        Expanded(
          child: Text(
            a,
            style: strong ? line?.copyWith(fontWeight: FontWeight.w700) : line,
          ),
        ),
        const SizedBox(width: 8),
        Text(b, style: line?.copyWith(fontWeight: FontWeight.w700)),
      ],
    );
    String houses(int n) => switch (n) {
      0 => words.bizEmpty,
      1 => words['bizHouse1'],
      Bank.hotel => words.bizHotel,
      _ => words.bizHouses.replaceAll('{n}', '$n'),
    };
    final about = switch (s.kind) {
      SquareKind.city => null,
      SquareKind.hub => words['infoHub'],
      SquareKind.utility => words['infoUtility'],
      SquareKind.card => words['infoCard'],
      SquareKind.chest => words['infoChest'],
      SquareKind.start => words['infoStart'],
      SquareKind.lockup => words['infoLockup'],
      SquareKind.fair => words['infoFair'],
      SquareKind.caught => words['infoCaught'],
    };
    final owner = game.owner[square];
    return Material(
      color: Room.ivory,
      elevation: 8,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Room.brass, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: _bandOf(s),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 7, 14, 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      words[s.id],
                      style: theme.titleLarge?.copyWith(color: Colors.white),
                    ),
                  ),
                  if (s.forSale)
                    Text(
                      rupees(s.price),
                      style: theme.titleLarge?.copyWith(color: Colors.white),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
            child: Column(
              children: [
                if (about != null) Text(about, style: line),
                if (city && compact) ...[
                  pair(words.bizRent, rupees(cityRent(square, 0))),
                  pair(words.bizHotel, rupees(cityRent(square, Bank.hotel))),
                ],
                if (city && !compact) ...[
                  for (var n = 0; n <= Bank.hotel; n++)
                    pair(
                      '${words.bizRent} · ${houses(n)}',
                      rupees(cityRent(square, n)),
                      strong: owner >= 0 && game.built[square] == n,
                    ),
                  pair(words.bizHouseCost, rupees(houseCost(square))),
                ],
                if (!compact && s.forSale && owner < 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(words['infoFree'], style: line),
                  ),
                if (!compact && owner >= 0)
                  pair(
                    words.bizOwner,
                    colorNames(words)[owner] +
                        (game.pledged[square]
                            ? ' · ${words.bizMortgaged}'
                            : ''),
                  ),
                if (!compact && owner >= 0) ...[
                  if (!game.pledged[square] && s.kind != SquareKind.utility)
                    pair(
                      words['bizVisitors'],
                      rupees(game.rent(square)),
                      strong: true,
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      words[game.pledged[square] ? 'infoPledged' : 'infoRent'],
                      style: line,
                    ),
                  ),
                ],
                if (actions case final actions?)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        for (final (i, (label, act, main))
                            in actions.indexed) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(64, 48),
                                backgroundColor: main
                                    ? Room.brass
                                    : const Color(0xFFE4D3AE),
                                foregroundColor: Room.ink,
                                disabledBackgroundColor: const Color(
                                  0xFFD8CDB4,
                                ),
                              ),
                              onPressed: act,
                              child: Text(label, textAlign: TextAlign.center),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Why the rent is what it is: the houses, the whole colour, or the dice.
String rentReason(Words words, BusinessGame game, int square) {
  final s = businessBoard[square];
  final owner = game.owner[square];
  switch (s.kind) {
    case SquareKind.hub:
      final n = game
          .owned(owner)
          .where((o) => businessBoard[o].kind == SquareKind.hub)
          .length;
      return words['bizHubs'].replaceAll('{n}', '$n');
    case SquareKind.utility:
      final dice = game.dice.$1 + game.dice.$2;
      return words['bizDice']
          .replaceAll('{n}', '$dice')
          .replaceAll('{b}', '${dice == 0 ? 0 : game.rent(square) ~/ dice}');
    default:
      final built = game.built[square];
      if (built == Bank.hotel) return words.bizHotel;
      if (built == 1) return words['bizHouse1'];
      if (built > 0) return words.bizHouses.replaceAll('{n}', '$built');
      return game.ownsGroup(owner, s.group)
          ? words['bizWholeColour']
          : words.bizEmpty;
  }
}

/// The bill a visitor gets: whose place it is, why, and how much.
class RentBill extends StatelessWidget {
  const RentBill({
    super.key,
    required this.game,
    required this.visitor,
    required this.token,
    required this.onPay,
  });

  final BusinessGame game;
  final int visitor;

  /// The owner's token.
  final Widget token;

  /// Null while a computer pays.
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final words = context.words;
    final theme = Theme.of(context).textTheme;
    final ink = theme.apply(bodyColor: Room.ink, displayColor: Room.ink);
    final square = game.place[visitor];
    final s = businessBoard[square];
    final names = colorNames(words);
    return Material(
      color: Room.ivory,
      elevation: 8,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Room.brass, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: _bandOf(s),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: Text(
                '${words.bizRent} · ${words[s.id]}',
                style: theme.titleLarge?.copyWith(color: Colors.white),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 14, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    SizedBox.square(dimension: 46, child: token),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            words.msgRent
                                .replaceAll('{a}', names[visitor])
                                .replaceAll('{b}', names[game.billTo])
                                .replaceAll('{n}', rupees(game.bill)),
                            style: ink.titleMedium?.copyWith(height: 1.2),
                          ),
                          Text(
                            rentReason(words, game, square),
                            style: ink.bodyMedium?.copyWith(height: 1.3),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (onPay != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const ValueKey('pay-rent'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(64, 48),
                          backgroundColor: Room.brass,
                          foregroundColor: Room.ink,
                        ),
                        onPressed: onPay,
                        child: Text('${words.bizPay} ${rupees(game.bill)}'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A card of luck or treasure that turns over as it is drawn.
class SurpriseCard extends StatelessWidget {
  const SurpriseCard({
    super.key,
    required this.text,
    required this.treasure,
    required this.onOk,
  });

  final String text;

  /// From the treasure pack, not the luck pack.
  final bool treasure;

  /// Null while a computer is reading it.
  final VoidCallback? onOk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateY((1 - t) * 1.5),
        child: child,
      ),
      child: Material(
        color: treasure ? const Color(0xFF1C5FA8) : const Color(0xFF8E2F86),
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Room.brass, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    treasure
                        ? Icons.savings_rounded
                        : Icons.question_mark_rounded,
                    color: Room.brass,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      context.words[treasure ? 'sqChest' : 'sqCard'],
                      style: theme.titleMedium?.copyWith(color: Room.brass),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                text,
                textAlign: TextAlign.center,
                style: theme.titleMedium?.copyWith(color: Colors.white),
              ),
              if (onOk != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onOk,
                    child: Text(context.words.bizOk),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// All about the square that was tapped.
void showDeed(BuildContext context, BusinessGame game, int square) {
  unawaited(
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: SingleChildScrollView(
            child: DeedCard(square: square, game: game),
          ),
        ),
      ),
    ),
  );
}

/// The player's cities: build, sell and mortgage.
Future<void> showProperties(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: const Color(0xFF0C3A26),
  showDragHandle: true,
  isScrollControlled: true,
  constraints: BoxConstraints(
    maxWidth: 560,
    maxHeight: MediaQuery.sizeOf(context).height * 0.72,
  ),
  builder: (context) => const _Properties(),
);

class _Properties extends ConsumerWidget {
  const _Properties();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    final session = ref.watch(businessProvider);
    if (session == null) return const SizedBox.shrink();
    final game = session.game;
    final mine = game.owned(game.turn);
    final controller = ref.read(businessProvider.notifier);
    Widget button(
      String label,
      int amount,
      bool Function(int) can,
      void Function(BusinessGame g) act,
      int s,
    ) => FilledButton(
      key: ValueKey('$label-$s'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        backgroundColor: Room.brass,
        foregroundColor: Room.ink,
        disabledBackgroundColor: const Color(0x33FFF4DC),
        disabledForegroundColor: const Color(0x73FFF4DC),
        textStyle: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      onPressed: session.personsTurn && can(s)
          ? () => controller.manage(act)
          : null,
      child: Text('$label ${rupees(amount)}'),
    );
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Row(
            children: [
              Expanded(child: Text(words.bizManage, style: text.titleLarge)),
              Text(
                rupees(game.cash[game.turn]),
                style: text.titleLarge?.copyWith(color: Room.brass),
              ),
            ],
          ),
          if (game.phase == BusinessPhase.debt)
            Text(
              words.msgDebt.replaceAll('{n}', rupees(game.debt)),
              style: text.bodyLarge?.copyWith(color: const Color(0xFFFFB49C)),
            ),
          if (mine.isEmpty) Text(words.bizNothing, style: text.bodyLarge),
          for (final s in mine)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0x33000000),
                  borderRadius: BorderRadius.circular(14),
                  border: Border(
                    left: BorderSide(
                      color: _bandOf(businessBoard[s]),
                      width: 8,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              words[businessBoard[s].id],
                              style: text.titleMedium,
                            ),
                          ),
                          if (game.pledged[s])
                            Text(words.bizMortgaged, style: text.bodyMedium)
                          else if (game.built[s] == Bank.hotel)
                            const Icon(
                              Icons.apartment_rounded,
                              color: Room.brass,
                            )
                          else
                            for (var i = 0; i < game.built[s]; i++)
                              const Icon(
                                Icons.home_rounded,
                                size: 20,
                                color: Color(0xFFFF8A66),
                              ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (businessBoard[s].kind == SquareKind.city &&
                              game.built[s] < Bank.hotel &&
                              game.mayBuildIn(
                                game.turn,
                                businessBoard[s].group,
                              ))
                            button(
                              game.built[s] == Bank.hotel - 1
                                  ? words.bizHotel
                                  : words.bizBuild,
                              houseCost(s),
                              game.canBuild,
                              (g) => g.build(s),
                              s,
                            ),
                          if (game.built[s] > 0)
                            button(
                              words.bizSell,
                              houseCost(s) ~/ 2,
                              game.canSell,
                              (g) => g.sell(s),
                              s,
                            )
                          else if (game.pledged[s])
                            button(
                              words.bizRedeem,
                              BusinessGame.redeemCost(s),
                              game.canRedeem,
                              (g) => g.redeem(s),
                              s,
                            )
                          else
                            button(
                              words.bizPledge,
                              BusinessGame.pledgeValue(s),
                              game.canPledge,
                              (g) => g.pledge(s),
                              s,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
