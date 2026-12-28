import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/models/moment.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/sitter_sheet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/link_opener_provider.dart';
import 'package:pawfolio/providers/sittings_provider.dart';
import 'package:pawfolio/screens/sitter/sitter_screen.dart';

import '../fake_sittings.dart';

void main() {
  late FakeSitter server;
  late DateTime now;
  late List<Uri> opened;

  Moment meal(DateTime at, {String? by = 'me', String sitter = 'Léa'}) => Moment(
    id: 'm$at',
    petId: 'rex',
    kind: MomentKind.meal,
    at: at,
    by: by,
    sitter: sitter,
  );

  SitterSheet sheet({
    DateTime? from,
    List<Moment> moments = const [],
    Map<GivenDose, DoseTick> given = const {},
  }) => SitterSheet(
    sitter: 'Léa',
    host: 'Camille',
    from: from ?? DateTime(2026, 12, 24),
    until: DateTime(2027, 1, 2),
    pets: [
      PetInCare(
        pet: const Pet(
          id: 'rex',
          ownerId: '',
          name: 'Rex',
          species: 'dog',
          allergies: 'Poulet',
          care: (meals: 'Matin et soir', habits: null, contact: 'Camille, 06 12 34 56 78'),
        ),
        mealsPerDay: 2,
        moments: moments,
        treatments: [
          Treatment(
            id: 't1',
            petId: 'rex',
            type: 'other',
            name: 'Cardalis',
            amount: '½ comprimé',
            dateGiven: DateTime(2026, 3, 2),
            doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
            given: given,
          ),
        ],
      ),
    ],
  );

  setUp(() {
    now = DateTime(2026, 12, 26, 9);
    server = FakeSitter({'abc': sheet()});
    opened = [];
  });

  Future<void> open(WidgetTester tester, {String at = '/garde/abc'}) async {
    tester.view
      ..physicalSize = const Size(400, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides: [
          sitterRepositoryProvider.overrideWithValue(server),
          clockProvider.overrideWithValue(() => now),
          linkOpenerProvider.overrideWithValue((link) async => opened.add(link)),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: at,
            routes: [
              GoRoute(
                path: '/garde/:lien',
                builder: (_, state) => SitterScreen(
                  secret: state.pathParameters['lien']!,
                  isPreview: state.uri.queryParameters.containsKey('apercu'),
                ),
                routes: [
                  GoRoute(path: 'poison', builder: (_, _) => const Text('la page poison')),
                  GoRoute(
                    path: 'aliments',
                    builder: (_, state) => Text('aliments ${state.uri.queryParameters['espece']}'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('says who it is for, what to know, and whom to call', (tester) async {
    await open(tester);
    expect(find.text('Bonjour Léa'), findsOneWidget);
    expect(find.text('Tu gardes Rex pour Camille, du 24 déc. au 2 janv. 2027.'), findsOneWidget);
    expect(find.text('Poulet'), findsOneWidget);
    expect(find.text('Matin et soir'), findsOneWidget);

    await tester.tap(find.text('06 12 34 56 78'));
    await tester.pumpAndSettle();
    expect(opened.single.scheme, 'tel');

    await tester.tap(find.text('Peut-il en manger\u00A0?'));
    await tester.pumpAndSettle();
    expect(find.text('aliments dog'), findsOneWidget);
  });

  testWidgets('a meal is noted, and can be taken back', (tester) async {
    await open(tester);
    expect(find.text("0 sur 2 aujourd'hui"), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Noter').first);
    // What the server has from now on.
    server.sheets['abc'] = sheet(moments: [meal(now)]);
    await tester.pumpAndSettle();
    expect(server.asked, ['note abc rex meal']);
    expect(find.text("Repas de Rex : c'est noté."), findsOneWidget);
    expect(find.text("1 sur 2 aujourd'hui"), findsOneWidget);
    expect(find.text('Noté à 9\u00a0h, par toi'), findsOneWidget);

    // The one that stays on the line, once the message is gone.
    await tester.tap(find.widgetWithText(TextButton, 'Annuler').first);
    await tester.pumpAndSettle();
    expect(server.asked.last, startsWith('forget abc m'));
  });

  testWidgets('another meal so soon asks first, from what the server knows', (tester) async {
    await open(tester);
    // Its people came by in the meantime.
    server.sheets['abc'] = sheet(
      moments: [meal(DateTime(2026, 12, 26, 8, 30), by: null, sitter: 'Camille')],
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Noter').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('à 8\u00a0h\u00a030, par Camille.'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(server.asked, isEmpty);
  });

  testWidgets('what someone else noted is not theirs to erase', (tester) async {
    server.sheets['abc'] = sheet(moments: [meal(now, by: null, sitter: 'Camille')]);
    await open(tester);
    expect(find.text('Noté à 9\u00a0h, par Camille'), findsOneWidget);
    expect(find.text('Annuler'), findsNothing);
  });

  testWidgets('a dose is given once it is time, and can be taken back', (tester) async {
    await open(tester);
    // The one of this evening can wait.
    expect(find.text('20 h · ½ comprimé'), findsOneWidget);
    // What the server has once it is noted.
    server.sheets['abc'] = sheet(
      given: {(day: DateTime(2026, 12, 26), number: 0): (by: 'me', at: now, sitter: 'Léa')},
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Donné'));
    await tester.pumpAndSettle();
    expect(server.asked, ['give abc t1 26/0']);
    expect(find.text('Noté par toi à 9 h'), findsOneWidget);
    expect(find.text('Donné'), findsNothing);

    server.sheets['abc'] = sheet();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(server.asked.last, 'take back abc t1 26/0');
    expect(find.text('Donné'), findsOneWidget);
  });

  testWidgets('a dose that somebody else gave is not to be given again', (tester) async {
    await open(tester);
    server
      ..given = false
      ..sheets['abc'] = sheet(
        given: {(day: DateTime(2026, 12, 26), number: 0): (by: null, at: now, sitter: 'Camille')},
      );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Donné'));
    await tester.pumpAndSettle();
    expect(find.text("Cardalis : c'était déjà noté. Ne redonne rien."), findsOneWidget);
    expect(find.text('Noté par Camille à 9 h'), findsOneWidget);
    expect(find.text('Annuler'), findsNothing);
  });

  testWidgets('once stopped, nothing is noted any more, and it says so', (tester) async {
    await open(tester);
    server
      ..noted = null
      ..given = null
      ..sheets.clear();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Donné'));
    await tester.pumpAndSettle();
    expect(find.textContaining("Ce n'est pas noté"), findsOneWidget);
    expect(find.text('Ce lien ne marche plus'), findsOneWidget);
  });

  testWidgets('without a connection, what was loaded stays, and nothing passes for noted', (
    tester,
  ) async {
    await open(tester);
    server.failure = ClientException('offline');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Donné'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Impossible de contacter le serveur'), findsOneWidget);
    expect(find.text('Donné'), findsOneWidget);
    expect(find.text('Poulet'), findsOneWidget);
  });

  testWidgets('that never opened says why, and tries again', (tester) async {
    server.failure = ClientException('offline');
    await open(tester);
    expect(find.textContaining('Impossible de contacter le serveur'), findsOneWidget);
    server.failure = null;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Bonjour Léa'), findsOneWidget);
  });

  testWidgets('before the first day, there is nothing to tick', (tester) async {
    server.sheets['abc'] = sheet(from: DateTime(2026, 12, 28));
    await open(tester);
    expect(find.textContaining('Ça commence lundi 28 décembre.'), findsOneWidget);
    expect(find.text('Noter'), findsNothing);
    expect(find.text('Donné'), findsNothing);
    expect(find.text('Poulet'), findsOneWidget);
  });

  testWidgets('its people can look at it without noting anything', (tester) async {
    server.sheets['abc'] = sheet(moments: [meal(now)]);
    await open(tester, at: '/garde/abc?apercu');
    expect(find.textContaining('Voici ce que voit Léa.'), findsOneWidget);
    expect(find.text('Noté à 9\u00a0h, par Léa'), findsOneWidget);
    for (final button in tester.widgetList<OutlinedButton>(
      find.ancestor(of: find.text('Noter'), matching: find.byType(OutlinedButton)),
    )) {
      expect(button.onPressed, isNull);
    }
    expect(find.text('Annuler'), findsNothing);
  });

  testWidgets('the red button leads to whom to call', (tester) async {
    await open(tester);
    tester.view.physicalSize = const Size(400, 700);
    await tester.pumpAndSettle();
    expect(find.text('En cas de besoin').hitTestable(), findsNothing);
    await tester.tap(find.text('Urgence'));
    await tester.pumpAndSettle();
    expect(find.text('En cas de besoin').hitTestable(), findsOneWidget);
  });
}
