import 'browser.dart';
import 'formatting.dart';
import 'models/sitting.dart';

/// How many days a link can work for, as the database has it. For longer, there is the
/// household.
const longestSitting = 100;

/// What a sitter opens, in any browser. After the "#", a browser keeps it to itself: whoever
/// serves the page never sees it.
Uri sitterLink(Sitting sitting, {Browser? browser}) =>
    (browser?.address ?? webVersion).replace(fragment: '/garde/${sitting.secret}');

/// The message the link is sent with.
String sitterMessage(Sitting sitting, List<String> petNames, Uri link) =>
    'Pour t\'occuper de ${listLabel(petNames)}, '
    '${sitting.daysLabel} : les consignes, qui appeler, et de '
    'quoi cocher ce qui est fait.\n'
    'Rien à installer, ouvre ce lien :\n'
    '$link\n'
    "Garde-le pour toi : qui l'a peut ouvrir cette page.";

extension SittingDays on Sitting {
  bool isOver({DateTime? now}) => daysUntil(until, now: now) < 0;

  /// "Léa, jusqu'au 2 janv.", or "Léa, dès le 26 déc.".
  String statusLabel({DateTime? now}) => daysUntil(from, now: now) > 0
      ? '$sitter, dès le ${dayMonth(from)}'
      : "$sitter, jusqu'au ${dayMonth(until)}";

  /// "du 26 déc. au 2 janv. 2027", or "le 26 déc. 2026".
  String get daysLabel => daysUntil(until, now: from) == 0
      ? 'le ${shortDate(from)}'
      : 'du ${dayMonth(from)} au ${shortDate(until)}';
}

/// Those that aren't over, the first to begin first, among which only the ones about [petId].
List<Sitting> sittingsOf(List<Sitting> all, String petId, {DateTime? now}) => [
  for (final sitting in all)
    if (sitting.petIds.contains(petId) && !sitting.isOver(now: now)) sitting,
]..sort((a, b) => a.from.compareTo(b.from));

/// The phone numbers written in [text], to call them in one tap: "Camille, 06 12 34 56 78".
List<String> phonesIn(String text) => [
  for (final match in _phone.allMatches(text)) match[0]!.trim(),
];

/// Ten digits from 0, or up to fifteen after "+", however they are spaced.
final _phone = RegExp(r'(?<![\d+])(?:0\d(?:[ .\-\u00a0]?\d){8}|\+\d(?:[ .\-\u00a0]?\d){8,14})(?!\d)');
