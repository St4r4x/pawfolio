import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/app_shell.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/first_name_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/auth/login_screen.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/onboarding/onboarding_screen.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/profile/profile_screen.dart';
import 'package:pawfolio/screens/records/documents_screen.dart';
import 'package:pawfolio/screens/records/vaccinations_screen.dart';
import 'package:pawfolio/screens/records/vet_visits_screen.dart';
import 'package:pawfolio/screens/records/weight_screen.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';
import 'package:pawfolio/screens/tips/tips_screen.dart';
import 'package:pawfolio/screens/vets/vets_screen.dart';
import 'package:pawfolio/theme.dart';
import 'package:pawfolio/vets/vet_clinic.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../due_item.dart';
import '../fake_records.dart';

// Reference pictures of the key screens, in light and dark. After an intended
// change, redraw them with `flutter test --update-goldens test/golden` and
// look at the result.
//
// They only run on Linux, like CI: text is drawn slightly differently on macOS
// and Windows.

final _pets = [
  Pet(
    id: 'rex',
    ownerId: 'u1',
    name: 'Rex',
    species: 'dog',
    breed: 'Berger Allemand',
    birthDate: inDays(-5 * 365 - 90),
    sex: 'male',
    neutered: true,
    microchip: '250269812345678',
    allergies: 'Poulet',
    targetWeight: (min: 30, max: 32),
  ),
  Pet(
    id: 'mia',
    ownerId: 'u1',
    name: 'Mia',
    species: 'cat',
    breed: 'Maine Coon',
    birthDate: inDays(-6 * 365 - 90),
  ),
  const Pet(id: 'noisette', ownerId: 'u1', name: 'Noisette', species: 'other'),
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
  dueItem('Typhus-coryza', inDays(4), petId: 'mia', petName: 'Mia'),
  dueItem(
    'Contrôle annuel',
    inDays(19),
    petId: 'noisette',
    petName: 'Noisette',
    source: ReminderSource.vetVisit,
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
    notes: 'Clinique des Lilas, aucune réaction',
  ),
  Vaccination(
    id: 'v2',
    petId: 'rex',
    name: 'Leptospirose',
    dateAdministered: DateTime(2025, 3),
  ),
];

final _treatments = [
  Treatment(
    id: 't1',
    petId: 'rex',
    type: 'dewormer',
    name: 'Milbemax',
    dateGiven: DateTime(2026, 9, 24),
    nextDueDate: DateTime(2026, 12, 24),
  ),
];

final _visits = [
  VetVisit(
    id: 'r1',
    petId: 'rex',
    visitDate: DateTime(2026, 9, 3),
    reason: 'Boiterie patte avant',
    notes: 'Repos 10 jours',
    vetId: 'lilas',
  ),
];

const _vets = [
  FavoriteVet(
    id: 'lilas',
    clinic: VetClinic(
      id: 'node/1',
      name: 'Clinique des Lilas',
      address: '12 rue des Lilas, Lyon',
      phone: '04 72 00 00 00',
      latitude: 45.75,
      longitude: 4.85,
    ),
  ),
  FavoriteVet(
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

final _documents = [
  for (final (name, mimeType, source, record) in [
    ('Radio patte avant', 'image/jpeg', ReminderSource.vetVisit, 'r1'),
    ('Ordonnance.pdf', 'application/pdf', ReminderSource.vetVisit, 'r1'),
    ('Certificat antirabique.pdf', 'application/pdf', ReminderSource.vaccination, 'v1'),
    ('Passeport', 'image/jpeg', null, null),
  ])
    PetDocument(
      id: name,
      petId: 'rex',
      name: name,
      path: name,
      mimeType: mimeType,
      createdAt: DateTime(2026, 9, 3),
      record: source == null ? null : (source: source, id: record!),
    ),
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
    GoRoute(path: '/conseils', builder: (_, _) => const TipsScreen()),
    GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
    GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
  ],
);

void main() {
  setUpAll(() async {
    // The profile screen reads the signed-in user straight from Supabase.
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      anonKey: 'test',
      // Listening to incoming links needs a plugin that tests don't have.
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
    );

    // Loaded up front, the drawings are there from the first frame.
    for (final species in ['dog', 'cat']) {
      final drawing = SvgAssetLoader('assets/illustrations/pet_$species.svg');
      await svg.cache.putIfAbsent(drawing.cacheKey(null), () => drawing.loadBytes(null));
    }
  });

  Future<void> open(WidgetTester tester, String location, ThemeMode themeMode) async {
    tester.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => _pets),
          upcomingRemindersProvider.overrideWith((ref) async => _reminders),
          firstNameProvider.overrideWith((ref) => Stream.value('Camille')),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 24)),
          ...FakeRecords(
            vaccinations: _vaccinations,
            treatments: _treatments,
            vetVisits: _visits,
            weights: _weights,
            documents: _documents,
            favoriteVets: _vets,
          ).overrides,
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
    await tester.pumpAndSettle();
  }

  final rex = find.text('Rex');
  final screens = <String, (String, List<Finder>)>{
    'accueil': ('/', []),
    'rappels': ('/reminders', []),
    'fiche': ('/', [rex]),
    'fiche_chat': ('/', [find.text('Mia')]),
    'vaccins': ('/', [rex, find.text('Vaccins')]),
    'poids': ('/', [rex, find.text('Poids').first]),
    'formulaire_vaccin': ('/', [rex, find.text('Vaccins'), find.text('Leptospirose')]),
    'formulaire_animal': ('/', [find.text('Noisette'), find.byTooltip('Modifier Noisette')]),
    'formulaire_visite': (
      '/',
      [rex, find.text('Rendez-vous'), find.text('Boiterie patte avant')],
    ),
    'cible': ('/', [rex, find.text('Poids').first, find.text('Poids cible')]),
    'identite': ('/', [rex, find.text('Allergies')]),
    'documents': ('/', [rex, find.text('Documents')]),
    'vetos': ('/vets', []),
    'conseils': ('/', [find.textContaining('Conseil du jour')]),
    'profil': ('/profile', []),
    'connexion': ('/login', []),
    'premier_animal': ('/onboarding', [find.text('Continuer')]),
  };

  for (final MapEntry(key: name, value: (location, taps)) in screens.entries) {
    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      final mode = themeMode == ThemeMode.light ? 'clair' : 'sombre';
      testWidgets('$name, $mode', skip: !Platform.isLinux, (tester) async {
        // Tests replace shadows with solid shapes unless told otherwise.
        debugDisableShadows = false;
        try {
          await open(tester, location, themeMode);
          for (final target in taps) {
            await tester.ensureVisible(target);
            await tester.pumpAndSettle();
            await tester.tap(target);
            await tester.pumpAndSettle();
          }

          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/${name}_$mode.png'),
          );
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
