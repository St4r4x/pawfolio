/// Something new for the user. [text] goes on from [title].
typedef Novelty = ({String title, String text});

typedef VersionNews = ({String version, List<Novelty> news});

/// Reads assets/nouveautes.md, the latest version first.
List<VersionNews> parseVersions(String source) => [
  for (final section in source.split(RegExp('^# ', multiLine: true)).skip(1))
    (version: section.split('\n').first.trim(), news: parseNews(section)),
];

/// The same lines, on their own or among others: CI starts the notes of a release with
/// them, see .github/workflows/ci.yml.
List<Novelty> parseNews(String source) => [
  for (final line in RegExp(r'^- \*\*(.+?)\*\*(?: :)? (.+?)\s*$', multiLine: true).allMatches(source))
    (title: line[1]!, text: '${line[2]![0].toUpperCase()}${line[2]!.substring(1)}'),
];

/// Below zero when [a] came before [b]. "1.10.0" came after "1.9.0".
int compareVersions(String a, String b) {
  List<int> numbers(String version) => [
    for (final part in version.split('+').first.split('.')) int.tryParse(part) ?? 0,
  ];
  final (first, second) = (numbers(a), numbers(b));
  for (var i = 0; i < first.length || i < second.length; i++) {
    final difference = (first.elementAtOrNull(i) ?? 0) - (second.elementAtOrNull(i) ?? 0);
    if (difference != 0) return difference;
  }
  return 0;
}
