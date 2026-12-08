import 'package:flutter_test/flutter_test.dart';
import 'package:wildgids/models/park_walking_route.dart';
import 'package:wildgids/models/ui_models/map_amenity.dart';
import 'package:wildgids/utils/trail_amenities.dart';
import '../models/park_walking_route_test.dart' show routeFixture;

void main() {
  final route =
      parseParkWalkingRoutes(
        routeFixture(
          geometry: {
            'type': 'MultiLineString',
            'coordinates': [
              [
                [4.60, 52.40],
                [4.61, 52.40],
              ],
              [
                [4.70, 52.40],
                [4.71, 52.40],
              ],
            ],
          },
        ),
      ).single;

  MapAmenity amenity(
    String id, {
    AmenityCategory category = AmenityCategory.parking,
    String lab = 'park',
    double lat = 52.401,
    double lon = 4.605,
    bool example = false,
  }) => MapAmenity(
    id: id,
    livingLabId: lab,
    name: id,
    category: category,
    latitude: lat,
    longitude: lon,
    isExample: example,
  );

  test(
    'uses the nearest real trail segment, sorted by distance without GPS',
    () {
      final found = nearbyTrailAmenities(
        route: route,
        livingLabId: 'park',
        amenities: [
          amenity('parking', lat: 52.402),
          amenity('toilet', category: AmenityCategory.toilet),
          amenity('on trail', lat: 52.4, lon: 4.705),
          amenity('too far', lat: 52.405),
          amenity('gap', lat: 52.4, lon: 4.65),
        ],
      );
      expect(found.map((entry) => entry.amenity.id), [
        'on trail',
        'toilet',
        'parking',
      ]);
      expect(found[0].distanceMeters, lessThan(1));
      expect(found[1].distanceMeters, inInclusiveRange(110, 113));
      expect(found[2].distanceMeters, inInclusiveRange(221, 225));
    },
  );

  test('excludes other labs, illustrative points and unrelated categories', () {
    final found = nearbyTrailAmenities(
      route: route,
      livingLabId: 'park',
      amenities: [
        amenity('other park', lab: 'other'),
        amenity('example', example: true),
        amenity('entrance', category: AmenityCategory.entrance),
        amenity('water', category: AmenityCategory.drinkingWater),
      ],
    );
    expect(found, isEmpty);
  });
}
