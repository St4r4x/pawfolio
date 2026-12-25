import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/data/breeds.dart';

void main() {
  test('breedsForSpecies returns dog breeds for dog', () {
    expect(breedsForSpecies('dog'), contains('Labrador'));
  });

  test('breedsForSpecies returns cat breeds for cat', () {
    expect(breedsForSpecies('cat'), contains('Siamois'));
  });

  test('the other species say which animal it is', () {
    expect(breedsForSpecies('rabbit'), contains('Bélier'));
    expect(breedsForSpecies('rodent'), contains('Cochon d\'Inde'));
    expect(breedsForSpecies('bird'), contains('Calopsitte'));
    expect(breedsForSpecies('other'), contains('Tortue'));
  });
}
