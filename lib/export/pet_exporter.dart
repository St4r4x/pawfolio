import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../documents.dart';
import '../models/journal_entry.dart';
import '../models/pet.dart';
import '../models/pet_document.dart';
import '../providers/care_routines_provider.dart';
import '../providers/clock_provider.dart';
import '../providers/documents_provider.dart';
import '../providers/expenses_provider.dart';
import '../providers/favorite_vets_provider.dart';
import '../providers/heats_provider.dart';
import '../providers/journal_provider.dart';
import '../providers/rations_provider.dart';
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
    final forReading = format == 'pdf';
    final data = await _fetchExportData(
      ref,
      pet,
      withPhoto: forReading,
      withJournalPhotos: forReading,
    );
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

Future<PetExportData> _fetchExportData(
  Ref ref,
  Pet pet, {
  bool withPhoto = false,
  bool withJournalPhotos = false,
}) async {
  final vaccinations = ref.read(vaccinationsProvider(pet.id).future);
  final treatments = ref.read(treatmentsProvider(pet.id).future);
  final weightEntries = ref.read(weightEntriesProvider(pet.id).future);
  final vetVisits = ref.read(vetVisitsProvider(pet.id).future);
  final vets = _loadVetNames(ref);
  final journal = ref.read(journalProvider(pet.id).future);
  final expenses = ref.read(expensesProvider(pet.id).future);
  final heats = ref.read(heatsProvider(pet.id).future);
  final ration = ref.read(rationProvider(pet.id).future);
  final routines = ref.read(careRoutinesProvider(pet.id).future);
  final photo = withPhoto ? _loadPhoto(pet.photoUrl) : null;
  return PetExportData(
    pet: pet,
    vaccinations: await vaccinations,
    treatments: await treatments,
    weightEntries: await weightEntries,
    vetVisits: await vetVisits,
    journal: await journal,
    expenses: await expenses,
    heats: await heats,
    ration: await ration,
    routines: await routines,
    journalPhotos: withJournalPhotos ? await _loadJournalPhotos(ref, pet.id, await journal) : const {},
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

/// Enough to show what it looks like, in a file that can still be sent by email.
const _journalPhotos = 6;

/// The photos of the latest entries of the [journal], and a picture of each video. Those that
/// can't be loaded are left out: what was written matters more.
Future<Map<String, List<JournalPicture>>> _loadJournalPhotos(
  Ref ref,
  String petId,
  List<JournalEntry> journal,
) async {
  try {
    final documents = await ref.read(documentsProvider(petId).future);
    final repository = ref.read(documentsRepositoryProvider);
    final latest = [
      for (final entry in journal)
        for (final document in documents)
          if (document.record == (source: DocumentSource.journal, id: entry.id))
            if (document.picture case final picture?)
              (entry.id, picture, document.kind == DocumentKind.video),
    ].take(_journalPhotos);
    final loaded = await Future.wait([
      for (final (entryId, path, isVideo) in latest)
        repository
            .download(path)
            .timeout(const Duration(seconds: 15))
            .then<(String, JournalPicture?)>(
              (picture) => (entryId, (bytes: picture, isVideo: isVideo)),
              onError: (Object error) {
                debugPrint('Could not load a photo of the journal: $error');
                return (entryId, null);
              },
            ),
    ]);
    final photos = <String, List<JournalPicture>>{};
    for (final (entryId, photo) in loaded) {
      if (photo != null) photos.putIfAbsent(entryId, () => []).add(photo);
    }
    return photos;
  } catch (error) {
    debugPrint('Could not load the photos of the journal: $error');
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
