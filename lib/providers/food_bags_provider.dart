import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../feeding.dart';
import '../food_bags.dart';
import '../models/food_bag.dart';
import '../models/pet.dart';
import '../repositories/food_bags_repository.dart';
import 'clock_provider.dart';
import 'current_user_id_provider.dart';
import 'offline_provider.dart';
import 'outbox_provider.dart';
import 'pets_provider.dart';
import 'rations_provider.dart';
import 'weight_entries_provider.dart';

final foodBagsRepositoryProvider = Provider(
  (ref) => FoodBagsRepository(
    Supabase.instance.client,
    load: ref.watch(offlineCopiesProvider).load,
    save: ref.watch(outboxProvider).save,
  ),
);

/// Those of every pet.
final foodBagsProvider = FutureProvider<List<FoodBag>>((ref) {
  // Watched only to invalidate this cache when the signed-in user changes;
  // the id itself isn't used (see current_user_id_provider.dart).
  ref.watch(currentUserIdProvider);
  return ref.watch(foodBagsRepositoryProvider).fetchAll();
});

/// How much dry food a pet is given a day, in grams. Zero when it has none, or when its ration
/// isn't known.
final dryGramsProvider = FutureProvider.family<int, String>((ref, petId) async {
  final pets = ref.watch(petsProvider.future);
  final ration = ref.watch(rationProvider(petId).future);
  final weights = ref.watch(weightEntriesProvider(petId).future);
  // Together first, so that a failure is reported once, as it is.
  await Future.wait<void>([pets, ration, weights]);
  final pet = (await pets).where((pet) => pet.id == petId).firstOrNull;
  return switch ((pet, await ration, (await weights).firstOrNull)) {
    (final pet?, final ration?, final weight?) when canBeFed(pet) =>
      DailyRation.of(pet, ration, weight.weightKg, now: ref.read(clockProvider)())?.dry ?? 0,
    _ => 0,
  };
});

/// Each bag, with those who eat from it: their rations follow their weight and their age, and
/// so does the day it runs out.
final foodSuppliesProvider = FutureProvider<List<FoodSupply>>((ref) async {
  final bags = await ref.watch(foodBagsProvider.future);
  if (bags.isEmpty) return const [];
  final pets = {for (final pet in await ref.watch(petsProvider.future)) pet.id: pet};
  final fed = {
    for (final bag in bags)
      for (final petId in [bag.petId, ...bag.others])
        if (pets[petId] case final Pet pet) pet,
  }.toList();
  final grams = await Future.wait([
    for (final pet in fed) ref.watch(dryGramsProvider(pet.id).future),
  ]);
  return [
    for (final bag in bags)
      FoodSupply(bag, [
        // In this order: see [FoodSupply.eaters].
        for (final petId in [bag.petId, ...bag.others])
          for (final (index, pet) in fed.indexed)
            if (pet.id == petId && grams[index] > 0) (pet: pet, grams: grams[index]),
      ]),
  ];
});
