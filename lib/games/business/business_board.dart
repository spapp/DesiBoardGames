/// The board of Business: 36 squares, walked in order from Start.
/// Pure Dart, no Flutter.
library;

enum SquareKind {
  start,
  city,
  hub,
  utility,

  /// Turn up a card of luck: travel, fines and surprises.
  card,

  /// Turn up a card of the treasure pack: family, savings and taxes.
  chest,

  /// Only visiting, unless a player was sent here.
  lockup,

  /// The fair: rest, nothing to pay.
  fair,

  /// Caught without a ticket: go to the lock-up.
  caught,
}

class BoardSquare {
  const BoardSquare(
    this.kind,
    this.id,
    this.code, {
    this.price = 0,
    this.group = -1,
  });

  final SquareKind kind;

  /// The word that names it, in `appWords`.
  final String id;

  /// Three letters, as printed on the board.
  final String code;
  final int price;

  /// Colour group of a city, 0 to 7, cheapest first.
  final int group;

  bool get forSale => price > 0;
}

/// Amounts are in rupees of play money. It can never be bought or won.
abstract final class Bank {
  static const purse = 15000;
  static const salary = 2000;
  static const bail = 500;

  /// From this round on, Start pays nothing, so a match comes to an end.
  static const lastSalaryRound = 20;

  /// A quick match ends after the round in which this time runs out.
  static const quickSeconds = 30 * 60;

  /// A city can hold three houses and then a hotel.
  static const hotel = 4;
}

const businessBoard = [
  BoardSquare(SquareKind.start, 'sqStart', 'START'),
  BoardSquare(SquareKind.city, 'patna', 'PAT', price: 600, group: 0),
  BoardSquare(SquareKind.chest, 'sqChest', '!'),
  BoardSquare(SquareKind.city, 'ranchi', 'RAN', price: 800, group: 0),
  BoardSquare(SquareKind.hub, 'busStand', 'BUS', price: 2000),
  BoardSquare(SquareKind.city, 'bhubaneswar', 'BBI', price: 1000, group: 1),
  BoardSquare(SquareKind.utility, 'solarPower', 'SOLAR', price: 1500),
  BoardSquare(SquareKind.city, 'raipur', 'RPR', price: 1000, group: 1),
  BoardSquare(SquareKind.city, 'guwahati', 'GAU', price: 1200, group: 1),
  BoardSquare(SquareKind.lockup, 'sqLockup', 'LOCK-UP'),
  BoardSquare(SquareKind.city, 'bhopal', 'BHO', price: 1400, group: 2),
  BoardSquare(SquareKind.city, 'indore', 'IND', price: 1400, group: 2),
  BoardSquare(SquareKind.city, 'nagpur', 'NAG', price: 1600, group: 2),
  BoardSquare(SquareKind.hub, 'railway', 'RAIL', price: 2000),
  BoardSquare(SquareKind.city, 'lucknow', 'LKO', price: 1800, group: 3),
  BoardSquare(SquareKind.card, 'sqCard', '?'),
  BoardSquare(SquareKind.city, 'amritsar', 'ATQ', price: 1800, group: 3),
  BoardSquare(SquareKind.city, 'surat', 'SRT', price: 2000, group: 3),
  BoardSquare(SquareKind.fair, 'sqFair', 'FAIR'),
  BoardSquare(SquareKind.city, 'jaipur', 'JAI', price: 2200, group: 4),
  BoardSquare(SquareKind.city, 'kochi', 'COK', price: 2200, group: 4),
  BoardSquare(SquareKind.chest, 'sqChest', '!'),
  BoardSquare(SquareKind.city, 'goa', 'GOA', price: 2400, group: 4),
  BoardSquare(SquareKind.hub, 'port', 'PORT', price: 2000),
  BoardSquare(SquareKind.city, 'ahmedabad', 'AMD', price: 2600, group: 5),
  BoardSquare(SquareKind.city, 'pune', 'PUN', price: 2600, group: 5),
  BoardSquare(SquareKind.city, 'kolkata', 'KOL', price: 2800, group: 5),
  BoardSquare(SquareKind.caught, 'sqCaught', 'CAUGHT'),
  BoardSquare(SquareKind.city, 'chennai', 'CHE', price: 3000, group: 6),
  BoardSquare(SquareKind.city, 'hyderabad', 'HYD', price: 3000, group: 6),
  BoardSquare(SquareKind.utility, 'mobileNetwork', 'NET', price: 1500),
  BoardSquare(SquareKind.city, 'bengaluru', 'BLR', price: 3200, group: 6),
  BoardSquare(SquareKind.hub, 'airport', 'AIR', price: 2000),
  BoardSquare(SquareKind.city, 'delhi', 'DEL', price: 3500, group: 7),
  BoardSquare(SquareKind.card, 'sqCard', '?'),
  BoardSquare(SquareKind.city, 'mumbai', 'MUM', price: 4000, group: 7),
];

const lockupSquare = 9;

/// Squares of each colour group.
final businessGroups = [
  for (var g = 0; g < 8; g++)
    [
      for (final (i, s) in businessBoard.indexed)
        if (s.group == g) i,
    ],
];

/// Rent of a city with 0 to 4 buildings (4 is a hotel).
int cityRent(int square, int built) {
  const times = [1, 5, 14, 28, 40];
  final s = businessBoard[square];
  // Dearer cities also ask a larger share.
  final base = (s.price * (60 + s.group * 5) / 1000 / 10).round() * 10;
  return base * times[built];
}

/// What one house, or the hotel after three, costs in that city.
int houseCost(int square) => 500 * (businessBoard[square].group ~/ 2 + 1);

/// What a card tells the player to do. The words are `card0` to `card23`.
enum CardDeed {
  money,
  fromEach,
  toEach,
  repairs,

  /// An amount for each place owned.
  tax,
  toStart,
  toGoa,

  /// On to the next station, port or airport.
  toHub,
  back,
  lockup,

  /// Kept until it is needed: leaves the lock-up without paying.
  pass,
}

const businessCards = [
  (CardDeed.money, 1000),
  (CardDeed.money, 1500),
  (CardDeed.money, 500),
  (CardDeed.money, 2000),
  (CardDeed.fromEach, 200),
  (CardDeed.money, -500),
  (CardDeed.money, -1500),
  (CardDeed.money, -1000),
  (CardDeed.repairs, 250),
  (CardDeed.toStart, 0),
  (CardDeed.toGoa, 22),
  (CardDeed.back, 3),
  (CardDeed.lockup, 0),
  (CardDeed.toEach, 200),
  (CardDeed.money, -500),
  (CardDeed.money, -1000),
  (CardDeed.pass, 0),
  (CardDeed.toHub, 0),
  (CardDeed.tax, 200),
  (CardDeed.money, 800),
  (CardDeed.money, -1000),
  (CardDeed.money, 1000),
  (CardDeed.money, -500),
  (CardDeed.money, 1200),
];

/// The two packs, as numbers of [businessCards]. As in the game on paper, a
/// card goes back under its own pack after use.
const luckPack = [0, 2, 3, 5, 9, 10, 11, 12, 14, 15, 16, 17];
const chestPack = [1, 4, 6, 7, 8, 13, 18, 19, 20, 21, 22, 23];
