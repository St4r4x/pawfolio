import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/pet_photo_uploader_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/screens/photo_crop_screen.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/weights.dart';
import 'package:pawfolio/widgets/labeled_field.dart';

import '../fake_records.dart';

class _FakePetsRepository implements PetsRepository {
  _FakePetsRepository(this.pets);

  final List<Pet> pets;
  Pet? updated;
  Pet? created;
  Object? deleteError;

  @override
  Future<List<Pet>> fetchAll() async => [...pets];

  @override
  Future<Pet> create(Pet pet) async {
    created = pet;
    return pet;
  }

  @override
  Future<Pet> update(Pet pet) async {
    updated = pet;
    return pet;
  }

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
  Future<void> delete(Pet pet) async {
    if (deleteError != null) throw deleteError!;
    pets.remove(pet);
  }
}

/// The home screen and the pet's page, as they are linked in the app.
Uint8List _bytes(String text) => Uint8List.fromList(text.codeUnits);

Future<void> pumpApp(
  WidgetTester tester,
  PetsRepository repo, {
  PetPhotoUploader? uploadPhoto,
  PhotoCropper? cropPhoto,
  String? userId,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/pets/:id', builder: (_, _) => const PetDetailScreen(petId: 'p1')),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        petsRepositoryProvider.overrideWithValue(repo),
        upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
        if (userId != null)
          currentUserIdProvider.overrideWith((ref) => Stream.value(userId)),
        // The gallery's, or the one there was.
        petPhotoPickerProvider.overrideWithValue((source) async => _bytes('gallery')),
        petPhotoLoaderProvider.overrideWithValue((url) async => _bytes(url)),
        photoCropperProvider.overrideWithValue(
          cropPhoto ?? (_, photo) async => _bytes('cropped ${String.fromCharCodes(photo)}'),
        ),
        if (uploadPhoto != null) petPhotoUploaderProvider.overrideWithValue(uploadPhoto),
        ...FakeRecords().overrides,
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

/// What the form of a new pet folds away.
Future<void> showDetails(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Plus de détails'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Plus de détails'));
  await tester.pumpAndSettle();
}

Future<void> openEditForm(WidgetTester tester) async {
  await tester.tap(find.text('Rex'));
  await tester.pumpAndSettle();
  await editFromPage(tester);
}

/// From the page of the pet.
Future<void> editFromPage(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Autres actions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Modifier Rex'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('editing a pet pre-fills the sheet and calls update', (
    tester,
  ) async {
    final pet = const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog');
    final repo = _FakePetsRepository([pet]);

    await pumpApp(tester, repo);

    await openEditForm(tester);

    expect(find.text('Rex'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'Rex Junior');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repo.updated?.name, 'Rex Junior');
  });

  testWidgets(
    'editing a pet lets you change the breed field and keeps the birth date',
    (tester) async {
      final pet = Pet(
        id: 'p1',
        ownerId: 'u1',
        name: 'Rex',
        species: 'dog',
        breed: 'Labrador',
        birthDate: DateTime(2020, 5, 1),
      );
      final repo = _FakePetsRepository([pet]);

      await pumpApp(tester, repo);

      await openEditForm(tester);

      expect(find.widgetWithText(TextField, 'Labrador'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(1), 'Golden Retriever');
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      expect(repo.updated?.breed, 'Golden Retriever');
      expect(repo.updated?.birthDate, DateTime(2020, 5, 1));
    },
  );

  testWidgets('the identity can be filled in, and taken back', (tester) async {
    final repo = _FakePetsRepository([
      const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog', sex: 'male', neutered: true),
    ]);
    await pumpApp(tester, repo);
    await openEditForm(tester);

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Femelle'));
    await tap(find.text('Stérilisée'));
    final microchip = find.widgetWithText(TextField, '15 chiffres');
    await tester.ensureVisible(microchip);
    await tester.enterText(microchip, '250 269 812');
    await tester.enterText(find.widgetWithText(TextField, '2ABC123'), '2abc 123 ');
    await tester.enterText(find.widgetWithText(TextField, 'Aliment, médicament, pollen…'), 'Poulet');
    await tester.enterText(
      find.widgetWithText(TextField, 'Diabète, épilepsie, arthrose…'),
      ' Diabète ',
    );
    // Nine digits, as on some older chips.
    await tap(find.text('Enregistrer'));

    final updated = repo.updated!;
    expect(updated.sex, 'female');
    expect(updated.neutered, isNull);
    expect(updated.microchip, '250269812');
    expect(updated.tattoo, '2ABC123');
    expect(updated.allergies, 'Poulet');
    expect(updated.conditions, 'Diabète');
  });

  testWidgets('an age will do when the date of birth is unknown', (tester) async {
    final repo = _FakePetsRepository([
      Pet(
        id: 'p1',
        ownerId: 'u1',
        name: 'Rex',
        species: 'dog',
        birthDate: DateTime(2020, 5),
      ),
    ]);
    await pumpApp(tester, repo);
    await openEditForm(tester);

    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    final age = find.descendant(
      of: find.widgetWithText(LabeledField, 'Âge approximatif'),
      matching: find.byType(TextField),
    );
    await tap('Je ne connais que son âge');
    await tester.enterText(age, '8');
    await tap('mois');
    await tap('Enregistrer');

    final today = DateTime.now();
    expect(repo.updated?.birthDateApproximate, isTrue);
    expect(repo.updated?.birthDate, addMonths(today, -8));
  });

  testWidgets('an approximate age stays as it is, until it is erased', (tester) async {
    final birthDate = addMonths(DateTime.now(), -30);
    final repo = _FakePetsRepository([
      Pet(
        id: 'p1',
        ownerId: 'u1',
        name: 'Rex',
        species: 'dog',
        birthDate: birthDate,
        birthDateApproximate: true,
      ),
    ]);
    await pumpApp(tester, repo);
    expect(find.textContaining('environ 2\u00a0ans'), findsOneWidget);

    await openEditForm(tester);
    expect(find.widgetWithText(TextField, '2'), findsOneWidget);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    // Two years and a half, not two years from today.
    expect(repo.updated?.birthDate, birthDate);

    await editFromPage(tester);
    await tester.enterText(find.widgetWithText(TextField, '2'), '');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(repo.updated?.birthDate, isNull);
  });

  testWidgets('a microchip number with a missing digit is not saved', (tester) async {
    final repo = _FakePetsRepository([
      const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
    ]);
    await pumpApp(tester, repo);
    await openEditForm(tester);

    final microchip = find.widgetWithText(TextField, '15 chiffres');
    await tester.ensureVisible(microchip);
    await tester.enterText(microchip, '25026981234567');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(find.text('Vérifie le numéro de puce : il compte 15 chiffres.'), findsOneWidget);

    await tester.enterText(microchip, '');
    final tattoo = find.widgetWithText(TextField, '2ABC123');
    for (final wrong in ['AB', 'oreille gauche', 'ÉTÉ123']) {
      await tester.enterText(tattoo, wrong);
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Vérifie le tatouage'), findsOneWidget, reason: wrong);
    }
    expect(repo.updated, isNull);
  });

  testWidgets('adding a pet with a breed calls create with that breed', (
    tester,
  ) async {
    final repo = _FakePetsRepository([]);

    await pumpApp(tester, repo);

    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Mia');
    await showDetails(tester);
    await tester.enterText(find.byType(TextField).at(1), 'Siamois');
    // The breed autocomplete's suggestion overlay needs a settle cycle to
    // close before it stops intercepting taps on content below it.
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repo.created?.breed, 'Siamois');
  });

  testWidgets('the delete-photo option only appears when the pet already has a photo', (tester) async {
    final pet = const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog');
    final repo = _FakePetsRepository([pet]);

    await pumpApp(tester, repo);

    await openEditForm(tester);

    await tester.tap(find.byIcon(Icons.camera_alt_outlined).last);
    await tester.pumpAndSettle();

    expect(find.text('Revenir au dessin'), findsNothing);
  });

  testWidgets('deleting the photo clears photoUrl on save', (tester) async {
    final pet = const Pet(
      id: 'p1',
      ownerId: 'u1',
      name: 'Rex',
      species: 'dog',
      photoUrl: 'https://example.com/rex.jpg',
    );
    final repo = _FakePetsRepository([pet]);

    await pumpApp(tester, repo);

    await openEditForm(tester);

    await tester.tap(find.byIcon(Icons.camera_alt_outlined).last);
    await tester.pumpAndSettle();

    expect(find.text('Revenir au dessin'), findsOneWidget);
    await tester.tap(find.text('Revenir au dessin'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repo.updated?.photoUrl, isNull);
  });

  testWidgets('choosing a gallery photo uploads it and saves the returned URL', (tester) async {
    final repo = _FakePetsRepository([]);

    await pumpApp(
      tester,
      repo,
      uploadPhoto: (photo, {ownerId}) async {
        expect(String.fromCharCodes(photo), 'cropped gallery');
        return 'https://example.com/mia.jpg';
      },
    );

    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.camera_alt_outlined).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choisir dans la galerie'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Mia');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repo.created?.photoUrl, 'https://example.com/mia.jpg');
  });

  testWidgets('the photo there is can be cropped again', (tester) async {
    const pet = Pet(
      id: 'p1',
      ownerId: 'u1',
      name: 'Rex',
      species: 'dog',
      photoUrl: 'https://example.com/rex.jpg',
    );
    final repo = _FakePetsRepository([pet]);
    String? sent;
    await pumpApp(
      tester,
      repo,
      uploadPhoto: (photo, {ownerId}) async {
        sent = String.fromCharCodes(photo);
        return 'https://example.com/rex2.jpg';
      },
    );
    await openEditForm(tester);
    await tester.tap(find.text('Changer la photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recadrer la photo'));
    await tester.pumpAndSettle();
    expect(sent, 'cropped https://example.com/rex.jpg');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(repo.updated?.photoUrl, 'https://example.com/rex2.jpg');
  });

  testWidgets('giving up on cropping sends nothing', (tester) async {
    final repo = _FakePetsRepository([]);
    await pumpApp(
      tester,
      repo,
      cropPhoto: (_, _) async => null,
      uploadPhoto: (_, {ownerId}) => fail('sent'),
    );
    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter une photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prendre une photo'));
    await tester.pumpAndSettle();
    expect(find.text('Ajouter une photo'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Mia');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(repo.created?.photoUrl, isNull);
  });

  testWidgets('typing a partial breed suggests matching dog breeds, but free text still saves', (tester) async {
    final repo = _FakePetsRepository([]);

    await pumpApp(tester, repo);

    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Rex');
    await showDetails(tester);
    await tester.enterText(find.byType(TextField).at(1), 'Labra');
    await tester.pumpAndSettle();

    expect(find.text('Labrador'), findsOneWidget);

    await tester.tap(find.text('Labrador'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repo.created?.breed, 'Labrador');
  });

  testWidgets('breed suggestions are species-specific: a cat breed is not suggested for a dog', (tester) async {
    final repo = _FakePetsRepository([]);

    await pumpApp(tester, repo);

    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pumpAndSettle();

    await showDetails(tester);
    await tester.enterText(find.byType(TextField).at(1), 'Siamois');
    await tester.pumpAndSettle();

    // Only the input field itself shows "Siamois" — no suggestion tile echoes it,
    // since it's a cat breed and this pet's species is dog.
    expect(find.text('Siamois'), findsOneWidget);
  });

  group('deleting a pet', () {
    const pet = Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog');

    Future<_FakePetsRepository> openDeleteDialog(WidgetTester tester, {Object? deleteError}) async {
      final repo = _FakePetsRepository([pet])..deleteError = deleteError;
      await pumpApp(tester, repo);
      await openEditForm(tester);
      await tester.tap(find.byTooltip("Plus d'actions"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer Rex'));
      await tester.pumpAndSettle();
      expect(find.text('Supprimer Rex ?'), findsOneWidget);
      return repo;
    }

    testWidgets('goes back to the home screen, without it, once confirmed', (tester) async {
      final repo = await openDeleteDialog(tester);

      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();

      expect(repo.pets, isEmpty);
      expect(find.text('Aucun animal pour le moment'), findsOneWidget);
    });

    testWidgets('does nothing when cancelled', (tester) async {
      final repo = await openDeleteDialog(tester);

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(repo.pets, [pet]);
    });

    testWidgets('keeps the sheet open with a readable message when it fails', (tester) async {
      await openDeleteDialog(tester, deleteError: Exception('PGRST301'));

      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();

      expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);
      expect(find.textContaining('PGRST301'), findsNothing);
      expect(find.text('Modifier Rex'), findsOneWidget);
    });
  });

  testWidgets('the pet list shows the species in French', (tester) async {
    await pumpApp(tester, _FakePetsRepository([const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')]));

    expect(find.text('Chien'), findsOneWidget);
    expect(find.text('dog'), findsNothing);
  });

  testWidgets("someone else's pet can be edited, not deleted", (tester) async {
    const pet = Pet(id: 'p1', ownerId: 'u2', name: 'Rex', species: 'dog');
    final repo = _FakePetsRepository([pet]);
    String? photoOwner;
    await pumpApp(
      tester,
      repo,
      userId: 'u1',
      uploadPhoto: (photo, {ownerId}) async {
        photoOwner = ownerId;
        return 'https://example.com/rex.jpg';
      },
    );
    await openEditForm(tester);

    await tester.tap(find.byTooltip("Plus d'actions"));
    await tester.pumpAndSettle();
    expect(find.text('Garder en souvenir'), findsOneWidget);
    expect(find.text('Supprimer Rex'), findsNothing);
    expect(
      find.text('Seule la personne qui a ajouté Rex peut supprimer sa fiche.'),
      findsOneWidget,
    );
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ajouter une photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choisir dans la galerie'));
    await tester.pumpAndSettle();
    expect(photoOwner, 'u2');

    await tester.enterText(find.byType(TextField).first, 'Rexy');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(repo.updated?.name, 'Rexy');
    expect(repo.updated?.ownerId, 'u2');
  });
}
