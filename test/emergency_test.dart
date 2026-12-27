import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/emergency.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/vets/vet_clinic.dart';

FavoriteVet _vet({
  String id = '1',
  String? phone = '01',
  String? onCall,
  String? hours,
  bool isMain = false,
}) => FavoriteVet(
  id: id,
  isMain: isMain,
  clinic: VetClinic(
    id: 'node/$id',
    name: 'Véto $id',
    phone: phone,
    onCallPhone: onCall,
    hours: hours,
  ),
);

void main() {
  const weekdays = 'Mo-Fr 08:00-19:00';
  final tuesday = DateTime(2026, 12, 15, 15);
  final tuesdayNight = DateTime(2026, 12, 15, 23);

  List<String> phones(FavoriteVet? vet, DateTime now) => [
    for (final call in emergencyCalls(vet, now)) call.phone,
  ];

  test('the right number comes first, whatever the hour', () {
    final both = _vet(onCall: '06', hours: weekdays);
    expect(phones(both, tuesday), ['01', '06', '3115']);
    expect(phones(both, tuesdayNight), ['06', '3115', '01']);

    // Closed, but nothing better is known: its answering machine often tells who is on duty.
    final alone = _vet(hours: weekdays);
    expect(phones(alone, tuesday), ['01', '3115']);
    expect(phones(alone, tuesdayNight), ['01', '3115']);

    // Hours that are not known are not guessed.
    expect(phones(_vet(onCall: '06'), tuesdayNight), ['01', '06', '3115']);
    expect(phones(_vet(phone: null, onCall: '06', hours: weekdays), tuesday), ['06', '3115']);
    expect(phones(_vet(phone: null), tuesday), ['3115']);
    expect(phones(null, tuesday), ['3115']);
  });

  test('says how to get the number for emergencies only when it would help', () {
    String? hint(FavoriteVet vet, DateTime now) => emergencyCalls(vet, now).first.hint;
    expect(hint(_vet(hours: weekdays), tuesday), isNull);
    expect(hint(_vet(hours: weekdays), tuesdayNight), contains('son répondeur'));
    expect(hint(_vet(), tuesday), contains('son répondeur'));
    expect(hint(_vet(onCall: '06'), tuesday), isNull);
  });

  test('the vet to call is the main one, or the first that can be reached', () {
    final silent = _vet(id: 'silent', phone: null);
    final near = _vet(id: 'near');
    final main = _vet(id: 'main', isMain: true);
    expect(emergencyVet([near, main])?.id, 'main');
    expect(emergencyVet([silent, near])?.id, 'near');
    expect(emergencyVet([silent])?.id, 'silent');
    expect(emergencyVet([]), isNull);

    expect(otherVets([near, main]).map((vet) => vet.id), ['near']);
    expect(otherVets([near]), isEmpty);
  });
}
