import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../error_message.dart';
import '../food_bags.dart';
import '../reminders.dart';
import '../repositories/reminders_repository.dart';
import 'clock_provider.dart';
import 'food_bags_provider.dart';
import 'offline_provider.dart';
import 'pets_provider.dart';

final remindersRepositoryProvider =
    Provider((ref) => RemindersRepository(
    Supabase.instance.client,
    load: ref.watch(offlineCopiesProvider).load,
  ));

final upcomingRemindersProvider = FutureProvider<List<DueItem>>((ref) async {
  final pets = await ref.watch(petsProvider.future);
  final petNamesById = {for (final pet in pets) pet.id: pet.name};
  final inMemory = {
    for (final pet in pets)
      if (pet.isInMemory) pet.id,
  };
  final now = ref.read(clockProvider)();
  // Together, so that a failure is reported once, as it is.
  final [due as List<DueItem>, supplies as List<FoodSupply>] = await Future.wait([
    ref.watch(remindersRepositoryProvider).fetchUpcoming(petNamesById, now: now),
    unlessUnreachable(ref.watch(foodSuppliesProvider.future), const <FoodSupply>[]),
  ]);
  return sortUpcoming([
    for (final item in due)
      if (!inMemory.contains(item.petId)) item,
    for (final supply in supplies) ?DueItem.bag(supply, now: now),
  ]);
});
