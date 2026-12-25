import 'package:pawfolio/repositories/household_repository.dart';

/// A household kept in memory, where 'u1' is the user.
class FakeHousehold implements HouseholdRepository {
  FakeHousehold([List<HouseholdPerson> people = const []]) : people = [...people];

  List<HouseholdPerson> people;
  Object? failure;
  final calls = <String>[];

  void _record(String call) {
    calls.add(call);
    if (failure case final failure?) throw failure;
  }

  @override
  Future<List<HouseholdPerson>> fetchPeople() async {
    if (failure case final failure?) throw failure;
    return [...people];
  }

  @override
  Future<String> invite() async {
    _record('invitation');
    return 'ABCDEFGH';
  }

  @override
  Future<void> join(String code) async {
    _record('rejoint $code');
    people = [(userId: 'u2', firstName: 'Alix'), (userId: 'u1', firstName: 'Camille')];
  }

  @override
  Future<void> leave() async {
    _record('départ');
    people = [];
  }
}
