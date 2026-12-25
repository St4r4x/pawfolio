import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../doses.dart';
import '../models/treatment.dart';
import '../providers/household_provider.dart';

/// Says that a dose needn't be given twice: "Cardalis : déjà noté par Alix à 8 h 12."
Future<void> showAlreadyGiven(
  ScaffoldMessengerState messenger,
  ProviderContainer container,
  Treatment course,
  DoseTick before,
) async {
  try {
    await container.read(householdProvider.future);
  } catch (error) {
    debugPrint('Could not load the household: $error');
  }
  final by = tickLabel(before, container.read(householdNamesProvider));
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text('${course.name} : déjà ${by ?? 'noté'}.'),
        duration: const Duration(seconds: 6),
      ),
    );
}
