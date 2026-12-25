import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/data/emergency_numbers.dart';
import 'package:pawfolio/data/foods.dart';

void main() {
  List<String> names(String query) => [for (final food in searchFoods(query)) food.name];

  test('each food is there once, and says something about known species only', () {
    final all = [for (final food in foods) food.name];
    expect(all.toSet().length, all.length);
    for (final food in foods) {
      expect(food.answers, isNotEmpty, reason: food.name);
      expect(foodSpecies.containsAll(food.answers.keys), isTrue, reason: food.name);
    }
  });

  test('an answer is a sentence, without a dose', () {
    final dose = RegExp(r'\d|gramme|cuill|milli');
    for (final food in foods) {
      for (final answer in food.answers.values) {
        expect(answer.text, endsWith('.'), reason: food.name);
        expect(dose.hasMatch(answer.text), isFalse, reason: '${food.name} : ${answer.text}');
      }
    }
  });

  test('what kills is never said to be fine', () {
    const deadly = {
      'Chocolat': foodSpecies,
      'Oignon, ail, poireau': {'dog', 'cat', 'bird'},
      'Raisin': {'dog'},
      'Xylitol': {'dog'},
      'Avocat': {'rabbit', 'rodent', 'bird'},
      'Lys': {'cat'},
      'Muguet': foodSpecies,
      'Laurier-rose': {'dog', 'cat', 'rabbit', 'bird'},
    };
    deadly.forEach((name, species) {
      final food = foods.singleWhere((food) => food.name == name);
      for (final one in species) {
        expect(food.answers[one]?.verdict, FoodVerdict.dangerous, reason: '$name, $one');
      }
    });
  });

  test('a search knows about accents, plurals, small words and other names', () {
    expect(names('épinard'), ['Épinards']);
    expect(names('EPINARDS'), ['Épinards']);
    expect(names('oeufs'), ['Œuf']);
    expect(names('du chocolat'), ['Chocolat']);
    expect(names('chewing gum'), ['Xylitol']);
    expect(names('étoile de noël'), ['Poinsettia']);
    expect(names("l'ail"), ['Oignon, ail, poireau']);
    expect(names('poireaux'), ['Oignon, ail, poireau']);
    expect(names('noix de coco'), ['Noix de coco']);
  });

  test('a word being typed finds what it may become', () {
    expect(names('choc'), ['Chocolat']);
    expect(names('pom'), ['Pomme', 'Pomme de terre']);
    expect(names('zzz'), isEmpty);
  });

  test('without a search, they all come in alphabetical order', () {
    final all = names('');
    expect(all, hasLength(foods.length));
    expect(all.indexOf('Épinards'), lessThan(all.indexOf('Fraise')));
    expect(all.indexOf('Œuf'), greaterThan(all.indexOf('Noix de coco')));
  });

  test('the poison centers answer from 8:30 to midnight', () {
    bool answer(int hour, int minute) => poisonCentersAnswer(DateTime(2026, 12, 25, hour, minute));
    expect(answer(8, 29), isFalse);
    expect(answer(8, 30), isTrue);
    expect(answer(23, 59), isTrue);
    expect(answer(0, 0), isFalse);
  });
}
