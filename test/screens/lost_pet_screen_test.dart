import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/link_opener_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/picture_sharer_provider.dart';
import 'package:pawfolio/screens/lost/lost_pet_screen.dart';
import 'package:pawfolio/screens/lost/lost_poster.dart';
import 'package:pawfolio/widgets/labeled_field.dart';

import '../fake_records.dart';

const _rex = Pet(
  id: 'rex',
  ownerId: 'u1',
  name: 'Rex',
  species: 'dog',
  sex: 'male',
  microchip: '250269812345678',
);
const _noisette = Pet(
  id: 'noisette',
  ownerId: 'u1',
  name: 'Noisette',
  species: 'rabbit',
  care: (meals: null, habits: null, contact: 'Camille, 06 12 34 56 78'),
);
const _mia = Pet(
  id: 'mia',
  ownerId: 'u1',
  name: 'Mia',
  species: 'cat',
  photoUrl: 'https://example.com/mia.jpg',
  care: (meals: null, habits: null, contact: 'Camille, 06 12 34 56 78'),
);

class _SlowClient extends Fake implements HttpClient {
  _SlowClient(this.answer);

  final Future<HttpClientResponse> answer;

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _SlowRequest(answer);
}

class _SlowRequest extends Fake implements HttpClientRequest {
  _SlowRequest(this.answer);

  final Future<HttpClientResponse> answer;

  @override
  Future<HttpClientResponse> close() => answer;
}

void main() {
  late List<(Uint8List, String)> shared;
  late List<Uri> opened;
  Object? failure;

  setUp(() {
    shared = [];
    opened = [];
    failure = null;
  });

  Future<void> open(
    WidgetTester tester, {
    String id = 'rex',
    List<Pet> pets = const [_rex, _noisette],
  }) async {
    tester.view
      ..physicalSize = const Size(400, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...FakeRecords().overrides,
          petsProvider.overrideWith((ref) async => pets),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 24, 15)),
          linkOpenerProvider.overrideWithValue((link) async => opened.add(link)),
          pictureSharerProvider.overrideWithValue((png, name) async {
            if (failure case final failure?) throw failure;
            shared.add((png, name));
          }),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, _) => LostPetScreen(petId: id)),
              GoRoute(path: '/vets', builder: (_, _) => const Text('La page des vétos')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(LabeledField, label);
  Finder onPoster(String text) =>
      find.descendant(of: find.byType(LostPoster), matching: find.textContaining(text));

  Future<void> share(WidgetTester tester) async {
    // Drawing a picture takes real time.
    await tester.runAsync(() async {
      await tester.tap(find.text("Partager l'affiche"));
      for (var i = 0; i < 20 && shared.isEmpty; i++) {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
  }

  testWidgets('shares a poster with what was filled in', (tester) async {
    await open(tester);
    expect(find.text('Rex est perdu'), findsOneWidget);
    // Known from what is written for the sitter, even on another pet's sheet.
    expect(onPoster('06 12 34 56 78'), findsOneWidget);
    expect(onPoster('Perdu le jeudi 24 décembre'), findsOneWidget);
    expect(onPoster('Identifié par une puce'), findsOneWidget);
    expect(onPoster('250'), findsNothing);

    await tester.enterText(field('Vu pour la dernière fois (facultatif)'), 'Parc de la Colline');
    await tester.enterText(field('Pour le reconnaître (facultatif)'), 'Collier rouge');
    await tester.pump();
    expect(onPoster('Perdu le jeudi 24 décembre\nParc de la Colline'), findsOneWidget);
    expect(onPoster('Collier rouge'), findsOneWidget);

    await share(tester);
    final (png, name) = shared.single;
    expect(name, 'Rex, perdu');
    final picture = ByteData.sublistView(png);
    // A PNG says how large it is right after its signature: twice an A4 sheet in points.
    expect((picture.getUint32(16), picture.getUint32(20)), (1190, 1684));
  });

  testWidgets('says so when the photo does not load', (tester) async {
    // Tests have no network.
    await open(tester, id: 'mia', pets: const [_mia]);
    expect(find.text('Ajoute sa photo'), findsNothing);
    await tester.tap(find.text("Sa photo ne s'est pas chargée"));
    await tester.pumpAndSettle();
    expect(find.text("Sa photo ne s'est pas chargée"), findsOneWidget);

    // It is not worth keeping the poster from leaving.
    await share(tester);
    expect(shared, hasLength(1));
  });

  testWidgets('does not leave without the photo unannounced', (tester) async {
    final answer = Completer<HttpClientResponse>();
    debugNetworkImageHttpClientProvider = () => _SlowClient(answer.future);
    await open(tester, id: 'mia', pets: const [_mia]);
    debugNetworkImageHttpClientProvider = null;
    expect(find.text("Sa photo ne s'est pas chargée"), findsNothing);
    await tester.tap(find.text("Partager l'affiche"));
    await tester.pump();
    answer.completeError(const SocketException('gone'));
    await tester.pumpAndSettle();
    expect(shared, isEmpty);
    expect(find.textContaining('partage sans elle'), findsOneWidget);
  });

  testWidgets('needs a number to call', (tester) async {
    await open(tester, pets: const [_rex]);
    await tester.tap(find.text("Partager l'affiche"));
    await tester.pumpAndSettle();
    expect(find.text('Indique le numéro à appeler.'), findsOneWidget);
    expect(shared, isEmpty);

    await tester.enterText(field('Numéro à appeler'), '0700000000');
    await share(tester);
    expect(find.text('Indique le numéro à appeler.'), findsNothing);
    expect(shared, hasLength(1));
  });

  testWidgets('says so when the poster can not be shared', (tester) async {
    failure = Exception('boom');
    await open(tester);
    await share(tester);
    expect(find.text("Partager l'affiche"), findsOneWidget);
    expect(find.textContaining('Une erreur'), findsOneWidget);
  });

  testWidgets('gives the number of a tattoo to declare, not to strangers', (tester) async {
    await open(
      tester,
      id: 'old',
      pets: const [
        Pet(id: 'old', ownerId: 'u1', name: 'Vieux', species: 'cat', tattoo: '2ABC123'),
      ],
    );
    expect(find.textContaining('Son tatouage : 2ABC123'), findsOneWidget);
    expect(find.textContaining("Son numéro de tatouage n'y est pas exprès"), findsOneWidget);
    expect(onPoster('Identifié par un tatouage'), findsOneWidget);
    expect(onPoster('2ABC123'), findsNothing);
  });

  testWidgets('says whom to tell', (tester) async {
    await open(tester);
    expect(find.textContaining('Sa puce : 250 269 812 345 678'), findsOneWidget);
    await tester.tap(find.textContaining("L'I-CAD, le fichier"));
    expect(opened, [Uri.parse('https://www.i-cad.fr')]);

    await tester.tap(find.text('Les vétérinaires autour'));
    await tester.pumpAndSettle();
    expect(find.text('La page des vétos'), findsOneWidget);
  });

  testWidgets('only dogs and cats are in the national register', (tester) async {
    await open(tester, id: 'noisette');
    expect(find.text('Ta mairie'), findsOneWidget);
    expect(find.textContaining("L'I-CAD, le fichier"), findsNothing);
  });

  testWidgets('says so when the pet does not exist any more', (tester) async {
    await open(tester, id: 'autre');
    expect(find.text("Cet animal n'est plus là."), findsOneWidget);
  });
}
