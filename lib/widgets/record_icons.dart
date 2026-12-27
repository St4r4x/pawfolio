import 'package:flutter/material.dart';

import '../models/care_routine.dart';
import '../models/journal_entry.dart';
import '../models/moment.dart';

IconData careIcon(CareKind kind) => switch (kind) {
  CareKind.nails => Icons.content_cut_outlined,
  CareKind.brushing => Icons.brush_outlined,
  CareKind.teeth => Icons.clean_hands_outlined,
  CareKind.ears => Icons.hearing_outlined,
  CareKind.bath => Icons.bathtub_outlined,
  CareKind.litter => Icons.inbox_outlined,
  CareKind.cage => Icons.home_outlined,
  CareKind.other => Icons.spa_outlined,
};

IconData momentIcon(MomentKind kind) => switch (kind) {
  MomentKind.meal => Icons.restaurant_outlined,
  MomentKind.walk => Icons.directions_walk,
};

/// One for each, to find a kind of symptom again at a glance.
IconData symptomIcon(Symptom symptom) => switch (symptom) {
  Symptom.vomiting => Icons.sick_outlined,
  Symptom.diarrhea => Icons.water_drop_outlined,
  Symptom.appetite => Icons.no_meals_outlined,
  Symptom.thirst => Icons.local_drink_outlined,
  Symptom.limping => Icons.pets_outlined,
  Symptom.itching => Icons.pest_control_outlined,
  Symptom.cough => Icons.air_outlined,
  Symptom.tiredness => Icons.bedtime_outlined,
  Symptom.wound => Icons.healing_outlined,
  Symptom.behavior => Icons.psychology_outlined,
  Symptom.seizure => Icons.bolt_outlined,
  Symptom.other => Icons.edit_note,
};
