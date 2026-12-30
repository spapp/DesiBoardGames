import '../l10n/l10n.dart';

enum GameKind {
  chess,
  carrom,
  business,
  ludo,
  pachisi,
  snakes;

  String title(Words w) => switch (this) {
    chess => w.chess,
    carrom => w['carrom'],
    business => w.business,
    ludo => w.ludo,
    pachisi => w.pachisi,
    snakes => w.snakes,
  };

  List<String> rules(Words w) => switch (this) {
    chess => w.chessRules,
    carrom => w['carromRules'].split('#'),
    business => w.businessRules,
    ludo => w.ludoRules,
    pachisi => w.pachisiRules,
    snakes => w.snakesRules,
  };
}
