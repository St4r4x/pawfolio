import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../reminders.dart';
import '../repositories/reminders_repository.dart';
import 'clock_provider.dart';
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
  final items = await ref.watch(remindersRepositoryProvider).fetchUpcoming(
    petNamesById,
    now: ref.read(clockProvider)(),
  );
  return sortUpcoming(items.where((item) => !inMemory.contains(item.petId)).toList());
});
