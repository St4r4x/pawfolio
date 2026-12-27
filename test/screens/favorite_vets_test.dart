import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/providers/link_opener_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/vet_search_providers.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/records/vaccination_form.dart';
import 'package:pawfolio/screens/records/vaccinations_screen.dart';
import 'package:pawfolio/screens/records/vet_visits_screen.dart';
import 'package:pawfolio/screens/vets/vets_screen.dart';
import 'package:pawfolio/vets/geocoding_service.dart';
import 'package:pawfolio/vets/vet_clinic.dart';
import 'package:pawfolio/vets/vet_search_service.dart';
import 'package:pawfolio/widgets/labeled_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fake_records.dart';

FavoriteVet _vet(String id, String name, {String? phone, bool isMain = false}) => FavoriteVet(
  id: id,
  isMain: isMain,
  clinic: VetClinic(id: 'node/$id', name: name, latitude: 48.5, longitude: 2.25, phone: phone),
);

void main() {
  late FakeRecords records;
  late List<Uri> opened;
  Object? openFailure;

  /// What the search says of the clinic besides its name and number.
  late String tags;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    opened = [];
    openFailure = null;
    tags = '';
  });

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    tester.view
      ..physicalSize = const Size(400, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...records.overrides,
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
          linkOpenerProvider.overrideWithValue((link) async {
            if (openFailure case final failure?) throw failure;
            opened.add(link);
          }),
          geocodingServiceProvider.overrideWithValue(
            GeocodingService(
              client: MockClient(
                (_) async =>
                    http.Response('[{"lat":"48.5","lon":"2.25","display_name":"Ici"}]', 200),
              ),
            ),
          ),
          vetSearchServiceProvider.overrideWithValue(
            VetSearchService(
              client: MockClient(
                (_) async => http.Response(
                  '{"elements":[{"type":"node","id":1,"lat":48.5,"lon":2.25,'
                  '"tags":{"name":"Clinique du Parc","phone":"01 42 00 00 00"$tags}}]}',
                  200,
                ),
              ),
            ),
          ),
        ],
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('the Vétos tab', () {
    testWidgets('keeps a search result as a favorite', (tester) async {
      records = FakeRecords();
      await pumpScreen(tester, const VetsScreen());
      await tester.enterText(find.byType(TextField), 'Paris');
      await tapAndSettle(tester, find.byIcon(Icons.search));

      await tapAndSettle(tester, find.byTooltip('Ajouter aux favoris'));
      expect(records.favoriteVets.rows.single.clinic.phone, '01 42 00 00 00');
      expect(find.byTooltip('Retirer des favoris'), findsOneWidget);

      await tapAndSettle(tester, find.byTooltip('Effacer la recherche'));
      expect(find.text('Mes vétérinaires'), findsOneWidget);
      expect(find.text('Clinique du Parc'), findsOneWidget);
    });

    testWidgets('keeps its opening hours, renewed by each search that finds it', (tester) async {
      records = FakeRecords(
        favoriteVets: [
          FavoriteVet(
            id: '1',
            hoursSeenOn: DateTime(2025, 3, 2),
            clinic: const VetClinic(
              id: 'node/1',
              name: 'Mon véto',
              hours: '08:00-12:00',
              latitude: 48.5,
              longitude: 2.25,
            ),
          ),
        ],
      );
      tags = ',"opening_hours":"09:00-18:00","emergency":"yes"';
      await pumpScreen(tester, const VetsScreen());
      // The card says whether it is open, its menu says when.
      Future<void> hoursAre(String hours, {required String? seenOn}) async {
        await tapAndSettle(tester, find.byTooltip("Plus d'actions"));
        expect(find.text('Tous les jours'), findsOneWidget);
        expect(find.text(hours), findsOneWidget);
        expect(find.text('Vus sur OpenStreetMap'), seenOn == null ? findsNothing : findsOneWidget);
        if (seenOn != null) expect(find.text('le $seenOn'), findsOneWidget);
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();
      }

      expect(find.textContaining(RegExp('Ouvert maintenant|Fermé')), findsOneWidget);
      expect(find.textContaining('–'), findsNothing);
      await hoursAre('8\u00a0h – 12\u00a0h', seenOn: '2 mars 2025');

      await tester.enterText(find.byType(TextField), 'Paris');
      await tapAndSettle(tester, find.byIcon(Icons.search));
      // Just read: there is no need for a date.
      await hoursAre('9\u00a0h – 18\u00a0h', seenOn: null);

      await tapAndSettle(tester, find.byTooltip('Effacer la recherche'));
      expect(find.text('Mon véto'), findsOneWidget);
      expect(find.textContaining('Prend les urgences'), findsOneWidget);
      await hoursAre('9\u00a0h – 18\u00a0h', seenOn: shortDate(DateTime.now()));
    });

    testWidgets('a search that no longer says when it is open changes nothing', (tester) async {
      records = FakeRecords(
        favoriteVets: [
          FavoriteVet(
            id: '1',
            hoursSeenOn: DateTime(2025, 3, 2),
            clinic: const VetClinic(id: 'node/1', name: 'Mon véto', hours: '08:00-12:00'),
          ),
        ],
      );
      await pumpScreen(tester, const VetsScreen());
      await tester.enterText(find.byType(TextField), 'Paris');
      await tapAndSettle(tester, find.byIcon(Icons.search));
      await tapAndSettle(tester, find.byTooltip("Plus d'actions"));
      expect(find.text('Vus sur OpenStreetMap'), findsOneWidget);
      expect(find.text('le 2 mars 2025'), findsOneWidget);
      expect(records.favoriteVets.rows.single.clinic.hours, '08:00-12:00');
    });

    testWidgets('keeps the site that a search finds, and opens it', (tester) async {
      records = FakeRecords(favoriteVets: [_vet('1', 'Mon véto')]);
      tags = ',"website":"www.parc.fr"';
      await pumpScreen(tester, const VetsScreen());
      await tapAndSettle(tester, find.text('Mon véto'));
      expect(find.text('Ouvrir son site'), findsNothing);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Paris');
      await tapAndSettle(tester, find.byIcon(Icons.search));
      await tapAndSettle(tester, find.byTooltip('Effacer la recherche'));
      expect(records.favoriteVets.rows.single.clinic.website, 'https://www.parc.fr');

      await tapAndSettle(tester, find.text('Mon véto'));
      await tapAndSettle(tester, find.text('Ouvrir son site'));
      expect(opened, [Uri.parse('https://www.parc.fr')]);
      openFailure = StateError('no browser');
      await tapAndSettle(tester, find.text('Mon véto'));
      await tapAndSettle(tester, find.text('Ouvrir son site'));
      expect(find.text("Impossible d'ouvrir son site, parc.fr."), findsOneWidget);
    });

    testWidgets('a site that was typed is not replaced by another', (tester) async {
      records = FakeRecords(
        favoriteVets: [
          const FavoriteVet(
            id: '1',
            clinic: VetClinic(id: 'node/1', name: 'Mon véto', website: 'https://rdv.fr/parc'),
          ),
        ],
      );
      tags = ',"website":"www.parc.fr"';
      await pumpScreen(tester, const VetsScreen());
      await tester.enterText(find.byType(TextField), 'Paris');
      await tapAndSettle(tester, find.byIcon(Icons.search));
      expect(records.favoriteVets.rows.single.clinic.website, 'https://rdv.fr/parc');
    });

    testWidgets('calls a favorite, and shows the way there', (tester) async {
      records = FakeRecords(favoriteVets: [_vet('1', 'Clinique du Parc', phone: '01 42 00 00 00')]);
      await pumpScreen(tester, const VetsScreen());

      await tapAndSettle(tester, find.text('Appeler'));
      await tapAndSettle(tester, find.text('Itinéraire'));

      expect(opened.first, Uri.parse('tel:0142000000'));
      expect(opened.last.host, 'www.google.com');
    });

    testWidgets('gives the number when the phone cannot call', (tester) async {
      openFailure = StateError('no dialer');
      records = FakeRecords(favoriteVets: [_vet('1', 'Clinique du Parc', phone: '01 42 00 00 00')]);
      await pumpScreen(tester, const VetsScreen());

      await tapAndSettle(tester, find.text('Appeler'));

      expect(find.text('Appel impossible. Le numéro est le 01 42 00 00 00.'), findsOneWidget);
    });

    testWidgets('lets a missing number be filled in', (tester) async {
      records = FakeRecords(favoriteVets: [_vet('1', 'Clinique du Parc')]);
      await pumpScreen(tester, const VetsScreen());
      expect(find.text('Appeler'), findsNothing);

      await tapAndSettle(tester, find.text('Ajouter le numéro'));
      await tester.enterText(find.byType(TextField).at(2), 'demain');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Vérifie le numéro de téléphone.'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(2), '01 42 00 00 00');
      await tapAndSettle(tester, find.text('Enregistrer'));

      expect(records.favoriteVets.rows.single.clinic.phone, '01 42 00 00 00');
      expect(find.text('Appeler'), findsOneWidget);
    });

    testWidgets('keeps whom to call when it is closed', (tester) async {
      records = FakeRecords(favoriteVets: [_vet('1', 'Clinique du Parc', phone: '01 42 00 00 00')]);
      await pumpScreen(tester, const VetsScreen());
      await tapAndSettle(tester, find.text('Clinique du Parc'));
      expect(find.text('Appeler le numéro de garde'), findsNothing);
      await tapAndSettle(tester, find.text('Modifier'));
      await tester.enterText(find.byType(TextField).at(3), 'la nuit');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Vérifie le numéro de garde.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(3), '06 00 00 00 00');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(records.favoriteVets.rows.single.clinic.onCallPhone, '06 00 00 00 00');

      await tapAndSettle(tester, find.text('Clinique du Parc'));
      await tapAndSettle(tester, find.text('Appeler le numéro de garde'));
      expect(opened.single, Uri.parse('tel:0600000000'));
    });

    testWidgets('adds a vet by hand, and goes to its address', (tester) async {
      records = FakeRecords();
      await pumpScreen(tester, const VetsScreen());
      await tapAndSettle(tester, find.text('Ajouter un vétérinaire à la main'));
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Indique le nom du vétérinaire.'), findsOneWidget);

      // The first field is the search, under the form.
      await tester.enterText(find.byType(TextField).at(1), 'Dr Martin');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Dr Martin'), findsOneWidget);
      expect(find.text('Itinéraire'), findsNothing);

      await tapAndSettle(tester, find.text('Dr Martin'));
      await tapAndSettle(tester, find.text('Modifier'));
      Finder field(String label) => find.descendant(
        of: find.widgetWithText(LabeledField, label),
        matching: find.byType(TextField),
      );
      await tester.enterText(field('Adresse'), '3 rue Haute, Lyon');
      await tester.enterText(field('Site'), 'le site du docteur');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.textContaining("Vérifie l'adresse du site"), findsOneWidget);
      await tester.enterText(field('Site'), 'dr-martin.fr');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(records.favoriteVets.rows, hasLength(1));
      expect(records.favoriteVets.rows.single.clinic.website, 'https://dr-martin.fr');

      await tapAndSettle(tester, find.text('Itinéraire'));
      expect(opened.single.queryParameters['destination'], '3 rue Haute, Lyon');
    });

    testWidgets('adds a vet missing from the results, then shows the favorites', (tester) async {
      records = FakeRecords();
      await pumpScreen(tester, const VetsScreen());
      await tester.enterText(find.byType(TextField), 'Paris');
      await tapAndSettle(tester, find.byIcon(Icons.search));

      final byHand = find.text('Ajouter un vétérinaire à la main');
      await tapAndSettle(tester, byHand);
      await tapAndSettle(tester, find.byTooltip('Fermer'));
      // Nothing added: the results are still there.
      expect(find.text('Clinique du Parc'), findsOneWidget);

      await tapAndSettle(tester, byHand);
      await tester.enterText(find.byType(TextField).at(1), 'Dr Martin');
      await tapAndSettle(tester, find.text('Enregistrer'));

      expect(find.text('Mes vétérinaires'), findsOneWidget);
      expect(find.text('Dr Martin'), findsOneWidget);
      expect(find.text('Clinique du Parc'), findsNothing);
    });

    testWidgets('has one main vet at a time, shown first', (tester) async {
      records = FakeRecords(
        favoriteVets: [_vet('1', 'Clinique du Parc', isMain: true), _vet('2', 'Clinique des Lilas')],
      );
      await pumpScreen(tester, const VetsScreen());
      double top(String name) => tester.getTopLeft(find.text(name)).dy;
      expect(top('Clinique du Parc'), lessThan(top('Clinique des Lilas')));

      await tapAndSettle(tester, find.text('Clinique des Lilas'));
      await tapAndSettle(tester, find.text('Modifier'));
      await tapAndSettle(tester, find.byType(Switch));
      await tapAndSettle(tester, find.text('Enregistrer'));

      expect(records.favoriteVets.rows.map((vet) => vet.isMain), [false, true]);
      expect(find.textContaining('Vétérinaire principal'), findsOneWidget);
      expect(top('Clinique des Lilas'), lessThan(top('Clinique du Parc')));

      await tapAndSettle(tester, find.text('Clinique des Lilas'));
      await tapAndSettle(tester, find.text('Modifier'));
      await tapAndSettle(tester, find.byType(Switch));
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.textContaining('Vétérinaire principal'), findsNothing);
    });

    testWidgets('removes a favorite only once confirmed', (tester) async {
      records = FakeRecords(favoriteVets: [_vet('1', 'Clinique du Parc')]);
      await pumpScreen(tester, const VetsScreen());

      await tapAndSettle(tester, find.byTooltip('Retirer des favoris'));
      await tapAndSettle(tester, find.text('Annuler'));
      expect(records.favoriteVets.rows, hasLength(1));

      await tapAndSettle(tester, find.byTooltip('Retirer des favoris'));
      await tapAndSettle(tester, find.text('Retirer'));
      expect(records.favoriteVets.rows, isEmpty);
      expect(find.text('Clinique du Parc'), findsNothing);
    });
  });

  group('a visit', () {
    const screen = VetVisitsScreen(petId: 'p1');
    final parc = _vet('1', 'Clinique du Parc');
    final lilas = _vet('2', 'Clinique des Lilas');

    Future<VetVisit> addVisit(WidgetTester tester, {Finder? choose}) async {
      await pumpScreen(tester, screen);
      await tapAndSettle(tester, find.text('Ajouter'));
      await tester.enterText(find.byType(TextField).first, 'Contrôle');
      if (choose != null) await tapAndSettle(tester, choose);
      await tapAndSettle(tester, find.text('Enregistrer'));
      return records.vetVisits.rows.last;
    }

    testWidgets("is with the user's vet when they have just one", (tester) async {
      records = FakeRecords(favoriteVets: [parc]);
      expect((await addVisit(tester)).vetId, '1');
      expect(find.textContaining('Clinique du Parc'), findsOneWidget);
    });

    testWidgets('can be with someone else', (tester) async {
      records = FakeRecords(favoriteVets: [parc]);
      final visit = await addVisit(tester, choose: find.text('Clinique du Parc'));
      expect(visit.vetId, isNull);
    });

    testWidgets('is with the main vet, unless told otherwise', (tester) async {
      records = FakeRecords(favoriteVets: [parc, _vet('2', 'Clinique des Lilas', isMain: true)]);
      expect((await addVisit(tester)).vetId, '2');

      final other = await addVisit(tester, choose: find.text('Clinique du Parc'));
      expect(other.vetId, '1');
    });

    testWidgets('assumes nothing with several vets', (tester) async {
      records = FakeRecords(favoriteVets: [parc, lilas]);
      expect((await addVisit(tester)).vetId, isNull);
    });

    testWidgets('is with the vet that was tapped', (tester) async {
      records = FakeRecords(favoriteVets: [parc, lilas]);
      final visit = await addVisit(tester, choose: find.text('Clinique des Lilas'));
      expect(visit.vetId, '2');
    });

    testWidgets('keeps its vet when edited', (tester) async {
      records = FakeRecords(
        favoriteVets: [parc, lilas],
        vetVisits: [
          VetVisit(id: 'r1', petId: 'p1', visitDate: DateTime(2026), reason: 'Bilan', vetId: '2'),
        ],
      );
      await pumpScreen(tester, screen);
      await tapAndSettle(tester, find.text('Bilan'));
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(records.vetVisits.rows.single.vetId, '2');
    });

    testWidgets('can have a price, added up by year', (tester) async {
      records = FakeRecords(
        vetVisits: [
          VetVisit(id: 'r3', petId: 'p1', visitDate: DateTime(2024, 9), reason: 'Bilan'),
          VetVisit(id: 'r2', petId: 'p1', visitDate: DateTime(2024, 3), reason: 'Boiterie', price: 60),
          VetVisit(id: 'r1', petId: 'p1', visitDate: DateTime(2023, 3), reason: 'Puce'),
        ],
      );
      await pumpScreen(tester, screen);
      expect(find.text('Total : 60\u00a0€'), findsOneWidget);

      await tapAndSettle(tester, find.text('Bilan'));
      final price = find.descendant(
        of: find.widgetWithText(LabeledField, 'Prix'),
        matching: find.byType(TextField),
      );
      await tester.enterText(price, 'cher');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Vérifie le prix, par exemple 45,50.'), findsOneWidget);

      await tester.enterText(price, '45,5');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(records.vetVisits.rows.first.price, 45.5);
      expect(find.text('Total : 105,50\u00a0€'), findsOneWidget);
      // Nothing to add up in 2023.
      expect(find.text('2023'), findsOneWidget);
      expect(find.textContaining('Total'), findsOneWidget);

      await tapAndSettle(tester, find.text('Bilan'));
      expect(find.text('45,50'), findsOneWidget);
      await tester.enterText(price, '');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(records.vetVisits.rows.first.price, isNull);
    });
  });

  group('a vaccine', () {
    const screen = VaccinationsScreen(petId: 'p1');
    final parc = _vet('1', 'Clinique du Parc', isMain: true);
    final lilas = _vet('2', 'Clinique des Lilas');
    Vaccination rabies({String? vetId}) => Vaccination(
      id: 'v1',
      petId: 'p1',
      name: 'Rage',
      dateAdministered: DateTime(2024, 3),
      vetId: vetId,
    );

    testWidgets('says who gave it', (tester) async {
      records = FakeRecords(favoriteVets: [parc, lilas], vaccinations: [rabies()]);
      await pumpScreen(tester, screen);

      await tapAndSettle(tester, find.text('Rage'));
      // Unknown so far: the main vet isn't assumed after the fact.
      await tapAndSettle(tester, find.text('Clinique des Lilas'));
      await tapAndSettle(tester, find.text('Enregistrer'));

      expect(records.vaccinations.rows.single.vetId, '2');
      expect(find.textContaining('Clinique des Lilas'), findsOneWidget);
    });

    testWidgets('is renewed by the same vet, most often', (tester) async {
      records = FakeRecords(favoriteVets: [parc, lilas], vaccinations: [rabies(vetId: '2')]);
      await pumpScreen(
        tester,
        Scaffold(body: VaccinationForm(petId: 'p1', renews: rabies(vetId: '2'))),
      );
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(records.vaccinations.rows.last.vetId, '2');
    });

    testWidgets('keeps its vet when the favorites cannot be loaded', (tester) async {
      records = FakeRecords(vaccinations: [rabies(vetId: '2')]);
      records.favoriteVets.failure = StateError('down');
      await pumpScreen(tester, screen);
      await tapAndSettle(tester, find.text('Rage'));
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(records.vaccinations.rows.single.vetId, '2');
    });
  });
}
