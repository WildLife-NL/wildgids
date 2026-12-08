import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:wildgids/models/confirmed_trail_entrance.dart';
import 'package:wildgids/models/park_walking_route.dart';
import 'package:wildgids/services/park_walking_routes_controller.dart';
import 'package:wildgids/widgets/map/trail_detail_sheet.dart';
import '../models/confirmed_trail_entrance_test.dart' show entranceRecord;
import '../models/park_walking_route_test.dart' show routeFixture;

void main() {
  late ParkWalkingRoutesController controller;
  final route = parseParkWalkingRoutes(routeFixture()).single;
  final approved = parseConfirmedTrailEntrances(
    jsonEncode({
      'entrances': [entranceRecord()],
    }),
  );

  setUp(() {
    controller = ParkWalkingRoutesController(
      entranceLoader: () async => approved,
    );
  });
  tearDown(() => controller.dispose());

  Widget app({
    LatLng? location = const LatLng(52.4, 4.6),
    ParkWalkingRoute? selected,
    Future<bool> Function()? start,
    VoidCallback? close,
    double scale = 1,
  }) => MaterialApp(
    builder:
        (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
    home: Scaffold(
      body: TrailDetailSheet(
        route: selected ?? route,
        controller: controller,
        userLocation: location,
        onClose: close ?? () {},
        onStartWalk: start,
      ),
    ),
  );

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('confirmed entrance information has no Google Maps button', (
    tester,
  ) async {
    await controller.loadEntrances();
    await tester.pumpWidget(app(start: () async => false));
    expect(find.text('Ingang: Ingang koevlak'), findsOneWidget);
    expect(find.byKey(const ValueKey('trail-directions')), findsNothing);
    expect(find.textContaining('Google Maps'), findsNothing);
    final start = find.byKey(const ValueKey('trail-start-walk'));
    await reveal(tester, start);
    expect(start.hitTestable(), findsOneWidget);
  });

  testWidgets(
    'unmatched paths have distance but no directions, even beside an approved pin',
    (tester) async {
      await controller.loadEntrances();
      final unnamed =
          parseParkWalkingRoutes(
            routeFixture(
              properties: {'OBJECTID': 61, 'naam': 'Onbevestigde route'},
            ),
          ).single;
      await tester.pumpWidget(
        app(selected: unnamed, location: approved.single.point),
      );
      expect(find.text('Geen bevestigde ingang beschikbaar.'), findsOneWidget);
      expect(find.byKey(const ValueKey('trail-directions')), findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('trail-user-distance')))
            .data,
        contains('Tot route: circa'),
      );
    },
  );

  testWidgets('missing GPS is honest and a new GPS fix updates distance', (
    tester,
  ) async {
    await tester.pumpWidget(app(location: null));
    expect(
      find.text('Afstand tot route: locatie niet beschikbaar'),
      findsOneWidget,
    );
    await tester.pumpWidget(app(location: const LatLng(51.4416, 5.4697)));
    final far =
        tester
            .widget<Text>(find.byKey(const ValueKey('trail-user-distance')))
            .data;
    await tester.pumpWidget(app(location: const LatLng(52.4, 4.6)));
    final near =
        tester
            .widget<Text>(find.byKey(const ValueKey('trail-user-distance')))
            .data;
    expect(far, isNot(near));
    expect(near, 'Tot route: circa 0 m');
  });

  testWidgets('starting closes only after the shared recorder succeeds', (
    tester,
  ) async {
    var calls = 0;
    var closed = 0;
    await tester.pumpWidget(
      app(start: () async => ++calls > 1, close: () => closed++),
    );
    final button = find.byKey(const ValueKey('trail-start-walk'));
    await reveal(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(closed, 0);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(closed, 1);
  });

  testWidgets(
    'a narrow phone with large text keeps long names and actions scrollable',
    (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await controller.loadEntrances();
      final long =
          parseParkWalkingRoutes(
            routeFixture(
              properties: {
                'naam': 'Een lange wandelroute door de duinen en langs het bos',
              },
            ),
          ).single;
      await tester.pumpWidget(
        app(selected: long, scale: 2, start: () async => false),
      );
      final button = find.byKey(const ValueKey('trail-start-walk'));
      await reveal(tester, button);
      expect(button.hitTestable(), findsOneWidget);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the user can choose between explicitly confirmed entrances', (
    tester,
  ) async {
    controller.dispose();
    final entries = parseConfirmedTrailEntrances(
      jsonEncode({
        'entrances': [
          entranceRecord(),
          {
            ...entranceRecord(id: 'bleek'),
            'latitude': 52.4165882,
            'longitude': 4.615041,
          },
        ],
      }),
    );
    controller = ParkWalkingRoutesController(
      entranceLoader: () async => entries,
    );
    await controller.loadEntrances();
    await tester.pumpWidget(app());
    await reveal(tester, find.byKey(const ValueKey('trail-entrance-choice')));
    await tester.tap(find.byKey(const ValueKey('trail-entrance-choice')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ingang bleek').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .state<FormFieldState<String>>(
            find.byKey(const ValueKey('trail-entrance-choice')),
          )
          .value,
      'bleek',
    );
    expect(find.byKey(const ValueKey('trail-directions')), findsNothing);
  });

  testWidgets('entrance information can be retried after a loading failure', (
    tester,
  ) async {
    controller.dispose();
    var fail = true;
    controller = ParkWalkingRoutesController(
      entranceLoader: () async {
        if (fail) throw StateError('Asset unavailable');
        return approved;
      },
    );
    await controller.loadEntrances();
    await tester.pumpWidget(app());
    expect(find.byKey(const ValueKey('trail-directions')), findsNothing);
    fail = false;
    await tester.tap(find.text('Ingangen opnieuw laden'));
    await tester.pumpAndSettle();
    expect(find.text('Ingang: Ingang koevlak'), findsOneWidget);
  });
}
