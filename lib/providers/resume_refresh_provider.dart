import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'clock_provider.dart';
import 'documents_provider.dart';
import 'favorite_vets_provider.dart';
import 'household_provider.dart';
import 'pets_provider.dart';
import 'treatments_provider.dart';
import 'vaccinations_provider.dart';
import 'vet_visits_provider.dart';
import 'weight_entries_provider.dart';

/// Shorter absences, such as taking a photo, are not worth asking the server.
const _longEnough = Duration(minutes: 1);

/// Loads everything again when the user comes back to the app: someone in the
/// household may have changed it, and yesterday's "demain" is today. What is on
/// screen stays there until the answer comes. Watched by the app's root widget.
final resumeRefreshProvider = Provider<void>((ref) {
  final now = ref.watch(clockProvider);
  DateTime? leftAt;
  final listener = AppLifecycleListener(
    onHide: () => leftAt = now(),
    onShow: () {
      final since = leftAt;
      if (since == null || now().difference(since) < _longEnough) return;
      // Reminders follow the pets.
      ref.invalidate(petsProvider);
      ref.invalidate(vaccinationsProvider);
      ref.invalidate(treatmentsProvider);
      ref.invalidate(vetVisitsProvider);
      ref.invalidate(weightEntriesProvider);
      ref.invalidate(documentsProvider);
      ref.invalidate(favoriteVetsProvider);
      ref.invalidate(householdProvider);
    },
  );
  ref.onDispose(listener.dispose);
});
