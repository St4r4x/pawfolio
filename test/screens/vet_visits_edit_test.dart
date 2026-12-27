import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/providers/favorite_vets_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/vet_visits_provider.dart';
import 'package:pawfolio/repositories/vet_visits_repository.dart';
import 'package:pawfolio/screens/records/vet_visit_form.dart';
import 'package:pawfolio/screens/records/vet_visits_screen.dart';
import 'package:pawfolio/vets/vet_clinic.dart';
import 'package:pawfolio/widgets/record_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('editing a vet visit pre-fills the sheet and calls update', (tester) async {
    final visit = VetVisit(
      id: 'vv1',
      petId: 'p1',
      visitDate: DateTime(2024, 4, 10),
      reason: 'Contrôle annuel',
    );
    VetVisit? updated;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vetVisitsRepositoryProvider.overrideWithValue(
            _FakeVetVisitsRepository([visit], onUpdate: (v) => updated = v),
          ),
        ],
        child: const MaterialApp(home: VetVisitsScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(RecordTile));
    await tester.pumpAndSettle();

    expect(find.text('Contrôle annuel'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'Contrôle annuel + vaccin');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(updated?.reason, 'Contrôle annuel + vaccin');
    // Saved without a complaint.
    expect(find.byType(VetVisitForm), findsNothing);
  });

  testWidgets('an appointment to come goes to the calendar of the phone', (tester) async {
    final calls = <Map<Object?, Object?>>[];
    var hasCalendar = true;
    const channel = MethodChannel('pawfolio/calendar');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.arguments as Map);
      return hasCalendar;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    Future<void> add(VetVisit visit) async {
      await tester.pumpWidget(
        ProviderScope(
          // Another one each time.
          key: UniqueKey(),
          overrides: [
            petsProvider.overrideWith(
              (ref) async => [const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')],
            ),
            favoriteVetsProvider.overrideWith(
              (ref) async => const [
                FavoriteVet(
                  id: 'f1',
                  clinic: VetClinic(id: 'c1', name: 'Clinique des Lilas', address: '3 rue des Lilas, Lyon'),
                ),
              ],
            ),
          ],
          child: MaterialApp(
            home: Scaffold(body: VetVisitForm(petId: 'p1', existing: visit)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajouter à mon agenda'));
      await tester.pumpAndSettle();
    }

    await add(
      VetVisit(
        id: 'vv1',
        petId: 'p1',
        visitDate: DateTime(2099, 7, 12),
        time: const TimeOfDay(hour: 8, minute: 30),
        reason: 'Bilan',
        notes: 'À jeun',
        vetId: 'f1',
      ),
    );
    expect(calls.last, {
      'title': 'Bilan (Rex)',
      'place': 'Clinique des Lilas, 3 rue des Lilas, Lyon',
      'notes': 'À jeun',
      'all_day': false,
      'start': DateTime(2099, 7, 12, 8, 30).millisecondsSinceEpoch,
    });
    expect(find.byType(SnackBar), findsNothing);

    // Without a time, the whole day.
    hasCalendar = false;
    await add(VetVisit(id: 'vv2', petId: 'p1', visitDate: DateTime(2099, 7, 12), reason: 'Bilan'));
    expect(calls.last, containsPair('all_day', true));
    expect(calls.last, containsPair('start', DateTime.utc(2099, 7, 12).millisecondsSinceEpoch));
    expect(find.textContaining("Aucun agenda ne s'est ouvert"), findsOneWidget);
  });

  testWidgets('a past appointment has no place in the calendar', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: VetVisitForm(
              petId: 'p1',
              existing: VetVisit(
                id: 'vv1',
                petId: 'p1',
                visitDate: DateTime(2024, 4, 10),
                reason: 'Bilan',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ajouter à mon agenda'), findsNothing);
  });

  testWidgets('a time can be given, then taken away', (tester) async {
    final visit = VetVisit(id: 'vv1', petId: 'p1', visitDate: DateTime(2099, 1, 12), reason: 'Bilan');
    final updates = <VetVisit>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vetVisitsRepositoryProvider.overrideWithValue(
            _FakeVetVisitsRepository([visit], onUpdate: updates.add),
          ),
        ],
        child: const MaterialApp(home: VetVisitsScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.byType(RecordTile));
    expect(find.text('Rappel la veille vers 18 h et le jour même vers 9 h'), findsOneWidget);
    await tap(find.text('Choisir une heure'));
    // The clock starts at 10:00, a likely time.
    await tap(find.text('OK'));
    expect(find.text('10 h'), findsOneWidget);
    await tap(find.text('Enregistrer'));
    expect(updates.last.time, const TimeOfDay(hour: 10, minute: 0));

    await tap(find.byType(RecordTile));
    await tap(find.text('Choisir une heure'));
    await tap(find.text('OK'));
    await tap(find.byTooltip("Enlever l'heure"));
    expect(find.text('Choisir une heure'), findsOneWidget);
    await tap(find.text('Enregistrer'));
    expect(updates.last.time, isNull);
  });
}

class _FakeVetVisitsRepository implements VetVisitsRepository {
  _FakeVetVisitsRepository(this.visits, {required this.onUpdate});

  final List<VetVisit> visits;
  final void Function(VetVisit) onUpdate;

  @override
  Future<List<VetVisit>> fetchForPet(String petId) async => visits;

  @override
  Future<void> create(VetVisit visit) async {}

  @override
  Future<void> update(VetVisit visit) async => onUpdate(visit);

  @override
  Future<void> delete(String id) async {}
}
