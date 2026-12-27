import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/vet_search_providers.dart';
import 'package:pawfolio/screens/vets/vets_screen.dart';
import 'package:pawfolio/screens/vets/widgets/vet_card.dart';
import 'package:pawfolio/vets/geocoding_service.dart';
import 'package:pawfolio/vets/vet_search_service.dart';

import '../fake_records.dart';

void main() {
  testWidgets('shows an initial prompt before any search', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: FakeRecords().overrides,
        child: const MaterialApp(home: VetsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cherche des vétérinaires près de chez toi'), findsOneWidget);
  });

  testWidgets('typing an address and submitting shows the results list', (tester) async {
    final geocodingClient = MockClient(
      (request) async => http.Response('[{"lat":"48.8566","lon":"2.3522","display_name":"Paris"}]', 200),
    );
    final vetClient = MockClient(
      (request) async => http.Response(
        '{"elements":[{"type":"node","id":1,"lat":48.857,"lon":2.353,"tags":{"name":"Clinique du Parc",'
        '"opening_hours":"Mo-Fr 08:30-19:00","emergency":"yes"}}]}',
        200,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...FakeRecords().overrides,
          geocodingServiceProvider.overrideWithValue(GeocodingService(client: geocodingClient)),
          vetSearchServiceProvider.overrideWithValue(VetSearchService(client: vetClient)),
        ],
        child: const MaterialApp(home: VetsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '10 Rue de Rivoli, Paris');
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();

    expect(find.text('Clinique du Parc'), findsOneWidget);
    expect(find.textContaining('Prend les urgences'), findsOneWidget);
    await tester.tap(find.byTooltip("Plus d'actions"));
    await tester.pumpAndSettle();
    expect(find.text('Lun. au ven.'), findsOneWidget);
    expect(find.text('8\u00a0h\u00a030 – 19\u00a0h'), findsOneWidget);
  });

  testWidgets('can show only those open now', (tester) async {
    final geocodingClient = MockClient(
      (request) async => http.Response('[{"lat":"48.8566","lon":"2.3522","display_name":"Paris"}]', 200),
    );
    String clinic(int id, String name, String hours) =>
        '{"type":"node","id":$id,"lat":48.857,"lon":2.35$id,'
        '"tags":{"name":"$name","opening_hours":"$hours"}}';
    final vetClient = MockClient(
      (request) async => http.Response(
        '{"elements":[${clinic(1, 'Ouvert', '08:00-20:00')},${clinic(2, 'Ferme', '08:00-12:00')},'
        '${clinic(3, 'Mystere', 'on demand')}]}',
        200,
      ),
    );
    tester.view
      ..physicalSize = const Size(400, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...FakeRecords().overrides,
          // A Tuesday.
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 15, 15)),
          geocodingServiceProvider.overrideWithValue(GeocodingService(client: geocodingClient)),
          vetSearchServiceProvider.overrideWithValue(VetSearchService(client: vetClient)),
        ],
        child: const MaterialApp(home: VetsScreen()),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Paris');
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    expect(find.byType(VetCard), findsNWidgets(3));
    expect(find.textContaining("Ouvert maintenant, jusqu'à 20\u00a0h"), findsOneWidget);
    expect(find.textContaining('Fermé, ouvre demain à 8\u00a0h'), findsOneWidget);

    await tester.tap(find.text('Ouverts maintenant (1)'));
    await tester.pumpAndSettle();
    expect(find.byType(VetCard), findsOneWidget);
    expect(find.text('Ouvert'), findsOneWidget);
    expect(find.text('1 vétérinaire à proximité'), findsOneWidget);

    await tester.tap(find.text('Ouverts maintenant (1)'));
    await tester.pumpAndSettle();
    expect(find.byType(VetCard), findsNWidgets(3));
  });

  testWidgets('shows an explicit error when the address has no match', (tester) async {
    final geocodingClient = MockClient((request) async => http.Response('[]', 200));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...FakeRecords().overrides,
          geocodingServiceProvider.overrideWithValue(GeocodingService(client: geocodingClient)),
        ],
        child: const MaterialApp(home: VetsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'nowhere at all');
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();

    expect(find.text('Adresse introuvable.'), findsOneWidget);
  });

  testWidgets('shows the empty state when the search finds no clinics', (tester) async {
    final geocodingClient = MockClient(
      (request) async => http.Response('[{"lat":"48.8566","lon":"2.3522","display_name":"Paris"}]', 200),
    );
    final vetClient = MockClient((request) async => http.Response('{"elements":[]}', 200));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...FakeRecords().overrides,
          geocodingServiceProvider.overrideWithValue(GeocodingService(client: geocodingClient)),
          vetSearchServiceProvider.overrideWithValue(VetSearchService(client: vetClient)),
        ],
        child: const MaterialApp(home: VetsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '10 Rue de Rivoli, Paris');
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();

    expect(find.text('Aucun vétérinaire trouvé à proximité'), findsOneWidget);
    expect(find.text('Ajouter un vétérinaire à la main'), findsOneWidget);
  });

  testWidgets('renders a map alongside the results list', (tester) async {
    final geocodingClient = MockClient(
      (request) async => http.Response('[{"lat":"48.8566","lon":"2.3522","display_name":"Paris"}]', 200),
    );
    final vetClient = MockClient(
      (request) async => http.Response(
        '{"elements":[{"type":"node","id":1,"lat":48.857,"lon":2.353,"tags":{"name":"Clinique du Parc"}}]}',
        200,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...FakeRecords().overrides,
          geocodingServiceProvider.overrideWithValue(GeocodingService(client: geocodingClient)),
          vetSearchServiceProvider.overrideWithValue(VetSearchService(client: vetClient)),
        ],
        child: const MaterialApp(home: VetsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '10 Rue de Rivoli, Paris');
    await tester.tap(find.byIcon(Icons.search));
    // A single pump, deliberately NOT pumpAndSettle: FlutterMap's TileLayer
    // starts real network image requests for map tiles that never resolve
    // inside flutter_test's controlled Zone, so pumpAndSettle would hang/time
    // out waiting for them. One pump is enough to confirm the widget tree
    // (map + list) is built; it does not need to wait for tile images to load.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Clinique du Parc'), findsOneWidget);
    // OpenStreetMap's license requires it on the map itself.
    expect(find.text('© OpenStreetMap'), findsOneWidget);
  });

  testWidgets('tapping a clinic row moves the map to that clinic', (tester) async {
    final geocodingClient = MockClient(
      (request) async => http.Response('[{"lat":"48.8566","lon":"2.3522","display_name":"Paris"}]', 200),
    );
    final vetClient = MockClient(
      (request) async => http.Response(
        '{"elements":['
        '{"type":"node","id":1,"lat":48.857,"lon":2.353,"tags":{"name":"Clinique du Parc"}},'
        '{"type":"node","id":2,"lat":48.90,"lon":2.40,"tags":{"name":"Clinique Lointaine"}}'
        ']}',
        200,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...FakeRecords().overrides,
          geocodingServiceProvider.overrideWithValue(GeocodingService(client: geocodingClient)),
          vetSearchServiceProvider.overrideWithValue(VetSearchService(client: vetClient)),
        ],
        child: const MaterialApp(home: VetsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '10 Rue de Rivoli, Paris');
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Clinique Lointaine'));
    await tester.pump();

    VetCard card(String name) =>
        tester.widget<VetCard>(find.widgetWithText(VetCard, name));
    expect(card('Clinique Lointaine').selected, isTrue);
    expect(card('Clinique du Parc').selected, isFalse);

    // The map itself isn't asserted on directly (no network tiles in test);
    // this confirms the tap handler runs without throwing, which is what
    // MapController.move would do on a bad/disposed controller.
  });
}
