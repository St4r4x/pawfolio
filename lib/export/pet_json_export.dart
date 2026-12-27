import 'dart:convert';

import '../date_only.dart';
import '../doses.dart';
import 'pet_export_data.dart';

String buildPetExportJson(PetExportData data) => _encode(_petJson(data));

/// Every pet of the household in one file.
String buildAllPetsExportJson(List<PetExportData> pets) =>
    _encode({'pets': [for (final data in pets) _petJson(data)]});

final _encode = const JsonEncoder.withIndent('  ').convert;

Map<String, dynamic> _petJson(PetExportData data) {
  final pet = data.pet;
  return {
    'pet': {
      'name': pet.name,
      'species': pet.species,
      if (pet.breed != null) 'breed': pet.breed,
      if (pet.birthDate != null) 'birthDate': dateOnly(pet.birthDate!),
      if (pet.birthDateApproximate) 'birthDateApproximate': true,
      if (pet.diedOn != null) 'diedOn': dateOnly(pet.diedOn!),
      'sex': ?pet.sex,
      'neutered': ?pet.neutered,
      'microchip': ?pet.microchip,
      'tattoo': ?pet.tattoo,
      'allergies': ?pet.allergies,
      'conditions': ?pet.conditions,
      if (pet.targetWeight case final target?)
        'targetWeightKg': {'min': target.min, 'max': target.max},
      if (pet.bodyCheck case final check?)
        'bodyShape': {'shape': check.shape.name, 'date': dateOnly(check.on)},
      'weighEvery': ?pet.weighing?.every.name,
      if (data.ration case final ration?)
        'ration': {
          'food': ration.food.name,
          'name': ?ration.foodName,
          'dryKcalPer100g': ?ration.dryKcal,
          'wetKcalPer100g': ?ration.wetKcal,
          'wetGramsPerDay': ?ration.wetGrams,
          'activity': ?ration.activity?.name,
          'mealsPerDay': ration.meals,
          if (ration.adjustment != 0) 'adjustmentPercent': ration.adjustment,
        },
      'meals': ?pet.care.meals,
      'habits': ?pet.care.habits,
      'careContact': ?pet.care.contact,
    },
    'vaccinations': [
      for (final v in data.vaccinations)
        {
          'name': v.name,
          'dateAdministered': dateOnly(v.dateAdministered),
          if (v.nextDueDate != null) 'nextDueDate': dateOnly(v.nextDueDate!),
          'vet': ?data.vetNames[v.vetId],
          'price': ?v.price,
          'reimbursed': ?v.reimbursed,
          if (v.notes != null) 'notes': v.notes,
        },
    ],
    'treatments': [
      for (final t in data.treatments)
        {
          'type': t.type,
          'name': t.name,
          if (t.amount != null) 'amount': t.amount,
          'dateGiven': dateOnly(t.dateGiven),
          if (t.isCourse) 'doseTimes': [for (final time in t.doseTimes) timeOnly(time)],
          'everyDays': ?t.everyDays,
          if (t.weekdays.isNotEmpty) 'weekdays': t.weekdays,
          if (t.lastDay != null) 'lastDay': dateOnly(t.lastDay!),
          'stock': ?t.stock,
          'price': ?t.price,
          'reimbursed': ?t.reimbursed,
          if (t.nextDueDate != null) 'nextDueDate': dateOnly(t.nextDueDate!),
          if (t.notes != null) 'notes': t.notes,
        },
    ],
    'weightEntries': [
      for (final w in data.weightEntries) {'weightKg': w.weightKg, 'recordedAt': dateOnly(w.recordedAt)},
    ],
    'vetVisits': [
      for (final v in data.vetVisits)
        {
          'reason': v.reason,
          'visitDate': dateOnly(v.visitDate),
          if (v.time != null) 'visitTime': timeOnly(v.time!),
          'vet': ?data.vetNames[v.vetId],
          'price': ?v.price,
          'reimbursed': ?v.reimbursed,
          if (v.notes != null) 'notes': v.notes,
        },
    ],
    'journal': [
      for (final e in data.journal)
        {
          'kind': e.symptom.name,
          'date': dateOnly(e.date),
          if (e.time != null) 'time': timeOnly(e.time!),
          'notes': ?e.notes,
        },
    ],
    'heats': [
      for (final h in data.heats)
        {
          'startedOn': dateOnly(h.startedOn),
          if (h.endedOn != null) 'endedOn': dateOnly(h.endedOn!),
          'notes': ?h.notes,
        },
    ],
    'careRoutines': [
      for (final r in data.routines)
        {
          'kind': r.kind.name,
          'name': ?r.name,
          'every': r.rhythm.every,
          'unit': r.rhythm.unit.name,
          if (r.doneOn != null) 'doneOn': dateOnly(r.doneOn!),
        },
    ],
    'expenses': [
      for (final e in data.expenses)
        {
          'kind': e.kind.name,
          'date': dateOnly(e.date),
          'label': ?e.label,
          'price': e.price,
          'reimbursed': ?e.reimbursed,
        },
    ],
  };
}
