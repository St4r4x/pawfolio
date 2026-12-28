import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/app_shell.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/google_accounts.dart';
import 'package:pawfolio/models/care_routine.dart';
import 'package:pawfolio/models/expense.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/models/food_bag.dart';
import 'package:pawfolio/models/heat.dart';
import 'package:pawfolio/models/journal_entry.dart';
import 'package:pawfolio/models/moment.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/models/sitter_sheet.dart';
import 'package:pawfolio/models/sitting.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/outbox_reports.dart';
import 'package:pawfolio/providers/account_provider.dart';
import 'package:pawfolio/providers/app_version_provider.dart';
import 'package:pawfolio/providers/backup_provider.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/first_name_provider.dart';
import 'package:pawfolio/providers/gesture_hint_provider.dart';
import 'package:pawfolio/providers/google_accounts_provider.dart';
import 'package:pawfolio/providers/household_provider.dart';
import 'package:pawfolio/providers/offline_provider.dart';
import 'package:pawfolio/providers/outbox_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/reminders_widget_provider.dart';
import 'package:pawfolio/providers/sittings_provider.dart';
import 'package:pawfolio/providers/videos_provider.dart';
import 'package:pawfolio/providers/whats_new_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/change.dart';
import 'package:pawfolio/screens/album/album_screen.dart';
import 'package:pawfolio/screens/album/album_thumbnail.dart';
import 'package:pawfolio/screens/auth/forgot_password_screen.dart';
import 'package:pawfolio/screens/auth/login_screen.dart';
import 'package:pawfolio/screens/auth/signup_screen.dart';
import 'package:pawfolio/screens/emergency/emergency_screen.dart';
import 'package:pawfolio/screens/emergency/other_vets_screen.dart';
import 'package:pawfolio/screens/emergency/poison_screen.dart';
import 'package:pawfolio/screens/first_year/first_year_screen.dart';
import 'package:pawfolio/screens/foods/foods_screen.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/lost/lost_pet_screen.dart';
import 'package:pawfolio/screens/lost/lost_poster.dart';
import 'package:pawfolio/screens/moments/moments_screen.dart';
import 'package:pawfolio/screens/onboarding/onboarding_screen.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/pet_detail/widgets/daily_card.dart';
import 'package:pawfolio/screens/pet_detail/widgets/pet_history.dart';
import 'package:pawfolio/screens/profile/profile_screen.dart';
import 'package:pawfolio/screens/ration/ration_screen.dart';
import 'package:pawfolio/screens/records/care_routines_screen.dart';
import 'package:pawfolio/screens/records/documents_screen.dart';
import 'package:pawfolio/screens/records/expenses_screen.dart';
import 'package:pawfolio/screens/records/heats_screen.dart';
import 'package:pawfolio/screens/records/journal_screen.dart';
import 'package:pawfolio/screens/records/treatments_screen.dart';
import 'package:pawfolio/screens/records/vaccinations_screen.dart';
import 'package:pawfolio/screens/records/vet_visits_screen.dart';
import 'package:pawfolio/screens/records/weight_screen.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';
import 'package:pawfolio/screens/sitter/sitter_screen.dart';
import 'package:pawfolio/screens/tag/tag_screen.dart';
import 'package:pawfolio/screens/tips/tips_screen.dart';
import 'package:pawfolio/screens/travel/travel_screen.dart';
import 'package:pawfolio/screens/vets/vets_screen.dart';
import 'package:pawfolio/screens/year/year_screen.dart';
import 'package:pawfolio/theme.dart';
import 'package:pawfolio/vets/vet_clinic.dart';
import 'package:pawfolio/weights.dart';
import 'package:pawfolio/widgets/video_stage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../due_item.dart';
import '../fake_account.dart';
import '../fake_backup.dart';
import '../fake_household.dart';
import '../fake_records.dart';
import '../fake_sittings.dart';
import '../fake_videos.dart';
import 'sample_photos.dart';

// The whole app, with made-up pets, for the tests that look at real screens.

final _pets = [
  Pet(
    id: 'rex',
    ownerId: 'u1',
    name: 'Rex',
    species: 'dog',
    breed: 'Berger Allemand',
    birthDate: DateTime(2021, 9, 20),
    sex: 'male',
    neutered: true,
    microchip: '250269812345678',
    allergies: 'Poulet',
    conditions: 'Arthrose de la hanche',
    targetWeight: (min: 30, max: 32),
    bodyCheck: (shape: BodyShape.ideal, on: DateTime(2026, 12, 3)),
    weighing: (every: WeighingRhythm.month, from: DateTime(2026, 12, 2)),
    care: (
      meals: "Matin et soir, 200 g de croquettes. Le sac est sous l'évier.",
      habits: 'Trois promenades par jour. Il a peur des feux d\'artifice.',
      contact: 'Camille, 06 00 00 00 00',
    ),
  ),
  Pet(
    id: 'mia',
    ownerId: 'u1',
    name: 'Mia',
    species: 'cat',
    breed: 'Maine Coon',
    birthDate: DateTime(2020, 9, 20),
    tattoo: '2ABC123',
  ),
  Pet(
    id: 'noisette',
    ownerId: 'u1',
    name: 'Noisette',
    species: 'rabbit',
    breed: 'Bélier nain',
    birthDate: DateTime(2024, 9, 20),
    birthDateApproximate: true,
  ),
  Pet(
    id: 'oscar',
    ownerId: 'u1',
    name: 'Oscar',
    species: 'bird',
    breed: 'Canari',
    birthDate: DateTime(2017, 5, 2),
    sex: 'male',
    diedOn: DateTime(2026, 3, 8),
  ),
];

// Dates shown as a number of days have to stay the same from day to day; the
// others are fixed, and far enough to stay in the future.
final _reminders = [
  dueItem('Rage', inDays(-35), petId: 'rex'),
  dueItem(
    'Milbemax',
    inDays(0),
    petId: 'rex',
    source: ReminderSource.treatment,
    recordId: 't1',
  ),
  // Seven in the evening, whatever time the picture is taken.
  DueItem.nextDose(_heart, petName: 'Rex', now: inDays(0).add(const Duration(hours: 19)))!,
  // Two days ago, but not late.
  DueItem.routine(
    CareRoutine(
      id: 'c9',
      petId: 'noisette',
      kind: CareKind.brushing,
      rhythm: CareKind.brushing.usual,
      dueFrom: inDays(-2),
    ),
    petName: 'Noisette',
  ),
  dueItem('Typhus-coryza', inDays(4), petId: 'mia', petName: 'Mia'),
  dueItem(
    'Contrôle annuel',
    inDays(19),
    petId: 'noisette',
    petName: 'Noisette',
    source: ReminderSource.vetVisit,
    time: const TimeOfDay(hour: 8, minute: 30),
  ),
  dueItem(
    'Contrôle annuel',
    DateTime(2099, 1, 12),
    petId: 'rex',
    source: ReminderSource.vetVisit,
  ),
];

final _vaccinations = [
  Vaccination(
    id: 'v1',
    petId: 'rex',
    name: 'Rage',
    dateAdministered: DateTime(2025, 11, 19),
    nextDueDate: DateTime(2026, 11, 19),
    notes: 'Aucune réaction',
    vetId: 'lilas',
  ),
  Vaccination(
    id: 'v2',
    petId: 'rex',
    name: 'Leptospirose',
    dateAdministered: DateTime(2025, 3),
  ),
];

/// Given for life. This morning's dose was.
final _heart = Treatment(
  id: 't2',
  petId: 'rex',
  type: 'other',
  name: 'Cardalis',
  dateGiven: DateTime(2026, 3, 2),
  amount: '½ comprimé',
  stock: 6,
  stockPerDose: 0.5,
  notes: 'Avec le repas',
  doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
  given: {
    (day: inDays(0), number: 0): (
      by: 'u2',
      at: inDays(0).add(const Duration(hours: 8, minutes: 12)),
      sitter: null,
    ),
  },
);

final _treatments = [
  Treatment(
    id: 't1',
    petId: 'rex',
    type: 'dewormer',
    name: 'Milbemax',
    dateGiven: DateTime(2026, 9, 24),
    nextDueDate: DateTime(2026, 12, 24),
  ),
  Treatment(
    id: 't3',
    petId: 'rex',
    type: 'antibiotic',
    name: 'Amoxicilline',
    amount: '1 comprimé',
    dateGiven: DateTime(2026, 9, 3),
    lastDay: DateTime(2026, 9, 9),
    doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
  ),
  _heart,
];

final _visits = [
  VetVisit(
    id: 'r2',
    petId: 'rex',
    visitDate: DateTime(2099, 1, 12),
    time: const TimeOfDay(hour: 8, minute: 30),
    reason: 'Contrôle annuel',
    vetId: 'lilas',
  ),
  VetVisit(
    id: 'r1',
    petId: 'rex',
    visitDate: DateTime(2026, 9, 3),
    reason: 'Boiterie patte avant',
    notes: 'Repos 10 jours',
    vetId: 'lilas',
    price: 143.5,
    reimbursed: 100,
  ),
  VetVisit(
    id: 'r0',
    petId: 'rex',
    visitDate: DateTime(2025, 11, 19),
    reason: 'Visite annuelle',
    vetId: 'lilas',
    price: 62,
  ),
];

final _expenses = [
  for (final (index, (date, kind, price, label)) in [
    (DateTime(2026, 12, 18), ExpenseKind.food, 64.9, 'Croquettes 12 kg'),
    (DateTime(2026, 12, 5), ExpenseKind.insurance, 24.5, null),
    (DateTime(2026, 11, 14), ExpenseKind.grooming, 42.0, null),
    (DateTime(2026, 11, 3), ExpenseKind.food, 64.9, 'Croquettes 12 kg'),
    (DateTime(2025, 12, 5), ExpenseKind.insurance, 23.0, null),
  ].indexed)
    Expense(id: 'e$index', petId: 'rex', date: date, kind: kind, price: price, label: label),
];

const _nala = Pet(
  id: 'nala',
  ownerId: 'u1',
  name: 'Nala',
  species: 'dog',
  sex: 'female',
  neutered: false,
);

/// Eleven weeks old.
final _pixel = Pet(
  id: 'pixel',
  ownerId: 'u1',
  name: 'Pixel',
  species: 'dog',
  breed: 'Golden Retriever',
  birthDate: DateTime(2026, 10, 8),
  sex: 'male',
  microchip: '250269812345679',
);

/// Five months old, and little is known about its first ones.
final _kiwi = Pet(
  id: 'kiwi',
  ownerId: 'u1',
  name: 'Kiwi',
  species: 'cat',
  birthDate: DateTime(2026, 7, 10),
  birthDateApproximate: true,
  sex: 'female',
);

final _pixelsShot = Vaccination(
  id: 'v3',
  petId: 'pixel',
  name: 'CHPPiL',
  dateAdministered: DateTime(2026, 12, 3),
);

final _pixelsDewormer = Treatment(
  id: 't4',
  petId: 'pixel',
  type: 'dewormer',
  name: 'Milbemax chiot',
  dateGiven: DateTime(2026, 12, 3),
);

final _nalasHeats = [
  Heat(
    id: 'h3',
    petId: 'nala',
    startedOn: DateTime(2026, 10, 28),
    endedOn: DateTime(2026, 11, 16),
    notes: 'Plus calme que la dernière fois',
  ),
  Heat(
    id: 'h2',
    petId: 'nala',
    startedOn: DateTime(2026, 4, 9),
    endedOn: DateTime(2026, 4, 28),
  ),
  Heat(id: 'h1', petId: 'nala', startedOn: DateTime(2025, 9, 20)),
];

final _vets = [
  FavoriteVet(
    id: 'lilas',
    isMain: true,
    hoursSeenOn: DateTime(2026, 12, 12),
    clinic: const VetClinic(
      id: 'node/1',
      name: 'Clinique des Lilas',
      address: '12 rue des Lilas, Lyon',
      phone: '04 72 00 00 00',
      onCallPhone: '06 00 00 00 00',
      website: 'https://clinique-des-lilas.example',
      hours: 'Mo-Fr 08:30-19:00; Sa 09:00-12:00',
      latitude: 45.75,
      longitude: 4.85,
    ),
  ),
  const FavoriteVet(
    id: 'nac',
    clinic: VetClinic(
      id: 'node/2',
      name: 'Cabinet du Parc',
      address: '3 avenue du Parc, Lyon',
      latitude: 45.77,
      longitude: 4.86,
    ),
  ),
];

const _videoPath = 'boiterie.mp4';

final _documents = [
  for (final (name, mimeType, source, record) in [
    ('Radio patte avant', 'image/jpeg', DocumentSource.vetVisit, 'r1'),
    ('Ordonnance.pdf', 'application/pdf', DocumentSource.vetVisit, 'r1'),
    ('Certificat antirabique.pdf', 'application/pdf', DocumentSource.vaccination, 'v1'),
    ('Passeport', 'image/jpeg', null, null),
    ('Patte avant gauche', 'image/jpeg', DocumentSource.journal, 'j1'),
    ('Vidéo du 18 déc. 2026', 'video/mp4', DocumentSource.journal, 'j1'),
  ])
    PetDocument(
      id: name,
      petId: 'rex',
      name: name,
      path: mimeType == 'video/mp4' ? _videoPath : name,
      mimeType: mimeType,
      createdAt: DateTime(2026, 9, 3),
      record: source == null ? null : (source: source, id: record!),
    ),
  for (final (index, (scene, takenOn, caption)) in [
    ('neige', DateTime(2026, 12, 20), 'Première neige'),
    ('salon', DateTime(2026, 12, 6), null),
    ('automne', DateTime(2026, 10, 18), null),
    ('plage', DateTime(2026, 7, 14), 'À la mer'),
    ('foret', DateTime(2026, 4, 5), null),
    ('neige', DateTime(2025, 1, 12), null),
    ('chiot', DateTime(2021, 11, 28), 'Son premier jour à la maison'),
  ].indexed)
    PetDocument(
      id: 'a$index',
      petId: 'rex',
      name: PetDocument.nameOfPhoto(takenOn, caption: caption),
      path: 'album/$scene',
      mimeType: 'image/png',
      createdAt: takenOn,
      takenOn: takenOn,
    ),
];

/// The photos of the album, by their path.
late final Map<String, Uint8List> _photos;

final _journal = [
  for (final (index, (symptom, date, time, notes)) in [
    (
      Symptom.vomiting,
      DateTime(2026, 12, 23),
      const TimeOfDay(hour: 7, minute: 40),
      'Deux fois après le repas. Il a mangé trop vite.',
    ),
    (Symptom.limping, DateTime(2026, 12, 18), null, 'Patte avant gauche, après la forêt.'),
    (Symptom.vomiting, DateTime(2026, 12, 9), const TimeOfDay(hour: 21, minute: 15), null),
    (Symptom.other, DateTime(2026, 11, 14), null, "Il gratte à la porte la nuit."),
  ].indexed)
    JournalEntry(
      id: 'j$index',
      petId: 'rex',
      date: date,
      time: time,
      symptom: symptom,
      notes: notes,
    ),
];

final _routines = [
  for (final (index, (kind, name, rhythm, from, done, by)) in [
    (CareKind.nails, null, CareKind.nails.usual, DateTime(2026, 9), DateTime(2026, 12, 8), 'u2'),
    (CareKind.brushing, null, CareKind.brushing.usual, DateTime(2026, 12, 22), null, null),
    (CareKind.teeth, null, CareKind.teeth.usual, DateTime(2026, 12), DateTime(2026, 12, 23), 'u1'),
    (
      CareKind.other,
      'Laver son panier',
      (every: 2, unit: CareUnit.month),
      DateTime(2026, 9),
      DateTime(2026, 11, 14),
      null,
    ),
  ].indexed)
    CareRoutine(
      id: 'c$index',
      petId: 'rex',
      kind: kind,
      name: name,
      rhythm: rhythm,
      dueFrom: from,
      doneOn: done,
      doneBy: by,
    ),
];

final _moments = [
  for (final (index, (petId, kind, at, by)) in [
    ('rex', MomentKind.walk, DateTime(2026, 12, 24, 8, 10), 'u1'),
    ('rex', MomentKind.meal, DateTime(2026, 12, 24, 7, 40), 'u2'),
    ('mia', MomentKind.meal, DateTime(2026, 12, 23, 19, 20), 'u1'),
    ('rex', MomentKind.meal, DateTime(2026, 12, 23, 19, 15), 'u1'),
    ('rex', MomentKind.walk, DateTime(2026, 12, 23, 18), 'u2'),
    ('rex', MomentKind.meal, DateTime(2026, 12, 23, 7, 30), 'u2'),
  ].indexed)
    Moment(id: 'm$index', petId: petId, kind: kind, at: at, by: by),
];

/// The holidays, when Léa looks after two of them.
final _stay = Sitting(
  id: 's1',
  secret: 'lea',
  sitter: 'Léa',
  from: DateTime(2026, 12, 24),
  until: DateTime(2027, 1, 2),
  petIds: const ['rex', 'mia'],
  vetId: 'lilas',
);

/// What the link opens, on the third day.
final _stayDay = DateTime(2026, 12, 26, 17, 40);

SitterSheet _sheet({DateTime? from}) => SitterSheet(
  sitter: _stay.sitter,
  host: 'Camille',
  from: from ?? _stay.from,
  until: _stay.until,
  vet: _vets.first,
  pets: [
    PetInCare(
      pet: _pets[0],
      mealsPerDay: 2,
      moments: [
        for (final (index, (kind, at)) in [
          (MomentKind.walk, DateTime(2026, 12, 26, 13, 5)),
          (MomentKind.walk, DateTime(2026, 12, 26, 8, 30)),
          (MomentKind.meal, DateTime(2026, 12, 26, 8, 5)),
          (MomentKind.meal, DateTime(2026, 12, 25, 19, 20)),
        ].indexed)
          Moment(id: 'g$index', petId: 'rex', kind: kind, at: at, by: 'me', sitter: _stay.sitter),
      ],
      treatments: [
        Treatment(
          id: 't2',
          petId: 'rex',
          type: 'other',
          name: 'Cardalis',
          dateGiven: DateTime(2026, 3, 2),
          amount: '½ comprimé',
          notes: 'Avec le repas',
          doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
          given: {
            (day: DateTime(2026, 12, 26), number: 0): (
              by: 'me',
              at: DateTime(2026, 12, 26, 8, 12),
              sitter: _stay.sitter,
            ),
          },
        ),
      ],
      reminders: [
        dueItem(
          'Milbemax',
          DateTime(2026, 12, 28),
          petId: 'rex',
          source: ReminderSource.treatment,
        ),
      ],
    ),
    PetInCare(
      pet: _pets[1],
      reminders: [
        DueItem.routine(
          CareRoutine(
            id: 'c8',
            petId: 'mia',
            kind: CareKind.litter,
            rhythm: CareKind.litter.usual,
            dueFrom: DateTime(2026, 12, 26),
          ),
          petName: 'Mia',
        ),
      ],
    ),
  ],
);

const _rations = [
  Ration(
    petId: 'rex',
    food: PetFood.dry,
    meals: 2,
    foodName: 'Croquettes Medium Adult',
    dryKcal: 380,
    activity: PetActivity.normal,
  ),
];

final _foodBags = [
  FoodBag(petId: 'rex', bagGrams: 12000, leftGrams: 12000, countedOn: DateTime(2026, 12, 6)),
];

final _weights = [
  for (final (index, (date, weight)) in [
    (DateTime(2026, 12, 2), 32.4),
    (DateTime(2026, 9, 3), 32.1),
    (DateTime(2026, 5, 11), 31.8),
    (DateTime(2026, 1, 20), 31.0),
  ].indexed)
    WeightEntry(id: 'w$index', petId: 'rex', weightKg: weight, recordedAt: date),
];

GoRouter _router(String location) => GoRouter(
  initialLocation: location,
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => AppShell(navigationShell: shell),
      branches: [
        for (final (path, screen) in [
          ('/', const HomeScreen()),
          ('/reminders', const RemindersScreen()),
          ('/vets', const VetsScreen()),
          ('/profile', const ProfileScreen()),
        ])
          StatefulShellBranch(routes: [GoRoute(path: path, builder: (_, _) => screen)]),
      ],
    ),
    GoRoute(
      path: '/pets/:id',
      builder: (_, state) => PetDetailScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/vaccins',
      builder: (_, state) => VaccinationsScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/traitements',
      builder: (_, state) => TreatmentsScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/poids',
      builder: (_, state) => WeightScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/rendez-vous',
      builder: (_, state) => VetVisitsScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/documents',
      builder: (_, state) => DocumentsScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/album',
      builder: (_, state) => AlbumScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/annee',
      builder: (_, state) => YearScreen(
        petId: state.pathParameters['id']!,
        year: int.tryParse(state.uri.queryParameters['de'] ?? ''),
      ),
    ),
    GoRoute(
      path: '/pets/:id/premiere-annee',
      builder: (_, state) => FirstYearScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/journal',
      builder: (_, state) => JournalScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/soins',
      builder: (_, state) => CareRoutinesScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/repas',
      builder: (_, state) => MomentsScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/chaleurs',
      builder: (_, state) => HeatsScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/depenses',
      builder: (_, state) => ExpensesScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/ration',
      builder: (_, state) => RationScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/perdu',
      builder: (_, state) => LostPetScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/medaille',
      builder: (_, state) => TagScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/pets/:id/voyage',
      builder: (_, state) => TravelScreen(petId: state.pathParameters['id']!),
    ),
    for (final MapEntry(key: path, value: screen) in profileScreens.entries)
      GoRoute(path: '/profile/$path', builder: (_, _) => screen()),
    GoRoute(path: '/conseils', builder: (_, _) => const TipsScreen()),
    GoRoute(
      path: '/pets/:id/historique',
      builder: (_, state) => HistoryScreen(petId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/aliments',
      builder: (_, state) => FoodsScreen(species: state.uri.queryParameters['espece']),
    ),
    GoRoute(path: '/urgence', builder: (_, _) => const EmergencyScreen()),
    GoRoute(path: '/urgence/poison', builder: (_, _) => const PoisonScreen()),
    GoRoute(path: '/urgence/vetos', builder: (_, _) => const OtherVetsScreen()),
    GoRoute(
      path: '/garde/:lien',
      builder: (_, state) => SitterScreen(
        secret: state.pathParameters['lien']!,
        isPreview: state.uri.queryParameters.containsKey('apercu'),
      ),
    ),
    GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
    GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
    GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordScreen()),
    GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
  ],
);

/// A backup of two pets, one of which is no longer in the account.
late final Uint8List _backup;

/// To be called once, before the first screen is opened.
Future<void> prepareSampleApp() async {
  // The profile screen reads the signed-in user straight from Supabase.
  // Whoever took these pictures knows how to slide a reminder.
  SharedPreferences.setMockInitialValues({'gestures_known': true});
  await Supabase.initialize(
    url: 'https://example.supabase.co',
    anonKey: 'test',
    // Listening to incoming links needs a plugin that tests don't have.
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );

  _backup = await zipOf(sampleBackup());
  final photos = await drawSamplePhotos();
  _photos = {
    for (final MapEntry(:key, :value) in photos.entries) 'album/$key': value,
    PetDocument.pictureOfVideo(_videoPath): photos['foret']!,
  };

  // Loaded up front, the drawings are there from the first frame.
  for (final name in [
    'illustrations/pet_dog',
    'illustrations/pet_cat',
    'illustrations/pet_rabbit',
    'illustrations/pet_bird',
    'illustrations/app_icon',
    'logos/google',
  ]) {
    final drawing = SvgAssetLoader('assets/$name.svg');
    await svg.cache.putIfAbsent(drawing.cacheKey(null), () => drawing.loadBytes(null));
  }
}

/// Opens the page at [location], taps [taps] one after the other, then does [gesture].
Future<void> openSampleApp(
  WidgetTester tester,
  (String, List<Finder>) screen, {
  ThemeMode themeMode = ThemeMode.light,
  Size size = const Size(390, 844),
  double textScale = 1,
  Gesture? gesture,
}) async {
  final (location, taps) = screen;
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.reset);

  VideoPlayerPlatform.instance = FakePlayer(
    length: taps.contains(_longVideo) ? _long : const Duration(seconds: 12),
    view: Image.memory(_photos[PetDocument.pictureOfVideo(_videoPath)]!, fit: BoxFit.cover),
  );
  await tester.pumpWidget(
    ProviderScope(
      // Opened twice in a test, the app starts over.
      key: UniqueKey(),
      overrides: [
        petsProvider.overrideWith(
          (ref) async => switch (location) {
            _birthday => [_miaTurningSix],
            _heats => const [_nala],
            _puppy || _puppyYear => [_pixel],
            _kittenYear => [_kiwi],
            _ => _pets,
          },
        ),
        upcomingRemindersProvider.overrideWith(
          (ref) async => location == _appointments ? [..._reminders.skip(1), _checkUp] : _reminders,
        ),
        firstNameProvider.overrideWith((ref) => Stream.value('Camille')),
        emailProvider.overrideWith((ref) => Stream.value('camille@example.com')),
        currentUserIdProvider.overrideWith((ref) => Stream.value('u1')),
        canAddWidgetProvider.overrideWith((ref) async => true),
        copyDateProvider.overrideWithBuild(
          (ref, _) => location == _offline ? DateTime(2026, 12, 23, 18, 5) : null,
        ),
        if (location == _firstTime)
          gestureHintProvider.overrideWithBuild((ref, _) async => true),
        waitingProvider.overrideWithBuild((ref, _) => location == _offline ? 2 : 0),
        outboxReportsProvider.overrideWithBuild(
          (ref, _) async => [
            if (location == _toCheck)
              twiceReport(
                _doseNotedTwice,
                (by: 'u2', at: DateTime(2026, 12, 23, 19, 12), sitter: null),
                course: 'Cardalis',
                petName: 'Rex',
                names: const {'u2': 'Alix'},
              ),
          ],
        ),
        householdRepositoryProvider.overrideWithValue(
          FakeHousehold([
            (userId: 'u1', firstName: 'Camille'),
            (userId: 'u2', firstName: 'Alix'),
          ]),
        ),
        sitterRepositoryProvider.overrideWithValue(
          FakeSitter({'lea': _sheet(), 'bientot': _sheet(from: DateTime(2026, 12, 28))}),
        ),
        accountRepositoryProvider.overrideWithValue(FakeAccount()),
        videoToolsProvider.overrideWithValue(FakeVideos()..lengths['/cache/long.mp4'] = _long),
        videoPickerProvider.overrideWithValue((_) async => '/cache/long.mp4'),
        backupPlaceProvider.overrideWithValue(FakeBackupPlace()..chosen = _backup),
        backupRepositoryProvider.overrideWithValue(FakeBackups()..loseRex()),
        // Never tapped: only there for its button.
        googleAccountsProvider.overrideWithValue(
          PhoneGoogleAccounts(Supabase.instance.client.auth, clientId: 'web-client'),
        ),
        appVersionProvider.overrideWith((ref) async => location == _updated ? '1.6.0' : '1.5.0'),
        accountCreatedAtProvider.overrideWith(
          (ref) => Stream.value(location == _updated ? DateTime(2026, 9) : null),
        ),
        clockProvider.overrideWithValue(
          () => switch (location) {
            _birthday => inDays(0),
            _meals => DateTime(2026, 12, 24, 12, 30),
            _ when location.startsWith('/garde/') => _stayDay,
            _ => DateTime(2026, 12, 24),
          },
        ),
        ...(FakeRecords(
          vaccinations: [..._vaccinations, _pixelsShot],
          treatments: [..._treatments, _pixelsDewormer],
          vetVisits: location == _appointments ? _aroundToday : _visits,
          weights: _weights,
          journal: _journal,
          expenses: _expenses,
          heats: _nalasHeats,
          rations: _rations,
          foodBags: _foodBags,
          routines: _routines,
          moments: location == _meals ? _moments : const [],
          documents: _documents,
          favoriteVets: _vets,
          sittings: location == _cared ? [_stay] : const [],
        )..documents.onPhone.addAll(_photos)).overrides,
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: pawfolioTheme,
        darkTheme: pawfolioDarkTheme,
        themeMode: themeMode,
        routerConfig: _router(location),
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    ),
  );
  await _settle(tester);
  for (final target in taps) {
    await _reveal(tester, target);
    await tester.tap(target);
    await _settle(tester);
  }
  await gesture?.call(tester);
}

/// Waits for the photos too: they are only read outside of a test's own time.
Future<void> _settle(WidgetTester tester) async {
  // Not until all is still: something may turn as long as a photo isn't there.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await _loadPhotos(tester);
  await tester.pumpAndSettle();
  // Those that came with the rest of the page.
  await _loadPhotos(tester);
  await tester.pumpAndSettle();
}

Future<void> _loadPhotos(WidgetTester tester) async {
  final photos = find.byWidgetPredicate(
    (widget) => widget is Image && widget.image is! NetworkImage,
  );
  if (photos.evaluate().isEmpty) return;
  await tester.runAsync(
    () => Future.wait([
      for (final photo in photos.evaluate())
        // Not all of them are real.
        precacheImage((photo.widget as Image).image, photo, onError: (_, _) {}),
    ]),
  );
}

Future<void> _reveal(WidgetTester tester, Finder target) async {
  // Lists only build what is near the screen.
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 100, scrollable: _page, maxScrolls: 100);
  }
  await tester.ensureVisible(target);
  await _settle(tester);
}

/// What scrolls the whole screen. A text field scrolls too, but sideways.
final _page = find
    .byWidgetPredicate(
      (widget) =>
          widget is Scrollable && axisDirectionToAxis(widget.axisDirection) == Axis.vertical,
    )
    .first;

final _rex = find.text('Rex');

/// The way from a pet's page to its journal, ration…
Finder _records(String title) =>
    find.descendant(of: find.byType(DailyCard), matching: find.text(title));

final _petMenu = find.byTooltip('Autres actions');

/// The entry of its journal that has a video.
final _limp = [_rex, _records('Journal'), find.text('Boiterie')];

/// Leads to a video too long to be kept whole.
final _longVideo = find.text('Choisir une vidéo');
const _long = Duration(seconds: 72);

/// The photos of Rex.
const _album = '/pets/rex/album';

/// One of them, by its name.
Finder _photoOf(String name) => find.byWidgetPredicate(
  (widget) => widget is AlbumThumbnail && widget.photo.name == name,
);

/// Everything done for Rex.
const _history = '/pets/rex/historique';

/// Every card has such a button.
final _weighRex = find.byWidgetPredicate(
  (widget) => widget is Text && widget.semanticsLabel == 'Peser Rex',
);

/// The whole of it, for the page not to stop in its middle.
final _someDays = find.widgetWithText(ChoiceChip, 'Certains jours');

/// The heats of a dog, the only pet that time.
const _heats = '/pets/nala/chaleurs';

/// A puppy, the only pet that time.
const _puppy = '/pets/pixel';
const _puppyYear = '/pets/pixel/premiere-annee';
const _kittenYear = '/pets/kiwi/premiere-annee';

/// Rex, while someone looks after it.
const _cared = '/pets/rex?garde';

/// The home screen, at noon, in a household that notes its meals.
const _meals = '/?repas';

/// The home screen, without a connection.
const _offline = '/?hors-ligne';

/// The reminders, seen for the first time.
const _firstTime = '/reminders?astuce';

/// The home screen, back from where there was no connection.
const _toCheck = '/?a-verifier';

final _doseNotedTwice = Change.fromJson({
  ...Change.give({'treatment_id': 't1', 'day': '2026-12-23', 'number': 1}).toJson(),
  'at': DateTime(2026, 12, 23, 19, 5).toIso8601String(),
})!;

/// The home screen, between the appointment of the day and yesterday's.
const _appointments = '/?rendez-vous';

final _checkUp = dueItem(
  'Contrôle annuel',
  inDays(0),
  petId: 'rex',
  source: ReminderSource.vetVisit,
  recordId: 'r3',
  time: const TimeOfDay(hour: 17, minute: 30),
);

final _aroundToday = [
  VetVisit(
    id: 'r3',
    petId: 'rex',
    visitDate: inDays(0),
    time: const TimeOfDay(hour: 17, minute: 30),
    reason: 'Contrôle annuel',
    notes: 'Il boite le matin, puis ça passe\nFaut-il changer ses croquettes ?\nPrendre son carnet',
  ),
  // The day before the one that the clock of this app stays at.
  VetVisit(id: 'r4', petId: 'mia', visitDate: DateTime(2026, 12, 23), reason: 'Détartrage'),
];

/// The home screen, once a new version is installed.
const _updated = '/?mise-a-jour';

/// The home screen, the day Mia turns six.
const _birthday = '/?anniversaire';

final _miaTurningSix = Pet(
  id: 'mia',
  ownerId: 'u1',
  name: 'Mia',
  species: 'cat',
  birthDate: addMonths(inDays(0), -6 * 12),
);

/// What a finger does, besides tapping.
typedef Gesture = Future<void> Function(WidgetTester tester);

/// Stays on what is under [target].
Gesture _hold(Finder target) => (tester) async {
  if (target.hitTestable().evaluate().isEmpty) await _reveal(tester, target);
  await tester.longPress(target);
  await _settle(tester);
};

/// Slides what is under [target] by [distance], and stays there.
Gesture _slide(Finder target, double distance) => (tester) async {
  if (target.hitTestable().evaluate().isEmpty) await _reveal(tester, target);
  final finger = await tester.startGesture(tester.getCenter(target));
  await finger.moveBy(Offset(30 * distance.sign, 0));
  await finger.moveBy(Offset(distance, 0));
  await tester.pumpAndSettle();
};

/// Moves the page up by [distance].
Gesture _scroll(double distance) => (tester) async {
  tester.state<ScrollableState>(_page).position.jumpTo(distance);
  await _settle(tester);
};

/// What shows once something is held down: where it is, and what to tap from there.
final heldScreens = <String, ((String, List<Finder>), Gesture)>{
  // Only moved a little, for no line to be cut by the bar at the bottom.
  'fiche_chiot': ((_puppy, []), _scroll(18)),
  'garde_suite': (('/garde/lea', []), _scroll(700)),
  'garde_aide': (('/garde/lea', []), _scroll(1500)),
  'geste_animal': (('/', []), _hold(_rex)),
  'geste_poids': (
    ('/', [_rex, find.text('Poids').first]),
    _hold(find.textContaining('32,4 kg').last),
  ),
  'geste_document': (('/', [_rex, find.text('Documents')]), _hold(find.text('Ordonnance.pdf'))),
  'geste_photo': ((_album, []), _hold(_photoOf('Photo du 6 déc. 2026'))),
  'geste_veto': (('/vets', []), _hold(find.text('Clinique des Lilas'))),
};

/// The same, with the date of the day in it.
final datedHeldScreens = <String, ((String, List<Finder>), Gesture)>{
  'geste_rappel': (('/reminders', []), _hold(find.text('Rage'))),
};

/// What shows behind a line on its way out.
final slidScreens = <String, ((String, List<Finder>), Gesture)>{
  'geste_fait': (('/reminders', []), _slide(find.text('Rage'), 170)),
  'geste_reporter': (('/reminders', []), _slide(find.text('Rage'), -170)),
  // Not far enough yet.
  'geste_supprimer_a_peine': (
    ('/', [_rex, find.text('Vaccins').first]),
    _slide(find.text('Leptospirose'), -90),
  ),
  'geste_supprimer': (
    ('/', [_rex, find.text('Vaccins').first]),
    _slide(find.text('Leptospirose'), -170),
  ),
};

/// Those that show today's date: no picture can be compared with them.
final datedScreens = <String, (String, List<Finder>)>{
  'anniversaire': (_birthday, []),
  'peser': ('/', [_weighRex]),
  'reporter': ('/reminders', [find.text('Rage'), find.text('Reporter')]),
  'calendrier': ('/reminders', [find.byTooltip('Voir le calendrier')]),
  'nouveau_journal': (
    '/',
    [_rex, _records('Journal'), find.text('Ajouter')],
  ),
  'nouveau_vaccin': ('/', [_rex, find.text('Vaccins').first, find.text('Ajouter')]),
  'nouveau_traitement': (
    '/',
    [
      _rex,
      find.text('Traitements').first,
      find.text('Ajouter'),
      find.text('7 jours'),
      find.text('Un jour sur deux'),
      find.text('Plus de détails'),
      // For the page not to stop in the middle of a row of chips.
      find.widgetWithText(ChoiceChip, '3 fois'),
    ],
  ),
};

/// Every other screen worth a look: where it is, and what to tap from there.
final sampleScreens = <String, (String, List<Finder>)>{
  'accueil': ('/', []),
  'hors_ligne': (_offline, []),
  'a_verifier': (_toCheck, []),
  'note_a_verifier': (_toCheck, [find.text('Voir')]),
  'accueil_rendez_vous': (_appointments, []),
  'accueil_repas': (_meals, []),
  'accueil_mis_a_jour': (_updated, []),
  'nouveautes': (_updated, [find.text('Pawfolio a été mis à jour')]),
  'rappels': ('/reminders', []),
  'rappels_astuce': (_firstTime, []),
  'ajouter_rappel': ('/reminders', [find.byTooltip('Ajouter')]),
  'fiche': ('/', [_rex]),
  'fiche_chat': ('/', [find.text('Mia')]),
  'en_souvenir': ('/', [find.text('Oscar')]),
  'formulaire_souvenir': ('/', [find.text('Oscar'), find.text('En souvenir')]),
  'vaccins': ('/', [_rex, find.text('Vaccins').first]),
  'poids': ('/', [_rex, find.text('Poids').first]),
  'formulaire_vaccin': ('/', [_rex, find.text('Vaccins').first, find.text('Leptospirose')]),
  'traitements': ('/', [_rex, find.text('Traitements').first]),
  'formulaire_traitement': (
    '/',
    [_rex, find.text('Traitements').first, find.text('Amoxicilline')],
  ),
  'formulaire_cure': (
    '/',
    [_rex, find.text('Traitements').first, find.text('Cardalis'), _someDays],
  ),
  'stock': (
    '/',
    [_rex, find.text('Traitements').first, find.text("J'en ai racheté")],
  ),
  'formulaire_animal': ('/', [find.text('Noisette'), _petMenu, find.text('Modifier Noisette')]),
  'formulaire_menu': (
    '/',
    [
      find.text('Noisette'),
      _petMenu,
      find.text('Modifier Noisette'),
      find.byTooltip("Plus d'actions"),
    ],
  ),
  'nouvel_animal': ('/', [find.text('Ajouter')]),
  'formulaire_visite': (
    '/',
    [_rex, find.text('Rendez-vous').first, find.text('Boiterie patte avant')],
  ),
  'rendez_vous': ('/', [_rex, find.text('Rendez-vous').first]),
  'formulaire_rendez_vous': (
    '/',
    [_rex, find.text('Rendez-vous').first, find.text('Contrôle annuel')],
  ),
  'rappel_pesee': ('/', [_rex, find.text('Poids').first, find.text('Rappel de pesée')]),
  'cible': ('/', [_rex, find.text('Poids').first, find.text('Poids cible')]),
  // The rest of the page.
  'fiche_suite': ('/', [_rex, find.text('Pratique')]),
  'historique': (_history, []),
  'recherche': (_history, [find.byTooltip("Chercher dans l'historique")]),
  'journal': ('/', [_rex, _records('Journal')]),
  'formulaire_journal': ('/', _limp),
  'video': ('/', [..._limp.take(2), find.byType(PlayMark)]),
  'passage_video': ('/', [..._limp, find.text('Ajouter une photo ou une vidéo'), _longVideo]),
  'soins': ('/', [_rex, _records('Soins courants')]),
  'formulaire_soin': ('/', [_rex, _records('Soins courants'), find.text('Griffes')]),
  'nouveau_soin': (
    '/',
    [find.text('Mia'), _records('Soins courants'), find.text('Ajouter'), find.text('Dents')],
  ),
  'repas': (_meals, [find.textContaining('par Alix')]),
  'repas_deja': (_meals, [find.byTooltip('Noter un repas de Rex'), find.byTooltip('Noter un repas de Rex')]),
  'formulaire_repas': (_meals, [find.textContaining('par Alix'), find.textContaining('7 h 40')]),
  'repas_vide': ('/', [find.text('Mia'), _records('Repas')]),
  'chaleurs': (_heats, []),
  'formulaire_chaleurs': (_heats, [find.textContaining('28 oct.')]),
  'depenses': ('/', [_rex, find.text('Dépenses')]),
  'formulaire_depense': (
    '/',
    [_rex, find.text('Dépenses'), find.textContaining('14 nov.')],
  ),
  'ration': ('/', [_rex, _records('Ration')]),
  'formulaire_ration': ('/', [_rex, _records('Ration'), find.text('Modifier')]),
  'sac_de_croquettes': ('/', [_rex, _records('Ration'), find.text('Corriger')]),
  'sac_rachete': ('/', [_rex, _records('Ration'), find.text('Racheté')]),
  'documents': ('/', [_rex, find.text('Documents')]),
  'silhouette': (
    '/pets/rex/poids',
    [find.text('Silhouette'), find.text('Trop rond')],
  ),
  'silhouette_chat': ('/pets/mia/poids', [find.text('Vérifier sa silhouette'), find.text('Bien')]),
  'silhouette_lapin': (
    '/pets/noisette/poids',
    [find.text('Vérifier sa silhouette'), find.text('Trop maigre')],
  ),
  'album': (_album, []),
  'album_photo': (_album, [_photoOf('Première neige').first]),
  'album_vide': ('/pets/mia/album', []),
  'formulaire_photo': (
    _album,
    [_photoOf('Première neige').first, find.byTooltip("Plus d'actions"), find.text('Modifier')],
  ),
  'son_annee': (_album, [find.text('Rex en 2026')]),
  // The photos to choose from.
  'son_annee_photos': (_album, [find.text('Rex en 2026'), _photoOf('Photo du 5 avr. 2026')]),
  'premiere_annee': (_puppyYear, []),
  'premiere_annee_suite': (_puppyYear, [find.text("Sa visite d'un an")]),
  'premiere_annee_chaton': (_kittenYear, []),
  'options_document': (
    '/',
    [_rex, find.text('Documents'), find.byTooltip('Options de Ordonnance.pdf')],
  ),
  'export': ('/', [_rex, _petMenu, find.text('Autres formats')]),
  'fiche_garde': ('/', [_rex, find.text('Faire garder')]),
  'fiche_garde_pdf': (
    '/',
    // Down to the end: the button would hide half of its vets.
    [_rex, find.text('Faire garder'), find.text('Une fiche PDF'), find.text('Cabinet du Parc')],
  ),
  'fiche_garde_en_cours': (_cared, [find.text('Faire garder')]),
  'garde': ('/garde/lea', []),
  'garde_apercu': ('/garde/lea?apercu', []),
  'garde_bientot': ('/garde/bientot', []),
  'garde_finie': ('/garde/finie', []),
  'voyage': ('/', [_rex, find.text('Prêt à voyager\u00A0?')]),
  'vetos': ('/vets', []),
  'veto_principal': ('/vets', [find.text('Clinique des Lilas'), find.text('Modifier')]),
  'nouveau_veto': ('/vets', [find.text('Ajouter un vétérinaire à la main')]),
  'conseils': ('/', [find.textContaining('Conseil du jour')]),
  'aliments': ('/', [find.text('Peut-il en manger ?')]),
  'aliments_lapin': ('/', [find.text('Peut-il en manger ?'), find.text('Lapin')]),
  'urgence': ('/', [find.text('Urgence')]),
  'urgence_animal': ('/', [find.text('Urgence'), find.widgetWithText(ChoiceChip, 'Mia')]),
  'urgence_poison': ('/', [find.text('Urgence'), find.text('Il a avalé quelque chose')]),
  'urgence_vetos': ('/', [find.text('Urgence'), find.text('Un autre véto')]),
  'medaille': ('/', [_rex, find.text('QR code pour sa médaille')]),
  'perdu': ('/', [find.text('Urgence'), find.text('Rex est perdu')]),
  'affiche': (
    '/',
    [find.text('Urgence'), find.text('Rex est perdu'), find.byType(LostPoster)],
  ),
  'profil': ('/profile', []),
  'profil_notifications': ('/profile', [find.text('Notifications')]),
  'notifications': ('/profile', [find.text('Notifications'), find.text('Rendez-vous')]),
  'signaler': ('/profile', [find.text('Signaler un problème')]),
  'profil_compte': ('/profile', [find.text('Compte')]),
  'mot_de_passe': ('/profile', [find.text('Compte'), find.text('Changer de mot de passe')]),
  'deconnexion': ('/profile', [find.text('Compte'), find.text('Se déconnecter')]),
  'profil_donnees': ('/profile', [find.text('Mes données')]),
  'remettre_sauvegarde': (
    '/profile',
    [find.text('Mes données'), find.text('Remettre une sauvegarde')],
  ),
  'profil_foyer': ('/profile', [find.text('Foyer')]),
  'invitation': ('/profile', [find.text('Foyer'), find.text("Inviter quelqu'un")]),
  'connexion': ('/login', []),
  'inscription': ('/login', [find.text('Créer un compte')]),
  'bienvenue': ('/onboarding', []),
  'premier_animal': ('/onboarding', [find.text('Continuer')]),
};
