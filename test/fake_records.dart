import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:pawfolio/documents.dart';
import 'package:pawfolio/doses.dart';
import 'package:pawfolio/models/care_routine.dart';
import 'package:pawfolio/models/expense.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/models/food_bag.dart';
import 'package:pawfolio/models/heat.dart';
import 'package:pawfolio/models/moment.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/models/sitting.dart';
import 'package:pawfolio/models/journal_entry.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/care_routines_provider.dart';
import 'package:pawfolio/providers/documents_provider.dart';
import 'package:pawfolio/providers/expenses_provider.dart';
import 'package:pawfolio/providers/favorite_vets_provider.dart';
import 'package:pawfolio/providers/food_bags_provider.dart';
import 'package:pawfolio/providers/heats_provider.dart';
import 'package:pawfolio/providers/moments_provider.dart';
import 'package:pawfolio/providers/rations_provider.dart';
import 'package:pawfolio/providers/sittings_provider.dart';
import 'package:pawfolio/providers/journal_provider.dart';
import 'package:pawfolio/providers/treatments_provider.dart';
import 'package:pawfolio/providers/vaccinations_provider.dart';
import 'package:pawfolio/providers/vet_visits_provider.dart';
import 'package:pawfolio/providers/weight_entries_provider.dart';
import 'package:pawfolio/repositories/care_routines_repository.dart';
import 'package:pawfolio/repositories/documents_repository.dart';
import 'package:pawfolio/repositories/expenses_repository.dart';
import 'package:pawfolio/repositories/favorite_vets_repository.dart';
import 'package:pawfolio/repositories/food_bags_repository.dart';
import 'package:pawfolio/repositories/heats_repository.dart';
import 'package:pawfolio/repositories/moments_repository.dart';
import 'package:pawfolio/repositories/rations_repository.dart';
import 'package:pawfolio/repositories/journal_repository.dart';
import 'package:pawfolio/repositories/treatments_repository.dart';
import 'package:pawfolio/repositories/vaccinations_repository.dart';
import 'package:pawfolio/repositories/vet_visits_repository.dart';
import 'package:pawfolio/repositories/weight_entries_repository.dart';
import 'package:pawfolio/vets/vet_clinic.dart';

import 'fake_sittings.dart';

/// One in-memory table standing in for each of the four record repositories.
class _Store<T> {
  _Store(this.rows, this._idOf, this._petOf);

  final List<T> rows;
  final String Function(T) _idOf;
  final String Function(T) _petOf;
  Object? failure;

  /// What was postponed, and to when.
  final snoozes = <(String, DateTime)>[];

  /// The records replaced by a new one.
  final renewed = <String>[];

  void _attempt() {
    if (failure != null) throw failure!;
  }

  /// Set to make the server slow: nothing loads until it completes.
  Future<void>? delay;

  Future<List<T>> fetchForPet(String petId) async {
    await delay;
    return [
      for (final row in rows)
        if (_petOf(row) == petId) row,
    ];
  }

  Future<void> create(T row) async {
    _attempt();
    rows.add(row);
  }

  Future<void> update(T row) async {
    _attempt();
    rows[rows.indexWhere((r) => _idOf(r) == _idOf(row))] = row;
  }

  Future<void> delete(String id) async {
    _attempt();
    rows.removeWhere((row) => _idOf(row) == id);
  }

  Future<void> renew(String previousId, T row) async {
    _attempt();
    renewed.add(previousId);
    rows.add(row);
  }

  Future<void> snooze(String id, DateTime until) async {
    _attempt();
    snoozes.add((id, until));
  }

  /// The date each reminder was given, and until when it is put off.
  final reminded = <(String, DateTime?, DateTime?)>[];

  Future<void> setReminder(
    String id, {
    required DateTime? due,
    required DateTime? snoozedUntil,
  }) async {
    _attempt();
    reminded.add((id, due, snoozedUntil));
  }
}

class FakeVaccinations extends _Store<Vaccination> implements VaccinationsRepository {
  FakeVaccinations([List<Vaccination> rows = const []])
    : super([...rows], (row) => row.id, (row) => row.petId);
}

class FakeTreatments extends _Store<Treatment> implements TreatmentsRepository {
  FakeTreatments([List<Treatment> rows = const []])
    : super([...rows], (row) => row.id, (row) => row.petId);

  /// Set to have someone else tick the next dose first, which the app hasn't heard of.
  DoseTick? tickedBefore;

  /// The ones whose stock was counted again.
  final counted = <String>[];

  @override
  Future<void> update(Treatment row, {bool counted = false}) async {
    if (counted) this.counted.add(row.id);
    await super.update(row);
  }

  @override
  Future<void> restock(String id, double bought) {
    final course = rows.firstWhere((row) => row.id == id);
    return super.update(_copy(course, stock: (course.stock ?? 0) + bought, given: course.given));
  }

  @override
  Future<DoseTick?> give(String id, Dose dose) async {
    final before = tickedBefore;
    await _tick(id, dose, before ?? (by: 'u1', at: DateTime.now(), sitter: null));
    return before;
  }

  @override
  Future<void> takeBack(String id, Dose dose) => _tick(id, dose, null);

  Future<void> _tick(String id, Dose dose, DoseTick? tick) {
    final course = rows.firstWhere((row) => row.id == id);
    final ticked = (day: dose.day, number: dose.number);
    final before = course.given.containsKey(ticked) ? 1 : 0;
    return super.update(
      _copy(
        course,
        // As the database counts.
        stock: switch (course.stock) {
          final stock? => stock + (before - (tick == null ? 0 : 1)) * course.stockPerDose,
          null => null,
        },
        given: {
          for (final MapEntry(:key, :value) in course.given.entries)
            if (key != ticked) key: value,
          ticked: ?tick,
        },
      ),
    );
  }

  static Treatment _copy(
    Treatment course, {
    required double? stock,
    required Map<GivenDose, DoseTick> given,
  }) => Treatment(
    id: course.id,
    petId: course.petId,
    type: course.type,
    name: course.name,
    amount: course.amount,
    dateGiven: course.dateGiven,
    notes: course.notes,
    doseTimes: course.doseTimes,
    lastDay: course.lastDay,
    everyDays: course.everyDays,
    weekdays: course.weekdays,
    stock: stock,
    stockPerDose: course.stockPerDose,
    price: course.price,
    given: given,
  );
}

class FakeVetVisits extends _Store<VetVisit> implements VetVisitsRepository {
  FakeVetVisits([List<VetVisit> rows = const []])
    : super([...rows], (row) => row.id, (row) => row.petId);
}

class FakeWeights extends _Store<WeightEntry> implements WeightEntriesRepository {
  FakeWeights([List<WeightEntry> rows = const []])
    : super([...rows], (row) => row.id, (row) => row.petId);
}

class FakeExpenses extends _Store<Expense> implements ExpensesRepository {
  FakeExpenses([List<Expense> rows = const []])
    : super([...rows], (row) => row.id, (row) => row.petId);
}

class FakeHeats extends _Store<Heat> implements HeatsRepository {
  FakeHeats([List<Heat> rows = const []]) : super([...rows], (row) => row.id, (row) => row.petId);
}

class FakeCareRoutines extends _Store<CareRoutine> implements CareRoutinesRepository {
  FakeCareRoutines([List<CareRoutine> rows = const []])
    : super([...rows], (row) => row.id, (row) => row.petId);

  @override
  Future<List<CareRoutine>> fetchAll() async => [...rows];

  @override
  Future<void> setLastTime(String id, LastTime last) =>
      _change(id, (it) => (dueFrom: it.dueFrom, last: last));

  @override
  Future<void> postpone(String id, DateTime until) =>
      _change(id, (it) => (dueFrom: until, last: (on: it.doneOn, by: it.doneBy)));

  Future<void> _change(
    String id,
    ({DateTime dueFrom, LastTime last}) Function(CareRoutine routine) change,
  ) {
    final routine = rows.firstWhere((row) => row.id == id);
    final (:dueFrom, :last) = change(routine);
    return update(
      CareRoutine(
        id: id,
        petId: routine.petId,
        kind: routine.kind,
        name: routine.name,
        rhythm: routine.rhythm,
        dueFrom: DateTime(dueFrom.year, dueFrom.month, dueFrom.day),
        // As the database keeps it.
        doneOn: switch (last.on) {
          final on? => DateTime(on.year, on.month, on.day),
          null => null,
        },
        doneBy: last.by,
      ),
    );
  }
}

class FakeMoments extends _Store<Moment> implements MomentsRepository {
  FakeMoments([List<Moment> rows = const []])
    : super([...rows], (row) => row.id, (row) => row.petId);

  /// Set to have nothing to show, not even a copy.
  Object? loadFailure;

  @override
  Future<List<Moment>> fetchLatest({required DateTime now}) async {
    if (loadFailure != null) throw loadFailure!;
    return [...rows]..sort((a, b) => b.at.compareTo(a.at));
  }
}

class FakeRations implements RationsRepository {
  FakeRations([List<Ration> rows = const []]) : rows = {for (final it in rows) it.petId: it};

  final Map<String, Ration> rows;
  Object? failure;

  @override
  Future<Ration?> fetchForPet(String petId) async => rows[petId];

  @override
  Future<void> save(Ration ration) async {
    if (failure != null) throw failure!;
    rows[ration.petId] = ration;
  }

  @override
  Future<void> delete(String petId) async {
    if (failure != null) throw failure!;
    rows.remove(petId);
  }
}

class FakeFoodBags implements FoodBagsRepository {
  FakeFoodBags([List<FoodBag> rows = const []]) : rows = {for (final it in rows) it.petId: it};

  final Map<String, FoodBag> rows;
  Object? failure;

  @override
  Future<List<FoodBag>> fetchAll() async => failure == null ? [...rows.values] : throw failure!;

  @override
  Future<void> save(FoodBag bag) async {
    if (failure != null) throw failure!;
    rows[bag.petId] = bag;
  }

  @override
  Future<void> delete(String petId) async {
    if (failure != null) throw failure!;
    rows.remove(petId);
  }
}

class FakeJournal extends _Store<JournalEntry> implements JournalRepository {
  FakeJournal([List<JournalEntry> rows = const []])
    : super([...rows], (row) => row.id, (row) => row.petId);

  /// Set to have nothing to show, not even a copy.
  Object? loadFailure;

  @override
  Future<List<JournalEntry>> fetchForPet(String petId) async =>
      loadFailure == null ? super.fetchForPet(petId) : throw loadFailure!;
}

class FakeDocuments implements DocumentsRepository {
  FakeDocuments([List<PetDocument> rows = const []]) : rows = [...rows];

  final List<PetDocument> rows;

  Object? failure;

  void _attempt() {
    if (failure != null) throw failure!;
  }

  @override
  Future<List<PetDocument>> fetchForPet(String petId) async => [
    for (final row in rows)
      if (row.petId == petId) row,
  ];

  @override
  Future<void> add(
    PickedDocument file, {
    required String petId,
    DocumentRecord? record,
    DateTime? takenOn,
  }) async {
    _attempt();
    rows.add(
      PetDocument(
        id: 'd${rows.length + 1}',
        petId: petId,
        name: file.name,
        path: 'u1/$petId/${rows.length + 1}.${file.type.extension}',
        mimeType: file.type.mimeType,
        createdAt: DateTime(2026, 12, 24),
        record: record,
        takenOn: takenOn,
      ),
    );
  }

  @override
  Future<void> rename(PetDocument document, String name) async => _change(document, name: name);

  @override
  Future<void> describe(PetDocument photo, {required DateTime takenOn, String? caption}) async =>
      _change(
        photo,
        name: PetDocument.nameOfPhoto(takenOn, caption: caption),
        takenOn: takenOn,
      );

  void _change(PetDocument document, {required String name, DateTime? takenOn}) {
    _attempt();
    rows[rows.indexWhere((row) => row.id == document.id)] = PetDocument(
      id: document.id,
      petId: document.petId,
      name: name,
      path: document.path,
      mimeType: document.mimeType,
      createdAt: document.createdAt,
      record: document.record,
      takenOn: takenOn,
    );
  }

  @override
  Future<void> delete(PetDocument document) async {
    _attempt();
    rows.remove(document);
  }

  @override
  Future<Uint8List> download(String path) async {
    _attempt();
    return onPhone[path] ?? utf8.encode(path);
  }

  @override
  Future<Uri> link(String path) async => Uri.parse('https://files.test/$path');

  /// The files on the phone.
  final onPhone = <String, Uint8List>{};

  @override
  Future<Uint8List?> kept(String path) async => onPhone[path];

  @override
  Future<String?> locate(String path) async => onPhone.containsKey(path) ? '/phone/$path' : null;

  @override
  Future<void> keepAll(Iterable<PetDocument> documents) async {}

  @override
  Future<void> forgetAll() async => onPhone.clear();
}

class FakeFavoriteVets implements FavoriteVetsRepository {
  FakeFavoriteVets([List<FavoriteVet> rows = const []]) : rows = [...rows];

  final List<FavoriteVet> rows;

  Object? failure;

  @override
  Future<List<FavoriteVet>> fetchAll() async => failure == null ? [...rows] : throw failure!;

  @override
  Future<void> add(VetClinic clinic) async =>
      rows.add(FavoriteVet(id: 'f${rows.length + 1}', clinic: clinic));

  @override
  Future<void> noteHours(VetClinic clinic) async {
    for (final (index, row) in rows.indexed) {
      if (row.clinic.id != clinic.id) continue;
      final FavoriteVet(:id, :isMain, clinic: VetClinic(:name, :address, :phone, :website)) = row;
      rows[index] = FavoriteVet(
        id: id,
        isMain: isMain,
        hoursSeenOn: DateTime.now(),
        clinic: VetClinic(
          id: clinic.id,
          name: name,
          address: address,
          phone: phone,
          website: website,
          hours: clinic.hours,
          takesEmergencies: clinic.takesEmergencies,
        ),
      );
    }
  }

  @override
  Future<void> noteWebsite(VetClinic clinic) async {
    for (final (index, row) in rows.indexed) {
      if (row.clinic.id != clinic.id || row.clinic.website != null) continue;
      final FavoriteVet(:id, :isMain, :hoursSeenOn, clinic: old) = row;
      rows[index] = FavoriteVet(
        id: id,
        isMain: isMain,
        hoursSeenOn: hoursSeenOn,
        clinic: VetClinic(
          id: old.id,
          name: old.name,
          address: old.address,
          phone: old.phone,
          website: clinic.website,
          hours: old.hours,
          takesEmergencies: old.takesEmergencies,
        ),
      );
    }
  }

  @override
  Future<void> update(FavoriteVet vet) async =>
      rows[rows.indexWhere((row) => row.id == vet.id)] = vet;

  @override
  Future<void> setMain(String? placeId) async {
    for (final (index, row) in rows.indexed) {
      rows[index] = FavoriteVet(
        id: row.id,
        clinic: row.clinic,
        isMain: row.clinic.id == placeId,
      );
    }
  }

  @override
  Future<void> remove(FavoriteVet vet) async =>
      rows.removeWhere((row) => row.clinic.id == vet.clinic.id);
}

/// Every record of a pet, kept in memory. Empty unless told otherwise.
class FakeRecords {
  FakeRecords({
    List<Vaccination> vaccinations = const [],
    List<Treatment> treatments = const [],
    List<VetVisit> vetVisits = const [],
    List<WeightEntry> weights = const [],
    List<JournalEntry> journal = const [],
    List<Expense> expenses = const [],
    List<Heat> heats = const [],
    List<Ration> rations = const [],
    List<FoodBag> foodBags = const [],
    List<CareRoutine> routines = const [],
    List<Moment> moments = const [],
    List<PetDocument> documents = const [],
    List<FavoriteVet> favoriteVets = const [],
    List<Sitting> sittings = const [],
  }) : vaccinations = FakeVaccinations(vaccinations),
       treatments = FakeTreatments(treatments),
       vetVisits = FakeVetVisits(vetVisits),
       weights = FakeWeights(weights),
       journal = FakeJournal(journal),
       expenses = FakeExpenses(expenses),
       heats = FakeHeats(heats),
       rations = FakeRations(rations),
       foodBags = FakeFoodBags(foodBags),
       routines = FakeCareRoutines(routines),
       moments = FakeMoments(moments),
       documents = FakeDocuments(documents),
       favoriteVets = FakeFavoriteVets(favoriteVets),
       sittings = FakeSittings(sittings);

  final FakeVaccinations vaccinations;
  final FakeTreatments treatments;
  final FakeVetVisits vetVisits;
  final FakeWeights weights;
  final FakeJournal journal;
  final FakeExpenses expenses;
  final FakeHeats heats;
  final FakeRations rations;
  final FakeFoodBags foodBags;
  final FakeCareRoutines routines;
  final FakeMoments moments;
  final FakeDocuments documents;
  final FakeFavoriteVets favoriteVets;
  final FakeSittings sittings;

  List<Override> get overrides => [
    vaccinationsRepositoryProvider.overrideWithValue(vaccinations),
    treatmentsRepositoryProvider.overrideWithValue(treatments),
    vetVisitsRepositoryProvider.overrideWithValue(vetVisits),
    weightEntriesRepositoryProvider.overrideWithValue(weights),
    journalRepositoryProvider.overrideWithValue(journal),
    expensesRepositoryProvider.overrideWithValue(expenses),
    heatsRepositoryProvider.overrideWithValue(heats),
    rationsRepositoryProvider.overrideWithValue(rations),
    foodBagsRepositoryProvider.overrideWithValue(foodBags),
    careRoutinesRepositoryProvider.overrideWithValue(routines),
    momentsRepositoryProvider.overrideWithValue(moments),
    documentsRepositoryProvider.overrideWithValue(documents),
    favoriteVetsRepositoryProvider.overrideWithValue(favoriteVets),
    sittingsRepositoryProvider.overrideWithValue(sittings),
  ];
}
