import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/models/journal_entry.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/link_opener_provider.dart';
import 'package:pawfolio/providers/location_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/vet_search_providers.dart';
import 'package:pawfolio/screens/emergency/emergency_screen.dart';
import 'package:pawfolio/screens/emergency/other_vets_screen.dart';
import 'package:pawfolio/screens/emergency/poison_screen.dart';
import 'package:pawfolio/vets/vet_clinic.dart';
import 'package:pawfolio/vets/vet_search_service.dart';

import '../fake_records.dart';

const _rex = Pet(
  id: 'rex',
  ownerId: 'u1',
  name: 'Rex',
  species: 'dog',
  breed: 'Beagle',
  sex: 'male',
  allergies: 'Poulet',
  conditions: 'Diabète',
);
const _kiwi = Pet(id: 'kiwi', ownerId: 'u1', name: 'Kiwi', species: 'bird');

FavoriteVet _vet(
  String id,
  String name, {
  String? phone,
  String? onCallPhone,
  bool isMain = false,
}) => FavoriteVet(
  id: id,
  isMain: isMain,
  clinic: VetClinic(
    id: 'node/$id',
    name: name,
    latitude: 48.5,
    longitude: 2.25,
    phone: phone,
    onCallPhone: onCallPhone,
  ),
);

/// Three clinics, from the closest to the farthest: only the last one takes emergencies.
const _clinics =
    '{"elements":['
    '{"type":"node","id":1,"lat":48.501,"lon":2.25,"tags":{"name":"Sans numéro"}},'
    '{"type":"node","id":2,"lat":48.502,"lon":2.25,"tags":{"name":"La plus proche","phone":"01 42 00 00 02"}},'
    '{"type":"node","id":3,"lat":48.52,"lon":2.25,"tags":{"name":"Le grand hôpital","phone":"01 42 00 00 03",'
    '"emergency":"yes","opening_hours":"24/7"}}]}';

void main() {
  late List<Uri> opened;
  late bool nothingOpens;
  late LocationState location;
  late DateTime now;

  setUp(() {
    opened = [];
    nothingOpens = false;
    location = const LocationState(status: LocationStatus.granted, position: LatLng(48.5, 2.25));
    now = DateTime(2026, 12, 25, 15);
  });

  Future<void> open(
    WidgetTester tester, {
    FakeRecords? records,
    List<Pet> pets = const [_rex],
    String clinics = _clinics,
    String at = '/',
  }) async {
    tester.view
      ..physicalSize = const Size(400, 3000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...(records ?? FakeRecords()).overrides,
          petsProvider.overrideWith((ref) async => pets),
          clockProvider.overrideWithValue(() => now),
          positionFinderProvider.overrideWithValue(() async => location),
          vetSearchServiceProvider.overrideWithValue(
            VetSearchService(client: MockClient((_) async => http.Response(clinics, 200))),
          ),
          linkOpenerProvider.overrideWithValue((link) async {
            if (nothingOpens) throw StateError('no dialer');
            opened.add(link);
          }),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: at,
            routes: [
              GoRoute(path: '/', builder: (_, _) => const EmergencyScreen()),
              GoRoute(path: '/urgence/poison', builder: (_, _) => const PoisonScreen()),
              GoRoute(path: '/urgence/vetos', builder: (_, _) => const OtherVetsScreen()),
              GoRoute(path: '/pets/rex/perdu', builder: (_, _) => const Text("L'affiche")),
              GoRoute(path: '/vets', builder: (_, _) => const Text('La page des vétos')),
              GoRoute(path: '/aliments', builder: (_, _) => const Text('Les aliments')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  /// The number in red.
  String first(WidgetTester tester) => tester
      .widget<Text>(find.descendant(of: find.byType(FilledButton), matching: find.byType(Text)))
      .data!;

  testWidgets('the main vet comes first, one tap away from the dialer', (tester) async {
    await open(
      tester,
      records: FakeRecords(
        favoriteVets: [
          _vet('1', 'Cabinet du Parc', phone: '01 42 00 00 01'),
          _vet('2', 'Clinique des Lilas', phone: '04 72 00 00 00', isMain: true),
        ],
      ),
    );

    expect(find.text('Appelle ton véto'), findsOneWidget);
    expect(find.text('Clinique des Lilas'), findsOneWidget);
    expect(first(tester), '04 72 00 00 00');
    await tap(tester, '04 72 00 00 00');
    expect('${opened.single}', 'tel:0472000000');

    // The other one is a tap away.
    expect(find.text('Cabinet du Parc'), findsNothing);
    await tap(tester, 'Un autre véto');
    expect(find.text('Clinique des Lilas'), findsNothing);
    await tap(tester, '01 42 00 00 01');
    expect('${opened.last}', 'tel:0142000001');
  });

  testWidgets('its number for emergencies takes over once it is closed', (tester) async {
    final records = FakeRecords(
      favoriteVets: [
        FavoriteVet(
          id: '1',
          hoursSeenOn: DateTime(2026, 12, 12),
          clinic: const VetClinic(
            id: 'node/1',
            name: 'Mon véto',
            phone: '01 42 00 00 01',
            onCallPhone: '0600000000',
            hours: 'Mo-Su 08:00-19:00',
          ),
        ),
      ],
    );
    // A Tuesday.
    now = DateTime(2026, 12, 15, 15);
    await open(tester, records: records);
    expect(find.text('Appelle ton véto'), findsOneWidget);
    expect(find.textContaining("ouvert maintenant, jusqu'à 19\u00a0h"), findsOneWidget);
    expect(find.textContaining("D'après ses horaires vus le 12 déc. 2026"), findsOneWidget);
    expect(first(tester), '01 42 00 00 01');

    now = DateTime(2026, 12, 15, 23);
    await tester.pumpWidget(const SizedBox());
    await open(tester, records: records);
    expect(find.text('Appelle son numéro de garde'), findsOneWidget);
    expect(first(tester), '06 00 00 00 00');
    // Its hours may have changed: its own number stays there.
    expect(find.text('Mon véto'), findsOneWidget);
    await tester.tap(find.text('Appeler').last);
    expect('${opened.single}', 'tel:0142000001');
  });

  testWidgets('closed, without such a number, it says how to get it', (tester) async {
    await open(
      tester,
      records: FakeRecords(favoriteVets: [_vet('1', 'Cabinet du Parc', phone: '01 42 00 00 01')]),
    );
    expect(find.textContaining('se note dans la fiche de ton véto'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open(
      tester,
      records: FakeRecords(favoriteVets: [_vet('1', 'Cabinet du Parc', onCallPhone: '0600000000')]),
    );
    expect(find.textContaining('se note dans la fiche de ton véto'), findsNothing);
    expect(first(tester), '06 00 00 00 00');
  });

  testWidgets('a phone that opens nothing still shows the number to dial', (tester) async {
    nothingOpens = true;
    await open(
      tester,
      records: FakeRecords(favoriteVets: [_vet('1', 'Cabinet du Parc', phone: '01 42 00 00 01')]),
    );

    await tap(tester, '01 42 00 00 01');
    expect(find.textContaining('Compose le 01 42 00 00 01'), findsOneWidget);
  });

  testWidgets('without a vet, it invites to add one', (tester) async {
    await open(tester);

    await tap(tester, 'Ajoute ton véto');
    expect(find.text('La page des vétos'), findsOneWidget);
  });

  testWidgets('a pet that ran away has its poster one tap away', (tester) async {
    await open(tester);

    await tap(tester, 'Rex est perdu');
    expect(find.text("L'affiche"), findsOneWidget);
  });

  testWidgets('large text keeps every number whole', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(
      tester,
      records: FakeRecords(
        favoriteVets: [_vet('1', 'Cabinet du Parc', phone: '01 42 00 00 01', onCallPhone: '0600000000')],
      ),
    );

    expect(tester.takeException(), isNull);
    await tap(tester, '3115');
    expect('${opened.single}', 'tel:3115');
  });

  testWidgets('around here, those that take emergencies come first', (tester) async {
    await open(tester, at: '/urgence/vetos');
    await tap(tester, 'Chercher autour de moi');

    expect(find.textContaining('prend les urgences'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Le grand hôpital')).dy,
      lessThan(tester.getTopLeft(find.text('La plus proche')).dy),
    );
    // Of no use without a number, unless it says that it takes emergencies.
    expect(find.text('Sans numéro'), findsNothing);
  });

  testWidgets('without the position, it says why and offers an address', (tester) async {
    location = const LocationState(
      status: LocationStatus.denied,
      errorMessage: 'Active la localisation dans les réglages de ton appareil.',
    );
    await open(tester, at: '/urgence/vetos');
    await tap(tester, 'Chercher autour de moi');

    expect(find.textContaining('Active la localisation'), findsOneWidget);
    await tap(tester, 'Chercher avec une adresse');
    expect(find.text('La page des vétos'), findsOneWidget);
  });

  testWidgets('nobody around is said as such', (tester) async {
    await open(tester, clinics: '{"elements":[]}', at: '/urgence/vetos');
    await tap(tester, 'Chercher autour de moi');

    expect(find.textContaining('Aucun numéro trouvé autour de toi'), findsOneWidget);
    expect(find.text('Chercher autour de moi'), findsOneWidget);
  });

  testWidgets('the vet on duty is one call away, wherever the pet is', (tester) async {
    await open(tester);
    expect(find.textContaining('ne couvre pas encore toute la France'), findsOneWidget);

    await tap(tester, '3115');
    expect('${opened.single}', 'tel:3115');
  });

  testWidgets('both poison centers can be called', (tester) async {
    await open(tester);
    await tap(tester, 'Il a avalé quelque chose');
    expect(find.textContaining('appelle le véto de garde'), findsNothing);
    await tap(tester, '04 78 87 10 40');
    await tap(tester, '02 40 68 77 39');
    expect(opened.map((link) => '$link'), ['tel:0478871040', 'tel:0240687739']);
  });

  testWidgets('at night, it says that the poison centers are closed', (tester) async {
    now = DateTime(2026, 12, 25, 3);
    await open(tester, at: '/urgence/poison');

    expect(find.textContaining('appelle le véto de garde'), findsOneWidget);
    expect(first(tester), '3115');
  });

  testWidgets('the pet is described for whoever answers', (tester) async {
    await open(
      tester,
      pets: [
        _rex,
        _kiwi,
        Pet(id: 'oscar', ownerId: 'u1', name: 'Oscar', species: 'cat', diedOn: DateTime(2026, 3)),
      ],
      records: FakeRecords(
        weights: [
          WeightEntry(id: 'w1', petId: 'rex', weightKg: 12.5, recordedAt: DateTime(2026, 12, 2)),
          WeightEntry(id: 'w2', petId: 'kiwi', weightKg: 0.035, recordedAt: DateTime(2026, 12, 3)),
        ],
        treatments: [
          Treatment(
            id: 't1',
            petId: 'rex',
            type: 'other',
            name: 'Cardalis',
            amount: '1 comprimé',
            dateGiven: DateTime(2026, 10, 1),
            doseTimes: const [TimeOfDay(hour: 8, minute: 0)],
          ),
          Treatment(
            id: 't2',
            petId: 'rex',
            type: 'dewormer',
            name: 'Milbemax',
            dateGiven: DateTime(2026, 12, 20),
          ),
          Treatment(
            id: 't3',
            petId: 'rex',
            type: 'dewormer',
            name: 'Drontal',
            dateGiven: DateTime(2026, 8, 20),
          ),
        ],
        journal: [
          JournalEntry(
            id: 'j1',
            petId: 'rex',
            date: DateTime(2026, 12, 25),
            time: const TimeOfDay(hour: 7, minute: 40),
            symptom: Symptom.vomiting,
            notes: 'Deux fois',
          ),
          JournalEntry(
            id: 'j2',
            petId: 'rex',
            date: DateTime(2026, 12, 19),
            symptom: Symptom.other,
            notes: 'Il tremble',
          ),
          JournalEntry(
            id: 'j3',
            petId: 'rex',
            date: DateTime(2026, 12, 18),
            symptom: Symptom.cough,
          ),
        ],
      ),
    );

    expect(find.text('Chien, Beagle, mâle'), findsOneWidget);
    expect(find.text('12,5 kg, le 2 déc. 2026'), findsOneWidget);
    expect(find.text('Poulet'), findsOneWidget);
    expect(find.text('Diabète'), findsOneWidget);
    expect(
      find.text('Cardalis, 1 comprimé, en cours\nMilbemax, le 20 déc. 2026'),
      findsOneWidget,
    );
    expect(
      find.text("Vomissement, aujourd'hui à 7 h 40\nObservation, le 19 déc., Il tremble"),
      findsOneWidget,
    );
    expect(find.text('Oscar'), findsNothing);

    await tap(tester, 'Kiwi');
    expect(find.text('Oiseau'), findsOneWidget);
    expect(find.text('35 g, le 3 déc. 2026'), findsOneWidget);
    // Allergies, then conditions.
    expect(find.text('Aucune notée'), findsNWidgets(2));
    expect(find.text('Aucun noté'), findsOneWidget);
    expect(find.text('Dans son journal'), findsNothing);
  });
}
