import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../body_shape.dart';
import '../doses.dart';
import '../feeding.dart';
import '../formatting.dart';
import '../models/journal_entry.dart';
import '../models/pet.dart';
import '../models/treatment.dart';
import '../weights.dart';
import 'pdf_style.dart';
import 'pet_export_data.dart';

/// A pet's whole health record, for a vet to read or to print.
Future<Uint8List> buildPetExportPdf(PetExportData data, {required DateTime now}) async {
  final style = await PdfStyle.load();
  final PdfStyle(:bold, :title, :clean, :heading) = style;
  const muted = PdfStyle.muted;
  final PetExportData(
    :pet,
    :vaccinations,
    :treatments,
    :weightEntries,
    :vetVisits,
    :journal,
    :heats,
    :vetNames,
  ) = data;
  final weightUnit = WeightUnit.of(pet.species);

  /// What was written, under a heading. Tables run over several pages, with the names
  /// of their columns on each. Those that hold what people wrote share the width left
  /// by dates, which stay in one piece.
  List<pw.Widget> section(String label, Map<String, int> columns, List<List<String>> rows) => [
    if (rows.isNotEmpty) ...[
      // Not alone at the bottom of a page.
      pw.NewPage(freeSpace: 70),
      heading(label),
      pw.TableHelper.fromTextArray(
        headers: columns.keys.toList(),
        data: [
          for (final row in rows) [for (final cell in row) clean(cell)],
        ],
        columnWidths: {
          for (final (index, flex) in columns.values.indexed)
            index: flex == 0
                ? const pw.IntrinsicColumnWidth()
                : pw.FlexColumnWidth(flex.toDouble()),
        },
        border: const pw.TableBorder(
          horizontalInside: pw.BorderSide(color: PdfColor.fromInt(0xFFE4DDD9), width: 0.5),
        ),
        cellPadding: const pw.EdgeInsets.fromLTRB(0, 5, 12, 5),
        cellStyle: const pw.TextStyle(fontSize: 10),
        headerAlignment: pw.Alignment.centerLeft,
        headerStyle: pw.TextStyle(font: bold, fontSize: 9, color: pdfMuted),
      ),
    ],
  ];

  final doc = pw.Document(title: '${pet.name}, carnet de santé', producer: 'Pawfolio');
  // Sharp enough once printed, 3 cm wide.
  final photo = await _readPhoto(data.photo, width: 400);
  final journalPhotos = <(JournalEntry, pw.ImageProvider, bool)>[
    for (final entry in journal)
      for (final (:bytes, :isVideo) in data.journalPhotos[entry.id] ?? const <JournalPicture>[])
        if (await _readPhoto(bytes, width: 700) case final picture?) (entry, picture, isVideo),
  ];
  final nothing = [
    vaccinations,
    treatments,
    weightEntries,
    vetVisits,
    journal,
    heats,
  ].every((it) => it.isEmpty);
  doc.addPage(
    pw.MultiPage(
      pageTheme: style.page(PdfPageFormat.a4, margin: 40),
      footer: (context) => style.footer(context, 'Carnet préparé', now),
      build: (context) => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(clean(pet.name), style: pw.TextStyle(font: title, fontSize: 30)),
                  for (final line in [
                    ...identityLines(pet, now: now),
                    if (pet.bodyCheck case final check? when !pet.isInMemory)
                      'Silhouette : ${checkLabel(check).toLowerCase()}',
                    ?_feeding(data, now),
                  ])
                    pw.Text(clean(line), style: muted),
                ],
              ),
            ),
            if (photo != null)
              pw.ClipRRect(
                horizontalRadius: 14,
                verticalRadius: 14,
                child: pw.Image(photo, width: 84, height: 84, fit: pw.BoxFit.cover),
              ),
          ],
        ),
        ?style.warnings(pet),
        if (nothing)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 16),
            child: pw.Text('Rien de noté pour le moment.'),
          ),
        ...section(
          'Vaccins',
          {'Nom': 2, 'Fait le': 0, 'Rappel': 0, 'Vétérinaire et notes': 3},
          [
            for (final v in vaccinations)
              [
                v.name,
                shortDate(v.dateAdministered),
                // Nothing comes next for a pet that died.
                v.nextDueDate == null || pet.isInMemory ? '' : shortDate(v.nextDueDate!),
                [?vetNames[v.vetId], ?v.notes].join(' · '),
              ],
          ],
        ),
        ...section(
          'Traitements',
          {'Nom': 2, 'Donné le': 0, 'Rappel': 0, 'Dose et notes': 3},
          [
            for (final t in treatments)
              [
                t.name,
                shortDate(t.dateGiven),
                t.nextDueDate == null || pet.isInMemory ? '' : shortDate(t.nextDueDate!),
                [
                  ?treatmentTypeLabels[t.type],
                  ?t.amount,
                  if (t.isCourse) ...[t.rhythmLabel, t.periodLabel],
                  ?t.notes,
                ].join(' · '),
              ],
          ],
        ),
        ...section(
          'Rendez-vous',
          {'Motif': 2, 'Date': 0, 'Vétérinaire et notes': 3},
          [
            for (final v in vetVisits)
              [
                v.reason,
                withTime(shortDate(v.visitDate), v.time),
                [?vetNames[v.vetId], ?v.notes].join(' · '),
              ],
          ],
        ),
        // What it all cost is no business of the vet's.
        ...section(
          'Chaleurs',
          {'Premier jour': 0, 'Dernier jour': 0, 'Notes': 1},
          [
            for (final h in heats)
              [
                shortDate(h.startedOn),
                if (h.endedOn case final end?) shortDate(end) else '',
                h.notes ?? '',
              ],
          ],
        ),
        ...section(
          'Journal',
          {'Observation': 2, 'Date': 0, 'Notes': 3},
          [
            for (final e in journal)
              [e.symptom.label, withTime(shortDate(e.date), e.time), e.notes ?? ''],
          ],
        ),
        if (journalPhotos.isNotEmpty) ...[
          // With at least one row of them, not alone at the bottom of a page.
          pw.NewPage(freeSpace: _photoSize + 40),
          pw.SizedBox(height: 14),
          pw.Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (entry, picture, isVideo) in journalPhotos)
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.SizedBox(
                      width: _photoSize,
                      height: _photoSize,
                      child: pw.ClipRRect(
                        horizontalRadius: 8,
                        verticalRadius: 8,
                        child: pw.Image(picture, fit: pw.BoxFit.cover),
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      clean(
                        '${entry.symptom.label}, ${dayMonth(entry.date)}'
                        '${isVideo ? ' (vidéo)' : ''}',
                      ),
                      style: muted,
                    ),
                  ],
                ),
            ],
          ),
        ],
        ...section(
          pet.targetWeight == null
              ? 'Poids'
              : 'Poids (cible : ${weightUnit.rangeLabel(pet.targetWeight!)})',
          {'Date': 1, 'Poids': 1, 'Évolution': 3},
          [
            for (final (index, w) in weightEntries.indexed)
              [
                shortDate(w.recordedAt),
                weightUnit.label(w.weightKg),
                if (index + 1 < weightEntries.length)
                  weightChangeLabel(w, weightEntries[index + 1], unit: weightUnit)
                else
                  '',
              ],
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

/// What it eats and how much, as of its last weighing.
String? _feeding(PetExportData data, DateTime now) {
  if (data.pet.isInMemory) return null;
  final daily = switch ((data.ration, data.weightEntries.firstOrNull)) {
    (final ration?, final weight?) => DailyRation.of(data.pet, ration, weight.weightKg, now: now),
    _ => null,
  };
  return daily == null ? null : 'Mange ${feedingLabel(data.ration!, daily)}';
}

/// Three across an A4 page.
const _photoSize = 160.0;

/// Who the pet is, below its name.
List<String> identityLines(Pet pet, {required DateTime now}) => [
  petDescription(pet, now: now),
  [?birthLabel(pet), ?sexLabel(pet)].join(' · '),
  ?deathLabel(pet),
  ?identificationLabel(pet),
].where((line) => line.isNotEmpty).toList();

/// Read by the engine, which knows every kind of picture the app can show, unlike the
/// PDF library. Null when it can't be read: better without it than no PDF.
Future<pw.ImageProvider?> _readPhoto(Uint8List? bytes, {required int width}) async {
  if (bytes == null) return null;
  try {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: width);
    final image = (await codec.getNextFrame()).image;
    final pixels = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    return pw.RawImage(
      bytes: pixels!.buffer.asUint8List(),
      width: image.width,
      height: image.height,
    );
  } catch (error) {
    debugPrint('Left the photo out of the PDF: $error');
    return null;
  }
}
