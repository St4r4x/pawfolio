import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../models/pet.dart';
import '../providers/clock_provider.dart';
import '../providers/favorite_vets_provider.dart';
import '../providers/treatments_provider.dart';
import '../providers/vaccinations_provider.dart';
import '../providers/vet_visits_provider.dart';
import '../providers/weight_entries_provider.dart';
import 'pet_csv_export.dart';
import 'pet_export_data.dart';
import 'pet_json_export.dart';
import 'pet_pdf_export.dart';
import 'share_file.dart';

/// Fetches one pet's records, builds the requested format ('pdf'/'csv', else
/// json), and hands it to the platform's share sheet.
typedef PetExporter = Future<void> Function(Pet pet, String format);

final petExporterProvider = Provider<PetExporter>(
  (ref) => (pet, format) async {
    final data = await _fetchExportData(ref, pet, withPhoto: format == 'pdf');
    final (content, mimeType) = switch (format) {
      'pdf' => (await _pdf(ref, data), 'application/pdf'),
      'csv' => (utf8.encode(buildPetExportCsv(data)), 'text/csv'),
      _ => (utf8.encode(buildPetExportJson(data)), 'application/json'),
    };
    await shareFile(content, mimeType, '${pet.name}.$format');
  },
);

/// The same for every pet at once: a PDF each, to read, and one file with everything
/// for another app.
typedef AllPetsExporter = Future<void> Function(List<Pet> pets);

final allPetsExporterProvider = Provider<AllPetsExporter>(
  (ref) => (pets) async {
    final all = [for (final pet in pets) await _fetchExportData(ref, pet, withPhoto: true)];
    await shareFiles([
      for (final (index, data) in all.indexed)
        (
          content: await _pdf(ref, data),
          mimeType: 'application/pdf',
          // Numbered: two pets may have the same name.
          name: '${index + 1}. ${data.pet.name}.pdf',
        ),
      (
        content: utf8.encode(buildAllPetsExportJson(all)),
        mimeType: 'application/json',
        name: 'Pawfolio.json',
      ),
    ]);
  },
);

Future<Uint8List> _pdf(Ref ref, PetExportData data) =>
    buildPetExportPdf(data, now: ref.read(clockProvider)());

Future<PetExportData> _fetchExportData(Ref ref, Pet pet, {required bool withPhoto}) async {
  final vaccinations = ref.read(vaccinationsProvider(pet.id).future);
  final treatments = ref.read(treatmentsProvider(pet.id).future);
  final weightEntries = ref.read(weightEntriesProvider(pet.id).future);
  final vetVisits = ref.read(vetVisitsProvider(pet.id).future);
  final vets = _loadVetNames(ref);
  final photo = withPhoto ? _loadPhoto(pet.photoUrl) : null;
  return PetExportData(
    pet: pet,
    vaccinations: await vaccinations,
    treatments: await treatments,
    weightEntries: await weightEntries,
    vetVisits: await vetVisits,
    vetNames: await vets,
    photo: await photo,
  );
}

/// Empty when they can't be loaded: only their names would be missing.
Future<Map<String, String>> _loadVetNames(Ref ref) async {
  try {
    return {
      for (final vet in await ref.read(favoriteVetsProvider.future)) vet.id: vet.clinic.name,
    };
  } catch (error) {
    debugPrint('Could not load the vets: $error');
    return const {};
  }
}

/// Null when it can't be loaded: without a connection, the rest can still be exported.
Future<Uint8List?> _loadPhoto(String? url) async {
  if (url == null) return null;
  try {
    final answer = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
    return answer.statusCode == 200 ? answer.bodyBytes : null;
  } catch (error) {
    debugPrint('Could not load the photo: $error');
    return null;
  }
}
