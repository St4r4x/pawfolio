import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/account_provider.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/pet_photo_uploader_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/screens/onboarding/onboarding_screen.dart';
import 'package:pawfolio/screens/photo_crop_screen.dart';
import 'package:pawfolio/weights.dart';
import 'package:pawfolio/widgets/labeled_field.dart';

import '../fake_account.dart';
import '../fake_records.dart';

class _FakePetsRepository implements PetsRepository {
  Pet? created;
  Object? createError;

  @override
  Future<List<Pet>> fetchAll() async => [];

  @override
  Future<Pet> create(Pet pet) async {
    if (createError != null) throw createError!;
    created = pet;
    return Pet(id: 'new', ownerId: 'u1', name: pet.name, species: pet.species);
  }

  @override
  Future<Pet> update(Pet pet) async => pet;

  @override
  Future<void> setTargetWeight(String petId, WeightRange? range) async {}

  @override
  Future<void> setWeighing(String petId, WeighingPlan? plan) async {}

  @override
  Future<void> setBodyCheck(String petId, BodyCheck? check) async {}

  @override
  Future<void> postponeWeighing(String petId, DateTime until) async {}

  @override
  Future<void> setDiedOn(String petId, DateTime? date) async {}

  @override
  Future<void> setCare(String petId, PetCare care) async {}

  @override
  Future<void> delete(Pet pet) async {}
}

void main() {
  late _FakePetsRepository pets;
  late FakeAccount account;
  late FakeRecords records;

  setUp(() {
    records = FakeRecords();
    pets = _FakePetsRepository();
    account = FakeAccount();
  });

  Future<ProviderContainer> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        petsRepositoryProvider.overrideWithValue(pets),
        accountRepositoryProvider.overrideWithValue(account),
        currentUserIdProvider.overrideWith((ref) => Stream.value('u1')),
        ...records.overrides,
        upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
        petPhotoPickerProvider.overrideWithValue((_) async => Uint8List(3)),
        photoCropperProvider.overrideWithValue((_, photo) async => photo),
        petPhotoUploaderProvider.overrideWithValue(
          (_, {ownerId}) async => 'https://example.com/pet-photos/rex.jpg',
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(currentUserIdProvider, (_, _) {});
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: '/onboarding',
            routes: [
              GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
              GoRoute(path: '/', builder: (_, _) => const Text('Home')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> goToPetStep(WidgetTester tester) async {
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
  }

  /// Below the fold.
  Future<void> addPet(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Ajouter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter'));
  }

  testWidgets('saves the first name, then asks about the pet', (tester) async {
    await open(tester);
    expect(find.bySemanticsLabel('Étape 1 sur 3'), findsOneWidget);

    await tester.enterText(find.byType(TextField), ' Camille ');
    await goToPetStep(tester);

    expect(account.calls, ['prénom Camille']);
    expect(find.text('Ton premier animal'), findsOneWidget);
    expect(find.bySemanticsLabel('Étape 2 sur 3'), findsOneWidget);
  });

  testWidgets('starts from the name on the Google account', (tester) async {
    account.googleFirstName = 'Camille';
    await open(tester);
    expect(find.text('Camille'), findsOneWidget);

    await goToPetStep(tester);
    expect(account.calls, ['prénom Camille']);
  });

  testWidgets('goes on even if saving the first name fails', (tester) async {
    account.error = Exception('boom');
    await open(tester);

    await tester.enterText(find.byType(TextField), 'Camille');
    await goToPetStep(tester);

    expect(find.text('Ton premier animal'), findsOneWidget);
  });

  testWidgets('going back keeps what was typed', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'Camille');
    await goToPetStep(tester);
    await tester.enterText(find.byType(TextField).first, 'Rex');

    await tester.tap(find.byTooltip('Étape précédente'));
    await tester.pumpAndSettle();
    expect(find.text('Camille'), findsOneWidget);

    await goToPetStep(tester);
    expect(find.text('Rex'), findsOneWidget);

    // The phone's own back button does the same.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Bienvenue sur Pawfolio'), findsOneWidget);
  });

  testWidgets('creates the pet, with its photo, and goes home', (tester) async {
    final container = await open(tester);
    await goToPetStep(tester);

    await tester.tap(find.text('Ajouter une photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choisir dans la galerie'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Mia');
    await tester.tap(find.text('Chat'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'Maine Coon');
    await tester.pumpAndSettle();
    await addPet(tester);
    await tester.pumpAndSettle();

    expect(pets.created?.name, 'Mia');
    expect(pets.created?.species, 'cat');
    expect(pets.created?.photoUrl, 'https://example.com/pet-photos/rex.jpg');
    expect(pets.created?.breed, 'Maine Coon');
    // Seen by now, whatever comes next: the pet must not be added twice.
    expect(account.calls, ['accueil terminé']);
    expect(container.read(onboardingSeenProvider), 'u1');

    expect(find.text('Le dernier vaccin de Mia'), findsOneWidget);
    expect(find.byTooltip('Étape précédente'), findsNothing);
    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('ends on the last vaccine of the pet', (tester) async {
    await open(tester);
    await goToPetStep(tester);
    await tester.enterText(find.byType(TextField).first, 'Rex');
    await addPet(tester);
    await tester.pumpAndSettle();

    // Closed without a vaccine: still time for one.
    await tester.tap(find.text('Ajouter un vaccin'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(find.text('Le dernier vaccin de Rex'), findsOneWidget);

    await tester.tap(find.text('Ajouter un vaccin'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(LabeledField, 'Nom du vaccin'), 'Rage');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(records.vaccinations.rows.single.name, 'Rage');
    expect(records.vaccinations.rows.single.petId, 'new');
    expect(find.text('Le carnet de Rex est ouvert'), findsOneWidget);
    await tester.tap(find.text('Terminer'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('starts over for another pet, without going back to the first', (tester) async {
    await open(tester);
    await goToPetStep(tester);
    await tester.enterText(find.byType(TextField).first, 'Rex');
    await tester.enterText(find.byType(TextField).last, 'Beagle');
    await addPet(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ajouter un autre animal'));
    await tester.pumpAndSettle();
    expect(find.text('Un autre animal'), findsOneWidget);
    expect(find.text('Rex'), findsNothing);
    expect(find.text('Beagle'), findsNothing);
    expect(find.byTooltip('Étape précédente'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'Mia');
    await tester.tap(find.text('Chat'));
    await tester.pump();
    await addPet(tester);
    await tester.pumpAndSettle();
    expect((pets.created?.name, pets.created?.species, pets.created?.breed), ('Mia', 'cat', null));
    expect(find.text('Le dernier vaccin de Mia'), findsOneWidget);

    // Having second thoughts about a third one.
    await tester.tap(find.text('Ajouter un autre animal'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(account.calls.where((call) => call == 'accueil terminé'), hasLength(2));
  });

  testWidgets('skipping goes home without a pet, even offline', (tester) async {
    account.error = Exception('boom');
    final container = await open(tester);
    await goToPetStep(tester);

    await tester.ensureVisible(find.text('Plus tard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();

    expect(pets.created, isNull);
    expect(find.text('Home'), findsOneWidget);
    expect(container.read(onboardingSeenProvider), 'u1');
  });

  testWidgets('asks for the missing name', (tester) async {
    await open(tester);
    await goToPetStep(tester);

    await addPet(tester);
    await tester.pump();

    expect(find.text('Indique le nom de ton animal.'), findsOneWidget);
    expect(pets.created, isNull);
  });

  testWidgets('stays on the pet step when creating the pet fails', (tester) async {
    pets.createError = http.ClientException('boom');
    await open(tester);
    await goToPetStep(tester);

    await tester.enterText(find.byType(TextField).first, 'Rex');
    await addPet(tester);
    await tester.pump();

    expect(
      find.text('Impossible de contacter le serveur. Vérifie ta connexion.'),
      findsOneWidget,
    );
    expect(find.text('Ajouter'), findsOneWidget);
    expect(account.calls, isEmpty);
  });
}
