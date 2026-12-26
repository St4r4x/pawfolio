import 'doses.dart';
import 'formatting.dart';
import 'models/treatment.dart';

/// What is left of a treatment is counted in: how much of it goes at a time, and its name.
/// Without a name, it is counted in doses.
typedef StockUnit = ({double perDose, String? name});

/// The unit to count in when [amount] is given at a time: tablets for "½ comprimé", ml for
/// "2,5 ml". Doses for "16 mg", since a box says how many tablets it holds, and for whatever
/// isn't an amount.
StockUnit stockUnitOf(String? amount) {
  const doses = (perDose: 1.0, name: null);
  var text = (amount ?? '').trim().toLowerCase().replaceAll('’', "'");
  for (final MapEntry(key: words, value: number) in _numbers.entries) {
    text = text.replaceFirst(words, number);
  }
  final match = _amount.firstMatch(text);
  if (match == null) return doses;
  final written = match[5]!;
  if (_notCounted.contains(written)) return doses;
  final name = _abbreviations[written] ?? written.replaceFirst(RegExp(r's$'), '');
  final (over, under) = (match[1], match[2]);
  final number = over != null && under != null
      ? int.parse(over) / int.parse(under)
      : double.parse((match[3] ?? '0').replaceAll(',', '.')) +
            (_fractions[match[4]] ?? 0) +
            (RegExp(r'\bet demie?\b').hasMatch(text) ? 0.5 : 0);
  // To the hundredth, as the database counts.
  final perDose = (number * 100).round() / 100;
  return perDose > 0 && perDose < 1000 ? (perDose: perDose, name: name) : doses;
}

/// How many "one and a half", "half of a"… are, before what [_amount] reads.
final _numbers = {
  RegExp(r"^(?:une?\s+|1\s+)?demie?[\s-]+"): '½ ',
  RegExp(r"^(?:la\s+)?moitié\s+d'une?\s+"): '½ ',
  RegExp(r"^(?:un\s+|1\s+)?quart\s+(?:de\s+|d')"): '¼ ',
  RegExp(r'^une?\s+'): '1 ',
  RegExp(r'^deux\s+'): '2 ',
  RegExp(r'^trois\s+'): '3 ',
  RegExp(r'^quatre\s+'): '4 ',
};

/// "1/2 comprimé", "1 ½ comprimé", "2,5 ml".
final _amount = RegExp(
  r"^(?:([1-9]\d?)\s*/\s*([1-9]\d?)|(?=[\d½¼¾])(\d+(?:[.,]\d+)?)?\s*([½¼¾])?)\s*(?:de\s+|d')?([a-zà-ÿœµ]+)",
);
const _fractions = {'½': 0.5, '¼': 0.25, '¾': 0.75};
const _abbreviations = {'cp': 'comprimé', 'cpr': 'comprimé', 'comp': 'comprimé', 'gél': 'gélule'};

/// What no one can tell from a box, or that isn't a unit: "1 à 2", "2 fois".
const _notCounted = {'mg', 'µg', 'mcg', 'ui', 'goutte', 'gouttes', 'à', 'x', 'fois', 'par'};

/// "6 comprimés", "1,5 comprimé", "24 ml", or "5 prises", for a treatment of which [amount]
/// is given at a time.
String quantityLabel(double quantity, String? amount) =>
    '${decimal(quantity)} ${stockName(stockUnitOf(amount), quantity)}';

/// The name of the unit alone, for as many as [quantity]: from two on, in French.
String stockName(StockUnit unit, double quantity) {
  final name = unit.name ?? 'prise';
  final isSymbol = const {'ml', 'cl', 'l', 'g', 'kg'}.contains(name);
  return quantity < 2 || isSymbol || RegExp(r'[sxz]$').hasMatch(name) ? name : '${name}s';
}

/// The quantity typed in a field, with a comma or a dot. Null when it isn't one, or more than
/// the database can hold.
double? parseQuantity(String text) {
  final quantity = double.tryParse(text.trim().replaceAll(',', '.'));
  if (quantity == null || !(quantity >= 0 && quantity < 9999.995)) return null;
  return (quantity * 100).round() / 100;
}

extension Stock on Treatment {
  /// "Il reste 6 comprimés", or null when nobody counts them.
  String? get stockLabel => switch (stock) {
    null => null,
    0 => "Il n'en reste plus",
    final left => 'Il reste ${quantityLabel(left, amount)}',
  };

  /// The first dose there isn't enough left for. Null when nobody counts, when it lasts until
  /// the end, or for longer than anyone plans ahead.
  Dose? firstMissing({DateTime? now}) {
    final left = stock;
    if (left == null) return null;
    // Two thirds of a tablet, three times, are two: 0,67 is a little more.
    final doses = (left / stockPerDose + 0.05).floor();
    return doses > _planned ? null : dosesToCome(now: now).elementAtOrNull(doses);
  }
}

/// More doses than a year has.
const _planned = 6 * 366;
