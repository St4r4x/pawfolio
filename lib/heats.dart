import 'formatting.dart';
import 'models/heat.dart';
import 'models/pet.dart';

/// Whether there may be something to note: a female dog or cat, unless it is known to be
/// neutered. Other species show nothing, or are never out of it.
bool canBeInHeat(Pet pet) =>
    const {'dog', 'cat'}.contains(pet.species) && pet.sex == 'female' && pet.neutered != true;

/// Two to three weeks for a dog, less for a cat. Longer than that, it is over and nobody
/// said so.
const _longest = 28;

/// How long after one an infected womb usually shows: an emergency.
const _watched = 60;

/// The bitch's average, from one start to the next. Hers can be from 4 months to over a
/// year: it only holds until there are two to count from.
const _usualGap = 7 * 30;

/// Shorter, it is the same one noted twice. Longer, one was missed in between.
const _shortestGap = 75;
const _longestGap = 550;

extension HeatDates on Heat {
  bool isUnderWay({DateTime? now}) {
    final days = -daysUntil(startedOn, now: now);
    return endedOn == null && days >= 0 && days < _longest;
  }

  /// Whether it is over, but recent enough for its owner to keep an eye on her.
  bool isRecent({DateTime? now}) {
    if (isUnderWay(now: now)) return false;
    final since = -daysUntil(endedOn ?? startedOn, now: now);
    return since >= 0 && since <= _watched;
  }

  /// "18 jours", both ends included. Null without an end.
  String? get lengthLabel => switch (endedOn) {
    null => null,
    final end => switch (daysUntil(end, now: startedOn) + 1) {
      1 => '1 jour',
      final days => '$days jours',
    },
  };

  /// "du 3 juin au 21 juin 2026", or "à partir du 3 juin 2026"
  String periodLabel({DateTime? now}) => switch (endedOn) {
    null when isUnderWay(now: now) => 'depuis le ${shortDate(startedOn)}',
    null => 'à partir du ${shortDate(startedOn)}',
    final end when daysUntil(end, now: startedOn) == 0 => 'le ${shortDate(end)}',
    final end when end.year == startedOn.year => 'du ${dayMonth(startedOn)} au ${shortDate(end)}',
    final end => 'du ${shortDate(startedOn)} au ${shortDate(end)}',
  };
}

/// Days between the start of one and the start of the next, the latest first.
List<int> _gaps(List<Heat> heats) {
  final starts = [for (final heat in heats) heat.startedOn]..sort((a, b) => b.compareTo(a));
  return [
    for (var i = 1; i < starts.length; i++)
      if (daysUntil(starts[i - 1], now: starts[i]) case final days
          when days >= _shortestGap && days <= _longestGap)
        days,
  ];
}

/// When a dog's next one should start, give or take a month, and [from] how many of her own
/// that was worked out. Null without any, or once they have been overdue for so long that
/// some were probably not noted.
///
/// Not for a cat: she is in heat again every two or three weeks for half of the year.
({DateTime around, int gap, int from})? nextHeat(List<Heat> heats, {DateTime? now}) {
  if (heats.isEmpty) return null;
  final last = heats.map((heat) => heat.startedOn).reduce((a, b) => a.isAfter(b) ? a : b);
  // It changes with age: the last ones say more.
  final gaps = _gaps(heats).take(3).toList();
  final gap = gaps.isEmpty ? _usualGap : (gaps.reduce((a, b) => a + b) / gaps.length).round();
  final around = DateTime(last.year, last.month, last.day + gap);
  return -daysUntil(around, now: now) > gap ? null : (around: around, gap: gap, from: gaps.length);
}

/// "vers juillet 2027", "ce mois-ci" or "depuis novembre 2026": no more precise than what is
/// known.
String aroundLabel(DateTime date, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final months = (date.year - today.year) * 12 + date.month - today.month;
  return switch (months) {
    0 => 'ce mois-ci',
    < 0 => 'depuis ${monthLabel(date)}',
    _ => 'vers ${monthLabel(date)}',
  };
}

/// "7 mois", from a number of days.
String gapLabel(int days) => '${(days / 30.4).round()} mois';
