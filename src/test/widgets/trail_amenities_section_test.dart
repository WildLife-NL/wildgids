import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:latlong2/latlong.dart';
import 'package:wildgids/managers/map/amenity_map_controller.dart';
import 'package:wildgids/models/park_walking_route.dart';
import 'package:wildgids/models/walk_recording.dart';
import 'package:wildgids/services/park_walking_routes_controller.dart';
import 'package:wildgids/widgets/map/trail_amenities_section.dart';
import 'package:wildgids/widgets/map/trail_detail_sheet.dart';
import 'package:wildgids/widgets/map/trail_amenities_map_layer.dart';
import 'package:wildgids/widgets/map/walk_map_widgets.dart';
import '../models/park_walking_route_test.dart' show routeFixture;

const _facilities = '''[
 {"type":"parking","name":"Parkeren bij Duinpad","latitude":52.401,"longitude":4.6005},
 {"type":"toilet","name":"Toilet bij Duinpad","latitude":52.402,"longitude":4.6005},
 {"type":"parking","name":"Verre parkeerplaats","latitude":52.48,"longitude":4.6005}
]''';

class _Bundle extends CachingAssetBundle {
  String source = _facilities;
  bool fail = false;
  Completer<String>? pending;

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    if (fail) throw StateError('Unavailable asset');
    if (key.endsWith('kempenbroek.json')) return '[]';
    return pending?.future ?? source;
  }

  @override
  Future<ByteData> load(String key) => throw UnimplementedError();
}

void main() {
  late _Bundle bundle;
  late AmenityMapController amenities;
  late ParkWalkingRoutesController routes;
  final route = parseParkWalkingRoutes(routeFixture()).single;

  setUp(() {
    bundle = _Bundle();
    amenities = AmenityMapController(bundle: bundle);
    routes = ParkWalkingRoutesController(entranceLoader: () async => []);
  });
  tearDown(() {
    amenities.dispose();
    routes.dispose();
  });

  Widget app({double scale = 1, bool dark = false}) => MaterialApp(
    theme: dark ? ThemeData.dark() : ThemeData.light(),
    builder:
        (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: child!,
        ),
    home: Scaffold(
      body: TrailDetailSheet(
        route: route,
        controller: routes,
        amenitiesController: amenities,
        userLocation: null,
        onClose: () {},
        onStartWalk: () async => false,
      ),
    ),
  );

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'only facility icons are shown without GPS or enabled map filters',
    (tester) async {
      await amenities.load();
      amenities.setAllCategories(false);
      await tester.pumpWidget(app());
      final section = find.byType(TrailAmenitiesSection);
      expect(
        find.descendant(of: section, matching: find.byType(Text)),
        findsNothing,
      );
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.byIcon(Icons.local_parking), findsOneWidget);
      expect(find.byIcon(Icons.wc), findsOneWidget);
      expect(
        find.bySemanticsLabel('Parkeren binnen 500 m van de route'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Toiletten binnen 500 m van de route'),
        findsOneWidget,
      );
      expect(find.text('Parkeren bij Duinpad'), findsNothing);
      expect(find.byKey(const ValueKey('trail-directions')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('an empty catalogue shows no unsupported facility icons', (
    tester,
  ) async {
    bundle.source = '[]';
    await amenities.load();
    await tester.pumpWidget(app());
    expect(find.byIcon(Icons.local_parking), findsNothing);
    expect(find.byIcon(Icons.wc), findsNothing);
    expect(
      find.descendant(
        of: find.byType(TrailAmenitiesSection),
        matching: find.byType(Text),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed data load has a labelled retry icon', (tester) async {
    bundle.fail = true;
    await amenities.load();
    await tester.pumpWidget(app());
    final retry = find.byTooltip('Voorzieningen opnieuw laden');
    await reveal(tester, retry);
    bundle.fail = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.local_parking), findsOneWidget);
    expect(find.byIcon(Icons.wc), findsOneWidget);
    expect(retry, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'route facilities remain individual pins beside the recorded walk at different zoom levels',
    (tester) async {
      await amenities.load();
      routes.showRoute(route);
      amenities.setAllCategories(false);
      final camera = MapController();
      addTearDown(camera.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlutterMap(
              mapController: camera,
              options: const MapOptions(
                initialCenter: LatLng(52.4, 4.6),
                initialZoom: 12,
              ),
              children: [
                TrailAmenitiesMapLayer(amenities: amenities, routes: routes),
                WalkMapLayer(
                  walk: WalkRecording(
                    id: 'walk',
                    startedAt: DateTime(2026, 12, 7),
                    points: [
                      WalkPoint(52.4, 4.6, DateTime(2026, 12, 7)),
                      WalkPoint(52.4, 4.601, DateTime(2026, 12, 7, 0, 1)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final pinned = find.byKey(const ValueKey('trail-facility-pins'));
      List<Marker> pins() => tester.widget<MarkerLayer>(pinned).markers;
      expect(pins(), hasLength(2));
      expect(pins().map((pin) => pin.point).toSet(), {
        const LatLng(52.401, 4.6005),
        const LatLng(52.402, 4.6005),
      });
      expect(
        pins().every((pin) => pin.width >= 48 && pin.height >= 48),
        isTrue,
      );
      expect(find.byType(MarkerClusterLayerWidget), findsNothing);
      camera.move(const LatLng(52.402, 4.601), 15);
      await tester.pumpAndSettle();
      expect(pins(), hasLength(2));
      amenities.setAllCategories(true);
      await tester.pumpAndSettle();
      // The remaining map facilities keep their normal clustering, without
      // duplicating the two facilities pinned for this route.
      final clustered = tester.widget<MarkerClusterLayerWidget>(
        find.byType(MarkerClusterLayerWidget),
      );
      expect(clustered.options.markers, hasLength(1));
      expect(pins(), hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'clearing the route restores ordinary filters without changing their settings',
    (tester) async {
      await amenities.load();
      amenities.setAllCategories(false);
      routes.showRoute(route);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlutterMap(
              options: const MapOptions(
                initialCenter: LatLng(52.4, 4.6),
                initialZoom: 12,
              ),
              children: [
                TrailAmenitiesMapLayer(amenities: amenities, routes: routes),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('trail-facility-pins')), findsOneWidget);
      routes.showRoute(null);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('trail-facility-pins')), findsNothing);
      expect(find.byType(MarkerClusterLayerWidget), findsNothing);
      expect(amenities.enabledCategories, isEmpty);
      routes.showRoute(route);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('trail-facility-pins')), findsOneWidget);
      routes.setEnabled(false);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('trail-facility-pins')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'leaving during a load is safe and fresh data updates the icons',
    (tester) async {
      bundle.pending = Completer<String>();
      final loading = amenities.load();
      await tester.pumpWidget(app());
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byIcon(Icons.wc), findsNothing);
      await tester.pumpWidget(const SizedBox());
      bundle.pending!.complete(_facilities);
      await loading;
      await tester.pumpWidget(app());
      expect(find.byIcon(Icons.local_parking), findsOneWidget);
      expect(find.byIcon(Icons.wc), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final scenario in [
    (const Size(375, 812), 2.0, false),
    (const Size(812, 375), 1.0, false),
    (const Size(430, 932), 2.0, true),
    (const Size(1024, 768), 1.0, false),
  ]) {
    testWidgets(
      'facilities and walking actions fit ${scenario.$1}, text ${scenario.$2}, dark ${scenario.$3}',
      (tester) async {
        tester.view.physicalSize = scenario.$1;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await amenities.load();
        await tester.pumpWidget(app(scale: scenario.$2, dark: scenario.$3));
        await reveal(tester, find.byType(TrailAmenitiesSection));
        expect(find.byIcon(Icons.wc), findsOneWidget);
        final start = find.byKey(const ValueKey('trail-start-walk'));
        await reveal(tester, start);
        expect(start.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
