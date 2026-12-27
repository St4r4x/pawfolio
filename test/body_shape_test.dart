import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/models/pet.dart';

Pet _pet(String species, {DateTime? diedOn}) =>
    Pet(id: 'p1', ownerId: 'u1', name: 'Mia', species: species, diedOn: diedOn);

void main() {
  test('is only for those whose ribs can be felt', () {
    expect([for (final species in speciesLabels.keys) if (hasBodyShape(_pet(species))) species], [
      'dog',
      'cat',
      'rabbit',
    ]);
    expect(hasBodyShape(_pet('cat', diedOn: DateTime(2026))), isFalse);
  });

  test('every shape has its own signs, for each of them', () {
    for (final species in ['dog', 'cat', 'rabbit']) {
      final signs = {for (final shape in BodyShape.values) signsOf(shape, species)};
      expect(signs, hasLength(BodyShape.values.length));
    }
    // What owners of cats take for fat, and what makes them ill.
    expect(signsOf(BodyShape.ideal, 'cat'), contains('peau qui pend'));
    expect(adviceFor(BodyShape.round, _pet('cat')), contains('peut tomber malade'));
  });

  test('leads to the vet, unless all is well', () {
    for (final species in ['dog', 'cat', 'rabbit']) {
      expect(adviceFor(BodyShape.ideal, _pet(species)), isNull);
      expect(adviceFor(BodyShape.thin, _pet(species)), contains('véto'));
      expect(adviceFor(BodyShape.round, _pet(species)), contains('véto'));
    }
  });

  test('is read with its date, or not at all', () {
    Pet read(Object? shape, Object? on) => Pet.fromJson({
      'id': 'p1',
      'owner_id': 'u1',
      'name': 'Mia',
      'species': 'cat',
      'body_shape': shape,
      'body_shape_on': on,
    });

    final check = read('round', '2026-12-03').bodyCheck;
    expect(check, (shape: BodyShape.round, on: DateTime(2026, 12, 3)));
    expect(checkLabel(check!), 'Trop rond, le 3 déc. 2026');
    // From a newer version of the app, or from the time before.
    expect(read('muscular', '2026-12-03').bodyCheck, isNull);
    expect(read(null, null).bodyCheck, isNull);
  });
}
