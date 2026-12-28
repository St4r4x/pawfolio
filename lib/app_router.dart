import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_shell.dart';
import 'auth_redirect.dart';
import 'motion.dart';
import 'providers/account_provider.dart';
import 'providers/password_recovery_provider.dart';
import 'screens/album/album_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/auth/signup_screen.dart';
import 'screens/emergency/emergency_screen.dart';
import 'screens/emergency/other_vets_screen.dart';
import 'screens/emergency/poison_screen.dart';
import 'screens/first_year/first_year_screen.dart';
import 'screens/foods/foods_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/home/widgets/shortcut_listener.dart';
import 'screens/lost/lost_pet_screen.dart';
import 'screens/moments/moments_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/pet_detail/pet_detail_screen.dart';
import 'screens/pet_detail/widgets/pet_history.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/records/care_routines_screen.dart';
import 'screens/records/documents_screen.dart';
import 'screens/records/expenses_screen.dart';
import 'screens/records/heats_screen.dart';
import 'screens/records/journal_screen.dart';
import 'screens/records/treatments_screen.dart';
import 'screens/records/vaccinations_screen.dart';
import 'screens/records/vet_visits_screen.dart';
import 'screens/records/weight_screen.dart';
import 'screens/reminders/reminders_screen.dart';
import 'screens/tips/tips_screen.dart';
import 'screens/ration/ration_screen.dart';
import 'screens/sitter/sitter_screen.dart';
import 'screens/tag/tag_screen.dart';
import 'screens/travel/travel_screen.dart';
import 'screens/vets/vets_screen.dart';
import 'screens/year/year_screen.dart';
import 'widgets/ready_sheet.dart';
import 'widgets/page_column.dart';

/// The pages under a pet's own.
final _petScreens = <String, Widget Function(String petId)>{
  'vaccins': (petId) => VaccinationsScreen(petId: petId),
  'traitements': (petId) => TreatmentsScreen(petId: petId),
  'rendez-vous': (petId) => VetVisitsScreen(petId: petId),
  'poids': (petId) => WeightScreen(petId: petId),
  'journal': (petId) => JournalScreen(petId: petId),
  'soins': (petId) => CareRoutinesScreen(petId: petId),
  'repas': (petId) => MomentsScreen(petId: petId),
  'chaleurs': (petId) => HeatsScreen(petId: petId),
  'depenses': (petId) => ExpensesScreen(petId: petId),
  'ration': (petId) => RationScreen(petId: petId),
  'documents': (petId) => DocumentsScreen(petId: petId),
  'album': (petId) => AlbumScreen(petId: petId),
  'premiere-annee': (petId) => FirstYearScreen(petId: petId),
  'historique': (petId) => HistoryScreen(petId: petId),
  'perdu': (petId) => LostPetScreen(petId: petId),
  'voyage': (petId) => TravelScreen(petId: petId),
  'medaille': (petId) => TagScreen(petId: petId),
};

/// A page of its own, over the tabs. Under the one it is reached from: opened straight from its
/// address, in a browser, it then has somewhere to go back to.
GoRoute _overTabs(
  String path,
  Widget Function(GoRouterState state) screen, {
  List<RouteBase> routes = const [],
}) => GoRoute(
  path: path,
  parentNavigatorKey: rootNavigatorKey,
  pageBuilder: (context, state) => _page(context, state, screen(state)),
  routes: routes,
);

/// A page that slides in over the tabs, or appears at once when animations are
/// turned off. On a computer, it is no wider than they are.
Page<void> _page(BuildContext context, GoRouterState state, Widget child) {
  final duration = AppMotion.durationOrInstant(context, AppMotion.transitionDuration);
  return CustomTransitionPage(
    key: state.pageKey,
    child: PageColumn(child: child),
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) => SharedAxisTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      transitionType: SharedAxisTransitionType.horizontal,
      child: child,
    ),
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshStream = GoRouterRefreshStream(
    Supabase.instance.client.auth.onAuthStateChange,
  );
  // refreshStream's own subscription (above) is registered on the raw auth
  // stream before authEventProvider's, so on a real passwordRecovery event
  // it can fire redirect() before isPasswordRecoveryProvider flips to true,
  // missing that pass. This re-triggers redirect once the flag actually
  // updates. (Also fires on clear(), though that path already re-triggers
  // via ResetPasswordScreen's explicit context.go('/').)
  ref.listen(
    isPasswordRecoveryProvider,
    (previous, next) => refreshStream.refresh(),
  );

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: refreshStream,
    redirect: (context, state) {
      final auth = Supabase.instance.client.auth;
      return authRedirect(
        loggedIn: auth.currentSession != null,
        location: state.matchedLocation,
        isPasswordRecovery: ref.read(isPasswordRecoveryProvider),
        needsOnboarding: needsOnboarding(
          auth.currentUser,
          seenBy: ref.read(onboardingSeenProvider),
        ),
      );
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      // Opened from a link, by someone who may have no account: nothing here belongs to the
      // user who is signed in.
      _overTabs(
        '/garde/:lien',
        (state) => SitterScreen(
          secret: state.pathParameters['lien']!,
          isPreview: state.uri.queryParameters.containsKey('apercu'),
        ),
        routes: [
          _overTabs(
            'aliments',
            (state) => FoodsScreen(
              species: state.uri.queryParameters['espece'],
              swallowedPath: '/garde/${state.pathParameters['lien']}/poison',
            ),
          ),
          _overTabs(
            'poison',
            (state) => PoisonScreen(foodsPath: '/garde/${state.pathParameters['lien']}/aliments'),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const ShortcutListener(child: HomeScreen()),
                routes: [
                  _overTabs('conseils', (_) => const TipsScreen()),
                  _overTabs(
                    'aliments',
                    (state) => FoodsScreen(species: state.uri.queryParameters['espece']),
                  ),
                  _overTabs(
                    'urgence',
                    (_) => const EmergencyScreen(),
                    routes: [
                      _overTabs('poison', (_) => const PoisonScreen()),
                      _overTabs('vetos', (_) => const OtherVetsScreen()),
                    ],
                  ),
                  _overTabs(
                    'pets/:id',
                    (state) => PetDetailScreen(petId: state.pathParameters['id']!),
                    routes: [
                      _overTabs(
                        'annee',
                        (state) => YearScreen(
                          petId: state.pathParameters['id']!,
                          year: int.tryParse(state.uri.queryParameters['de'] ?? ''),
                        ),
                      ),
                      for (final MapEntry(key: path, value: screen) in _petScreens.entries)
                        _overTabs(path, (state) => screen(state.pathParameters['id']!)),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/reminders',
                builder: (context, state) => const RemindersScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/vets',
                builder: (context, state) => const VetsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  for (final MapEntry(key: path, value: screen) in profileScreens.entries)
                    _overTabs(path, (_) => screen()),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen(
      (_) => notifyListeners(),
      // Failing to renew the session changes nothing to where the user may go.
      onError: (Object _) {},
    );
  }

  late final StreamSubscription<dynamic> _subscription;

  void refresh() => notifyListeners();

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
