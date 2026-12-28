import '../date_only.dart';

/// Somebody who looks after some pets for a while, with a link that opens their page.
class Sitting {
  const Sitting({
    required this.id,
    required this.secret,
    required this.sitter,
    required this.from,
    required this.until,
    required this.petIds,
    this.vetId,
  });

  final String id;

  /// What the link ends with. The database chooses it.
  final String secret;

  /// What the household calls them. Also what shows next to what they tick.
  final String sitter;

  /// The first and the last day.
  final DateTime from;
  final DateTime until;
  final List<String> petIds;

  /// The favorite vet they should call.
  final String? vetId;

  factory Sitting.fromJson(Map<String, dynamic> json) => Sitting(
    id: json['id'] as String,
    secret: json['secret'] as String,
    sitter: json['sitter'] as String,
    from: DateTime.parse(json['from_day'] as String),
    until: DateTime.parse(json['until_day'] as String),
    petIds: [...(json['pet_ids'] as List<dynamic>).cast<String>()],
    vetId: json['vet_id'] as String?,
  );
}

/// What can be chosen about a [Sitting].
typedef SittingPlan = ({
  String sitter,
  DateTime from,
  DateTime until,
  List<String> petIds,
  String? vetId,
});

extension SittingPlanJson on SittingPlan {
  Map<String, dynamic> toJson() => {
    'sitter': sitter,
    'from_day': dateOnly(from),
    'until_day': dateOnly(until),
    'pet_ids': petIds,
    'vet_id': vetId,
  };
}
