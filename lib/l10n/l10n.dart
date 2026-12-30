import 'package:flutter/widgets.dart';

import 'words.dart';

const languageNames = {
  'en': 'English',
  'hi': 'हिन्दी',
  'ta': 'தமிழ்',
  'te': 'తెలుగు',
  'kn': 'ಕನ್ನಡ',
};

/// The words for the current language: `context.words.play`.
class Words {
  const Words(this.code);

  final String code;

  String operator [](String key) =>
      appWords[code]?[key] ?? appWords['en']![key]!;

  String get appName => this['appName'];
  String get goOn => this['goOn'];
  String get pachisi => this['pachisi'];
  String get pachisiLine => this['pachisiLine'];
  String get throwNow => this['throwNow'];
  String get extraTurn => this['extraTurn'];
  String get snakes => this['snakes'];
  String get snakesLine => this['snakesLine'];
  String get onSnake => this['onSnake'];
  String get onLadder => this['onLadder'];
  String get chess => this['chess'];
  String get chessLine => this['chessLine'];
  String get white => this['white'];
  String get black => this['black'];
  String get moveWhite => this['moveWhite'];
  String get moveBlack => this['moveBlack'];
  String get check => this['check'];
  String get checkmate => this['checkmate'];
  String get stalemate => this['stalemate'];
  String get whiteWins => this['whiteWins'];
  String get blackWins => this['blackWins'];
  String get drawFifty => this['drawFifty'];
  String get drawFew => this['drawFew'];
  String get promote => this['promote'];
  String get business => this['business'];
  String get businessLine => this['businessLine'];
  String get bizLength => this['bizLength'];
  String get bizQuick => this['bizQuick'];
  String get bizFull => this['bizFull'];
  String get bizBuy => this['bizBuy'];
  String get bizLeave => this['bizLeave'];
  String get bizOk => this['bizOk'];
  String get bizPay => this['bizPay'];
  String get bizManage => this['bizManage'];
  String get bizBail => this['bizBail'];
  String get bizBuild => this['bizBuild'];
  String get bizHotel => this['bizHotel'];
  String get bizSell => this['bizSell'];
  String get bizPledge => this['bizPledge'];
  String get bizRedeem => this['bizRedeem'];
  String get bizNothing => this['bizNothing'];
  String get bizOwner => this['bizOwner'];
  String get bizPrice => this['bizPrice'];
  String get bizRent => this['bizRent'];
  String get bizEmpty => this['bizEmpty'];
  String get bizHouses => this['bizHouses'];
  String get bizHouseCost => this['bizHouseCost'];
  String get bizMortgaged => this['bizMortgaged'];
  String get bizWorth => this['bizWorth'];
  String get msgThrow => this['msgThrow'];
  String get msgPlaying => this['msgPlaying'];
  String get msgRent => this['msgRent'];
  String get msgPays => this['msgPays'];
  String get msgGets => this['msgGets'];
  String get msgSalary => this['msgSalary'];
  String get msgLocked => this['msgLocked'];
  String get msgStill => this['msgStill'];
  String get msgFreed => this['msgFreed'];
  String get msgRest => this['msgRest'];
  String get msgBroke => this['msgBroke'];
  String get msgBought => this['msgBought'];
  String get msgDebt => this['msgDebt'];
  String get msgDouble => this['msgDouble'];
  String get ludo => this['ludo'];
  String get ludoLine => this['ludoLine'];
  String get play => this['play'];
  String get resume => this['resume'];
  String get newGame => this['newGame'];
  String get rules => this['rules'];
  String get boards => this['boards'];
  String get settings => this['settings'];
  String get opponent => this['opponent'];
  String get computer => this['computer'];
  String get friend => this['friend'];
  String get playAs => this['playAs'];
  String get level => this['level'];
  String get easy => this['easy'];
  String get medium => this['medium'];
  String get hard => this['hard'];
  String get start => this['start'];
  String get thinking => this['thinking'];
  String get undo => this['undo'];
  String get restart => this['restart'];
  String get restartAsk => this['restartAsk'];
  String get cancel => this['cancel'];
  String get draw => this['draw'];
  String get drawWhy => this['drawWhy'];
  String get youWin => this['youWin'];
  String get youLose => this['youLose'];
  String get playAgain => this['playAgain'];
  String get home => this['home'];
  String get undoAsk => this['undoAsk'];
  String get undoWatch => this['undoWatch'];
  String get boardWatch => this['boardWatch'];
  String get noAd => this['noAd'];
  String get boardInUse => this['boardInUse'];
  String get boardUse => this['boardUse'];
  String get stone => this['stone'];
  String get earth => this['earth'];
  String get leaf => this['leaf'];
  String get indigo => this['indigo'];
  String get red => this['red'];
  String get green => this['green'];
  String get yellow => this['yellow'];
  String get blue => this['blue'];
  String get person => this['person'];
  String get off => this['off'];
  String get seats => this['seats'];
  String get seatsHint => this['seatsHint'];
  String get seatsNeed => this['seatsNeed'];
  String get rollNow => this['rollNow'];
  String get pickToken => this['pickToken'];
  String get threeSixes => this['threeSixes'];
  String get noMove => this['noMove'];
  String get gameOver => this['gameOver'];
  String get language => this['language'];
  String get sound => this['sound'];
  String get vibration => this['vibration'];
  String get removeAds => this['removeAds'];
  String get removeAdsLine => this['removeAdsLine'];
  String get notOnSale => this['notOnSale'];
  String get restore => this['restore'];
  String get adFree => this['adFree'];
  String get record => this['record'];
  String get privacy => this['privacy'];
  List<String> get pachisiRules => this['pachisiRules'].split('#');
  List<String> get snakesRules => this['snakesRules'].split('#');
  List<String> get businessRules => this['businessRules'].split('#');
  List<String> get chessRules => this['chessRules'].split('#');

  /// Pawn, knight, bishop, rook, queen, king.
  List<String> get pieces => this['pieces'].split('#');
  List<String> get ludoRules => this['ludoRules'].split('#');
}

extension WordsOnContext on BuildContext {
  Words get words => Words(Localizations.localeOf(this).languageCode);
}
