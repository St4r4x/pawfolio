import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/pet_tag.dart';

void main() {
  test('a number is one the whole world can call', () {
    for (final (typed, number) in [
      ('06 12 34 56 78', '+33612345678'),
      ('0612345678', '+33612345678'),
      ('06.12.34.56.78', '+33612345678'),
      ('+33 6 12 34 56 78', '+33612345678'),
      ('+33 (0)6 12 34 56 78', '+33612345678'),
      ('0033 6 12 34 56 78', '+33612345678'),
      ('01 23 45 67 89', '+33123456789'),
      ('+32 470 12 34 56', '+32470123456'),
      // Overseas, a number starts with a 0 as well, but not with the same code.
      ('0690 12 34 56', '+590690123456'),
      ('0694 12 34 56', '+594694123456'),
      ('0696 12 34 56', '+596696123456'),
      ('0692 12 34 56', '+262692123456'),
      ('0639 12 34 56', '+262639123456'),
    ]) {
      expect(dialable(typed), number, reason: typed);
    }
    for (final wrong in ['', '06 12 34', '06 12 34 56 78 90', 'Camille', '3115', '00 12', '+06']) {
      expect(dialable(wrong), isNull, reason: wrong);
    }
  });

  test('a French number is read two digits at a time', () {
    expect(spelled('0612345678'), '06 12 34 56 78');
    expect(spelled('06.12.34.56.78'), '06 12 34 56 78');
    expect(spelled(' +32 470 12 34 56 '), '+32 470 12 34 56');
    expect(spelled('0612'), '0612');
  });

  test('a code only holds the number, in as few squares as it takes', () {
    final code = TagCode(tagLink('+33612345678'));
    expect(code.side, 25);
    final dark = {
      for (final (:row, :column, :length) in code.runs)
        for (var i = 0; i < length; i++) (row, column + i),
    };
    // The three corners a phone looks for, and none in the last one.
    bool corner(int top, int left) => [
      for (var i = 0; i < 7; i++) ...[
        dark.contains((top, left + i)),
        dark.contains((top + 6, left + i)),
        dark.contains((top + i, left)),
        dark.contains((top + i, left + 6)),
        dark.contains((top + 3, left + 3)),
      ],
    ].every((it) => it);
    expect(corner(0, 0), isTrue);
    expect(corner(0, 18), isTrue);
    expect(corner(18, 0), isTrue);
    expect(corner(18, 18), isFalse);
    expect(dark.length, inInclusiveRange(200, 425));
  });

  test('its corners stay clear of the edge of the tag', () {
    // From the middle of a tag that is 1 across, to a corner of the code.
    const corner = codeOnTag / 2 * 1.4142;
    final square = codeOnTag / TagCode(tagLink('+33612345678')).side;
    expect((0.5 - corner) / square, greaterThan(quietSquares - 0.2));
  });

  test('a dog and a cat wear one', () {
    Pet pet(String species, {DateTime? diedOn}) =>
        Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: species, diedOn: diedOn);
    expect([for (final it in ['dog', 'cat', 'rabbit', 'bird']) canWearTag(pet(it))], [
      true,
      true,
      false,
      false,
    ]);
    expect(canWearTag(pet('dog', diedOn: DateTime(2026))), isFalse);
  });
}
