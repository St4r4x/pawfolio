import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../doses.dart';
import '../../error_message.dart';
import '../../models/moment.dart';
import '../../models/sitter_sheet.dart';
import '../../models/treatment.dart';
import '../../moments.dart';
import '../../providers/clock_provider.dart';
import '../../providers/sittings_provider.dart';
import '../../repositories/sitter_repository.dart';
import '../moments/moment_actions.dart';

/// What the database calls whoever has the link. The others come with their first name.
const sitterId = 'me';
const _names = {sitterId: 'toi'};

const _refused = "Ce n'est pas noté : la garde est finie, ou ton accès a été arrêté.";

/// Notes a meal or a walk for whoever has the link that ends with [secret].
Future<void> noteForSitter(
  BuildContext context,
  String secret,
  PetInCare it,
  MomentKind kind,
) {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final repository = container.read(sitterRepositoryProvider);
  void refresh() => container.invalidate(sitterSheetProvider(secret));
  return confirmAndNote(
    context,
    it.pet,
    kind,
    // What the server says now, rather than what is on screen: its people may be back.
    warning: () async {
      final sheet = await repository.fetch(secret);
      final its = sheet?.pets.where((other) => other.pet.id == it.pet.id).firstOrNull;
      return its == null
          ? null
          : mealWarning(
              its.moments,
              _names,
              petName: its.pet.name,
              now: container.read(clockProvider)(),
              meals: its.mealsPerDay,
            );
    },
    note: () async {
      final id = await repository.note(secret, it.pet.id, kind);
      if (id == null) {
        refresh();
        messenger.showSnackBar(const SnackBar(content: Text(_refused)));
      }
      return id;
    },
    takeBack: (id) => repository.forget(secret, id),
    refresh: refresh,
  );
}

/// Notes that a dose was given, or says that somebody already had.
Future<void> giveForSitter(
  BuildContext context,
  String secret,
  Treatment course,
  Dose dose,
) => _tell(context, secret, (repository, messenger) async {
  switch (await repository.give(secret, course.id, dose)) {
    case true:
      unawaited(HapticFeedback.mediumImpact());
    case false:
      messenger.showSnackBar(
        SnackBar(content: Text("${course.name} : c'était déjà noté. Ne redonne rien.")),
      );
    case null:
      messenger.showSnackBar(const SnackBar(content: Text(_refused)));
  }
});

Future<void> takeBackForSitter(
  BuildContext context,
  String secret,
  Treatment course,
  Dose dose,
) => _tell(context, secret, (repository, _) => repository.takeBack(secret, course.id, dose));

/// Erases a meal or a walk noted by mistake.
Future<void> forgetForSitter(BuildContext context, String secret, Moment moment) =>
    _tell(context, secret, (repository, _) => repository.forget(secret, moment.id));

/// Does something on the server, then shows what it has now, or says why it failed.
Future<void> _tell(
  BuildContext context,
  String secret,
  Future<void> Function(SitterRepository repository, ScaffoldMessengerState messenger) action,
) async {
  final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await action(container.read(sitterRepositoryProvider), messenger);
    container.invalidate(sitterSheetProvider(secret));
    // Until it shows: the button must not come back in the meantime.
    await container.read(sitterSheetProvider(secret).future);
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
  }
}
