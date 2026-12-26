import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/data/tips.dart';
import 'package:pawfolio/models/pet.dart';

void main() {
  final year = [for (var day = 0; day < 365; day++) DateTime(2026, 12, 24 + day)];
  const owners = <Set<TipSubject>>[
    {},
    {(species: 'dog', stage: null)},
    {(species: 'dog', stage: LifeStage.young)},
    {(species: 'dog', stage: LifeStage.senior)},
    {(species: 'cat', stage: null)},
    {(species: 'cat', stage: LifeStage.young)},
    {(species: 'cat', stage: LifeStage.senior)},
    {(species: 'rabbit', stage: null)},
    {(species: 'rodent', stage: null)},
    {(species: 'bird', stage: null)},
    {(species: 'other', stage: null)},
    {
      (species: 'dog', stage: LifeStage.young),
      (species: 'dog', stage: LifeStage.senior),
      (species: 'cat', stage: LifeStage.young),
      (species: 'cat', stage: LifeStage.senior),
      (species: 'rabbit', stage: null),
      (species: 'rodent', stage: null),
      (species: 'bird', stage: null),
      (species: 'other', stage: null),
    },
  ];

  test('every day has a tip, about the right animals and the right season', () {
    for (final subjects in owners) {
      for (final day in year) {
        final tip = tipOfTheDay(day, subjects);
        expect(tip.suits(subjects), isTrue);
        expect(tip.months?.contains(day.month) ?? true, isTrue, reason: '${tip.title}, $day');
      }
    }
  });

  test('the tip lasts all day, and the theme changes the next one', () {
    for (final subjects in owners) {
      for (final day in year) {
        final tip = tipOfTheDay(day, subjects);
        expect(tipOfTheDay(DateTime(day.year, day.month, day.day, 23, 59), subjects), tip);
        final tomorrow = tipOfTheDay(DateTime(day.year, day.month, day.day + 1), subjects);
        expect(tomorrow.theme, isNot(tip.theme));
      }
    }
  });

  test('over a year, each tip gets its day', () {
    for (final subjects in owners) {
      final shown = {for (final day in year) tipOfTheDay(day, subjects)};
      expect(
        [
          for (final tip in tips)
            if (tip.suits(subjects) && !shown.contains(tip)) tip.title,
        ],
        isEmpty,
        reason: '$subjects',
      );
    }
  });

  test('no page repeats the same picture on every card', () {
    for (final theme in TipTheme.values) {
      final icons = [for (final tip in tips) if (tip.theme == theme) tip.icon];
      expect(icons.toSet().length, greaterThan(icons.length ~/ 2), reason: theme.label);
    }
  });

  test('a phone set before 2026 still gets a tip', () {
    const dog = {(species: 'dog', stage: null)};
    expect(tipOfTheDay(DateTime(2020, 2, 29), dog).suits(dog), isTrue);
  });

  test('a tip about an age is for those of that age', () {
    Pet pet(String species, DateTime? birthDate, {DateTime? diedOn}) => Pet(
      id: species,
      ownerId: 'u1',
      name: 'Rex',
      species: species,
      birthDate: birthDate,
      diedOn: diedOn,
    );
    final now = DateTime(2026, 12, 24);
    LifeStage? stage(String species, DateTime? birthDate) =>
        pet(species, birthDate).lifeStage(now: now);

    expect(stage('dog', DateTime(2025, 12, 25)), LifeStage.young);
    expect(stage('dog', DateTime(2025, 12, 24)), isNull);
    expect(stage('dog', DateTime(2018, 12, 25)), isNull);
    expect(stage('dog', DateTime(2018, 12, 24)), LifeStage.senior);
    // Two years later than a dog.
    expect(stage('cat', DateTime(2018, 12, 24)), isNull);
    expect(stage('cat', DateTime(2016, 12, 24)), LifeStage.senior);
    // Not something to tell a rabbit by, nor someone whose age is unknown.
    expect(stage('rabbit', DateTime(2026, 11, 1)), isNull);
    expect(stage('dog', null), isNull);

    final puppyAndOldCat = tipSubjects([
      pet('dog', DateTime(2026, 9, 1)),
      pet('cat', DateTime(2010)),
      pet('bird', DateTime(2010), diedOn: DateTime(2026)),
    ], now: now);
    expect(puppyAndOldCat, {
      (species: 'dog', stage: LifeStage.young),
      (species: 'cat', stage: LifeStage.senior),
    });
    bool suits(String title) =>
        tips.singleWhere((tip) => tip.title == title).suits(puppyAndOldCat);
    expect(suits('Un chiot découvre le monde'), isTrue);
    expect(suits('Un vieux chat qui ne saute plus'), isTrue);
    // For a kitten, and for an old dog.
    expect(suits('Tes mains ne sont pas des jouets'), isFalse);
    expect(suits('Un vieux chien qui glisse'), isFalse);
    // For both species, but the bird is gone.
    expect(suits('Des repas de petit'), isTrue);
    expect(suits('Plus que des graines'), isFalse);
  });

  test('a puppy has read what is about its age within two months', () {
    const puppy = {(species: 'dog', stage: LifeStage.young)};
    final shown = {for (final day in year.take(80)) tipOfTheDay(day, puppy)};
    expect(
      [
        for (final tip in tips)
          if (tip.stage != null && tip.suits(puppy) && !shown.contains(tip)) tip.title,
      ],
      isEmpty,
    );
  });

  test('each age says which pets it is about', () {
    for (final tip in tips) {
      if (tip.stage != null) {
        expect(tip.species, isNotNull, reason: tip.title);
        expect(tip.species!.difference({'dog', 'cat'}), isEmpty, reason: tip.title);
      }
    }
    const dog = (species: 'dog', stage: LifeStage.young);
    const cat = (species: 'cat', stage: LifeStage.young);
    expect(stageLabel(LifeStage.young, {dog}), 'Chiot');
    expect(stageLabel(LifeStage.young, {cat}), 'Chaton');
    expect(stageLabel(LifeStage.young, {cat, dog}), 'Chiot et chaton');
    expect(stageLabel(LifeStage.senior, {dog}), 'Senior');
  });
}
