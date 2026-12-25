import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/pet.dart';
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

final petExporterProvider = Provider<PetExporter>((ref) => (pet, format) => _exportPet(ref, pet, format));

Future<void> _exportPet(Ref ref, Pet pet, String format) async {
  final data = await _fetchExportData(ref, pet);
  final (content, mimeType) = switch (format) {
    'pdf' => (await buildPetExportPdf(data), 'application/pdf'),
    'csv' => (utf8.encode(buildPetExportCsv(data)), 'text/csv'),
    _ => (utf8.encode(buildPetExportJson(data)), 'application/json'),
  };
  await shareFile(content, mimeType, '${pet.name}.$format');
}

Future<PetExportData> _fetchExportData(Ref ref, Pet pet) async {
  final vaccinations = ref.read(vaccinationsProvider(pet.id).future);
  final treatments = ref.read(treatmentsProvider(pet.id).future);
  final weightEntries = ref.read(weightEntriesProvider(pet.id).future);
  final vetVisits = ref.read(vetVisitsProvider(pet.id).future);
  return PetExportData(
    pet: pet,
    vaccinations: await vaccinations,
    treatments: await treatments,
    weightEntries: await weightEntries,
    vetVisits: await vetVisits,
  );
}
