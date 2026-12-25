import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/screens/foods/foods_screen.dart';

void main() {
  Future<void> open(WidgetTester tester, {List<String> species = const []}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith(
            (ref) async => [
              for (final one in species) Pet(id: one, ownerId: 'u1', name: 'Filou', species: one),
            ],
          ),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, _) => const FoodsScreen()),
              GoRoute(path: '/urgence', builder: (_, _) => const Text('La page Urgence')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
  }

  bool isChosen(WidgetTester tester, String species) =>
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, species)).selected;

  testWidgets('the answer is about the species of the pet, then of any other', (tester) async {
    await open(tester, species: ['cat']);
    expect(isChosen(tester, 'Chat'), isTrue);

    await search(tester, 'lys');
    expect(find.text('Toxique'), findsOneWidget);

    await tester.tap(find.text('Chien'));
    await tester.pumpAndSettle();
    expect(find.text('Toxique'), findsNothing);
    expect(find.text('À éviter'), findsOneWidget);
  });

  testWidgets('a pet of no known species gets the answers for a dog', (tester) async {
    await open(tester, species: ['other']);

    expect(isChosen(tester, 'Chien'), isTrue);
    expect(find.text('Autre'), findsNothing);
  });

  testWidgets('what no source settles is not passed over in silence', (tester) async {
    await open(tester, species: ['bird']);
    await search(tester, 'xylitol');

    expect(find.text('Xylitol : on ne sait pas.'), findsOneWidget);
    expect(find.textContaining("n'en donne pas et demande à ton véto"), findsOneWidget);
  });

  testWidgets('neither is what is not in the list', (tester) async {
    await open(tester);
    await search(tester, 'quinoa');

    expect(find.textContaining("« quinoa » n'est pas dans la liste"), findsOneWidget);
    expect(find.textContaining("n'en donne pas et demande à ton véto"), findsOneWidget);

    await tester.tap(find.byTooltip('Effacer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('quinoa'), findsNothing);
    expect(find.text('Alcool'), findsOneWidget);
  });

  testWidgets('a pet that already ate some is one tap away from help', (tester) async {
    await open(tester);

    await tester.tap(find.text('Il en a déjà avalé ?'));
    await tester.pumpAndSettle();
    expect(find.text('La page Urgence'), findsOneWidget);
  });
}
