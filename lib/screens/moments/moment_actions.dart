import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../error_message.dart';
import '../../models/moment.dart';
import '../../models/pet.dart';
import '../../moments.dart';
import '../../providers/clock_provider.dart';
import '../../providers/current_user_id_provider.dart';
import '../../providers/household_provider.dart';
import '../../providers/moments_provider.dart';
import '../../providers/rations_provider.dart';
import '../../widgets/confirm_dialog.dart';

/// Notes that [pet] was just fed or taken out, and offers to take that back. When it seems to
/// have eaten already, asks first: that is what this is for.
Future<void> noteMoment(BuildContext context, Pet pet, MomentKind kind) async {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  void say(Object error) =>
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));

  final Moment moment;
  try {
    final now = container.read(clockProvider)();
    if (kind == MomentKind.meal) {
      final warning = await _warningFor(container, pet, now);
      if (warning != null) {
        if (!context.mounted) return;
        final again = await confirm(
          context,
          title: '${pet.name} a déjà mangé ?',
          message: '$warning Noter un autre repas ?',
          action: 'Noter quand même',
          destructive: false,
        );
        if (!again) return;
      }
    }
    moment = Moment(
      id: const Uuid().v4(),
      petId: pet.id,
      kind: kind,
      at: now,
      by: await readCurrentUserId(container),
    );
    await container.read(momentsRepositoryProvider).create(moment);
  } catch (error) {
    say(error);
    return;
  }
  container.invalidate(momentsProvider);
  unawaited(HapticFeedback.mediumImpact());
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(switch (kind) {
          MomentKind.meal => "Repas de ${pet.name} : c'est noté.",
          MomentKind.walk => "Sortie de ${pet.name} : c'est noté.",
        }),
        duration: const Duration(seconds: 6),
        // Flutter keeps a SnackBar with an action open until dismissed.
        persist: false,
        action: SnackBarAction(
          label: 'Annuler',
          onPressed: () async {
            try {
              await container.read(momentsRepositoryProvider).delete(moment.id);
              container.invalidate(momentsProvider);
            } catch (error) {
              say(error);
            }
          },
        ),
      ),
    );
}

/// What the server says now, rather than what is on screen: someone else may have fed it
/// since.
Future<String?> _warningFor(ProviderContainer container, Pet pet, DateTime now) async {
  // Without someone listening, a provider that waits for another one never gets it.
  final listening = [
    container.listen(momentsProvider, (_, _) {}),
    container.listen(rationProvider(pet.id), (_, _) {}),
    container.listen(householdProvider, (_, _) {}),
  ];
  try {
    if (!container.read(momentsProvider).isLoading) container.invalidate(momentsProvider);
    final moments = await container.read(momentsProvider.future);
    // Only details: without them, there is still something to say.
    final ration = await _orNull(container.read(rationProvider(pet.id).future));
    await _orNull(container.read(householdProvider.future));
    return mealWarning(
      moments.of(pet.id),
      container.read(householdNamesProvider),
      petName: pet.name,
      now: now,
      meals: ration?.meals,
    );
  } finally {
    for (final subscription in listening) {
      subscription.close();
    }
  }
}

Future<T?> _orNull<T>(Future<T> loading) async {
  try {
    return await loading;
  } catch (error) {
    debugPrint('Could not load a detail of the meals: $error');
    return null;
  }
}
