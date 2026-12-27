import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../error_message.dart';
import '../../models/care_routine.dart';
import '../../providers/care_routines_provider.dart';

/// Notes that [routine] was done today for the pet called [petName], and offers to take that
/// back. Returns whether it did: otherwise, the user was told why.
Future<bool> doRoutine(
  BuildContext context,
  CareRoutine routine, {
  required String petName,
  ValueChanged<bool>? onLoading,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  Future<bool> attempt({required bool done}) async {
    try {
      await setDone(container, routine, done: done);
      return true;
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
      return false;
    }
  }

  onLoading?.call(true);
  final noted = await attempt(done: true);
  onLoading?.call(false);
  if (!noted) return false;
  unawaited(HapticFeedback.mediumImpact());
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text("${routine.label} : c'est noté pour $petName."),
        duration: const Duration(seconds: 6),
        // Flutter keeps a SnackBar with an action open until dismissed.
        persist: false,
        action: SnackBarAction(label: 'Annuler', onPressed: () => attempt(done: false)),
      ),
    );
  return true;
}
