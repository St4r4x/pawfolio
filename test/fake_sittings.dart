import 'package:pawfolio/doses.dart';
import 'package:pawfolio/models/moment.dart';
import 'package:pawfolio/models/sitter_sheet.dart';
import 'package:pawfolio/models/sitting.dart';
import 'package:pawfolio/repositories/sitter_repository.dart';
import 'package:pawfolio/repositories/sittings_repository.dart';

/// The links that a household gave, in memory.
class FakeSittings implements SittingsRepository {
  FakeSittings([List<Sitting> rows = const []]) : rows = [...rows];

  final List<Sitting> rows;
  Object? failure;

  void _attempt() {
    if (failure case final failure?) throw failure;
  }

  Sitting _made(String id, SittingPlan plan) => Sitting(
    id: id,
    secret: 'secret-$id',
    sitter: plan.sitter,
    from: plan.from,
    until: plan.until,
    petIds: plan.petIds,
    vetId: plan.vetId,
  );

  @override
  Future<List<Sitting>> fetchCurrent({required DateTime now}) async => [...rows];

  @override
  Future<Sitting> create(SittingPlan plan) async {
    _attempt();
    final sitting = _made('s${rows.length + 1}', plan);
    rows.add(sitting);
    return sitting;
  }

  @override
  Future<void> update(String id, SittingPlan plan) async {
    _attempt();
    rows[rows.indexWhere((row) => row.id == id)] = _made(id, plan);
  }

  @override
  Future<void> stop(String id) async {
    _attempt();
    rows.removeWhere((row) => row.id == id);
  }
}

/// What a sitter's link leads to, in memory.
class FakeSitter implements SitterRepository {
  FakeSitter(this.sheets);

  /// By the end of the link.
  final Map<String, SitterSheet> sheets;
  Object? failure;

  /// What the database answers once asked to note something.
  String? noted = 'm1';
  bool? given = true;

  /// Everything it was asked to change.
  final asked = <String>[];

  void _attempt() {
    if (failure case final failure?) throw failure;
  }

  @override
  Future<SitterSheet?> fetch(String secret) async {
    _attempt();
    return sheets[secret];
  }

  @override
  Future<String?> note(String secret, String petId, MomentKind kind) async {
    _attempt();
    asked.add('note $secret $petId ${kind.name}');
    return noted;
  }

  @override
  Future<void> forget(String secret, String momentId) async {
    _attempt();
    asked.add('forget $secret $momentId');
  }

  @override
  Future<bool?> give(String secret, String treatmentId, Dose dose) async {
    _attempt();
    asked.add('give $secret $treatmentId ${dose.day.day}/${dose.number}');
    return given;
  }

  @override
  Future<void> takeBack(String secret, String treatmentId, Dose dose) async {
    _attempt();
    asked.add('take back $secret $treatmentId ${dose.day.day}/${dose.number}');
  }
}
