import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/documents.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/documents_provider.dart';
import 'package:pawfolio/providers/link_opener_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/travel/travel_screen.dart';

import '../due_item.dart';
import '../fake_records.dart';

void main() {
  late FakeRecords records;
  late List<Uri> opened;
  late List<String> visited;

  Future<void> open(WidgetTester tester, {String? microchip = '250269812345678'}) async {
    tester.view
      ..physicalSize = const Size(400, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    opened = [];
    visited = [];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...records.overrides,
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 26, 10)),
          petsProvider.overrideWith(
            (ref) async => [
              Pet(
                id: 'p1',
                ownerId: 'u1',
                name: 'Rex',
                species: 'dog',
                microchip: microchip,
              ),
            ],
          ),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
          linkOpenerProvider.overrideWithValue((link) async => opened.add(link)),
          documentPickerProvider.overrideWithValue(
            (origin) async => [
              PickedDocument(name: 'Photo du 26 déc.', type: DocumentType.jpeg, bytes: Uint8List(3)),
            ],
          ),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, _) => const TravelScreen(petId: 'p1')),
              GoRoute(
                path: '/pets/:id/:page',
                builder: (_, state) {
                  visited.add(state.pathParameters['page']!);
                  return const Scaffold();
                },
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  setUp(
    () => records = FakeRecords(
      vaccinations: [
        Vaccination(
          id: 'v1',
          petId: 'p1',
          name: 'Rage',
          dateAdministered: DateTime(2026, 3, 2),
          nextDueDate: DateTime(2027, 3, 2),
        ),
      ],
    ),
  );

  testWidgets('a photo of the passport is all that is missing', (tester) async {
    await open(tester);
    expect(find.text('Il manque une chose'), findsOneWidget);
    expect(find.text("Valable jusqu'au 2 mars 2027."), findsOneWidget);

    await tapOn(tester, find.text('Passeport européen'));
    await tapOn(tester, find.text('Prendre une photo'));

    expect(records.documents.rows.single.name, 'Passeport');
    expect(find.text('Tout est prêt pour Rex'), findsOneWidget);
    // From then on, it opens it.
    await tapOn(tester, find.text('Passeport européen'));
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('says why the passport could not be sent', (tester) async {
    records.documents.failure = Exception('storage');
    await open(tester);
    await tapOn(tester, find.text('Passeport européen'));
    await tapOn(tester, find.text('Prendre une photo'));

    expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);
    expect(find.text('Il manque une chose'), findsOneWidget);
  });

  testWidgets('leads to where each thing is noted', (tester) async {
    await open(tester, microchip: null);
    await tapOn(tester, find.text('Puce électronique'));
    expect(find.text('Modifier Rex'), findsOneWidget);
    Navigator.of(tester.element(find.text('Modifier Rex'))).pop();
    await tester.pumpAndSettle();

    await tapOn(tester, find.text('Vaccin contre la rage'));
    expect(visited, ['vaccins']);
  });

  testWidgets('each destination has its rules, and who makes them', (tester) async {
    await open(tester);
    expect(find.text('Vermifuge chez le véto'), findsNothing);

    await tapOn(tester, find.text('Royaume-Uni'));
    expect(find.text('Vermifuge chez le véto'), findsOneWidget);
    expect(find.textContaining('compagnie et par un trajet agréés'), findsOneWidget);
    await tapOn(tester, find.text('Voir les règles officielles'));
    expect(opened.single.host, 'www.gov.uk');

    // The calendar opens on today, whatever the clock of this test says.
    await tapOn(tester, find.text('Choisir une date'));
    await tapOn(tester, find.text('OK'));
    expect(
      find.textContaining('Entre le ${dayMonth(inDays(-5))} et le ${dayMonth(inDays(-1))}'),
      findsOneWidget,
    );

    await tapOn(tester, find.text('En France'));
    expect(find.text('Passeport européen'), findsNothing);
    expect(find.text('Départ (facultatif)'), findsNothing);
    expect(find.text('Voir les règles officielles'), findsNothing);
    expect(find.text('Tout est prêt pour Rex'), findsOneWidget);
  });
}
