import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/documents_provider.dart';
import 'package:pawfolio/providers/favorite_vets_provider.dart';
import 'package:pawfolio/providers/offline_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/treatments_provider.dart';
import 'package:pawfolio/providers/vaccinations_provider.dart';
import 'package:pawfolio/providers/vet_visits_provider.dart';
import 'package:pawfolio/providers/weight_entries_provider.dart';
import 'package:pawfolio/repositories/offline_copies.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late StreamController<String?> users;
  late List<String> loaded;

  ProviderContainer start() {
    users = StreamController();
    loaded = [];
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        currentUserIdProvider.overrideWith((ref) => users.stream),
        offlineCopiesProvider.overrideWithValue(
          OfflineCopies(userId: () => 'u1', onLoaded: (_) {}, onNewer: () {}),
        ),
        petsProvider.overrideWith(
          (ref) async => const [
            Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
            Pet(id: 'p2', ownerId: 'u1', name: 'Mina', species: 'cat'),
          ],
        ),
        vaccinationsProvider.overrideWith((ref, petId) async {
          loaded.add('vaccins $petId');
          return [];
        }),
        treatmentsProvider.overrideWith((ref, petId) async => throw Exception('boom')),
        vetVisitsProvider.overrideWith((ref, petId) async => []),
        weightEntriesProvider.overrideWith((ref, petId) async => []),
        documentsProvider.overrideWith((ref, petId) async {
          loaded.add('documents $petId');
          return [];
        }),
        favoriteVetsProvider.overrideWith((ref) async {
          loaded.add('vétos');
          return [];
        }),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(users.close);
    return container;
  }

  test('loads the whole record once the pets are there', () async {
    final container = start();
    container.listen(offlineRecordsProvider, (_, _) {});
    await pumpEventQueue();

    expect(
      loaded,
      unorderedEquals(['vaccins p1', 'vaccins p2', 'documents p1', 'documents p2', 'vétos']),
    );
  });

  test('does not insist without a connection', () async {
    final container = start();
    container.read(copyDateProvider.notifier).report(DateTime(2026));
    container.listen(offlineRecordsProvider, (_, _) {});
    await pumpEventQueue();

    expect(loaded, isEmpty);
  });

  test('forgets the copies on sign-out', () async {
    SharedPreferences.setMockInitialValues({'offline_copy/u1/pets': '{}', 'theme_mode': 'dark'});
    final container = start();
    container.listen(offlineRecordsProvider, (_, _) {});
    final prefs = await SharedPreferences.getInstance();

    users.add('u1');
    await pumpEventQueue();
    expect(prefs.getKeys(), hasLength(2));

    users.add(null);
    await pumpEventQueue();
    expect(prefs.getKeys(), {'theme_mode'});
  });
}
