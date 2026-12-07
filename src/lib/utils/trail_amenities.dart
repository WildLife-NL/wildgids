import 'package:latlong2/latlong.dart';
import 'package:wildgids/models/park_walking_route.dart';
import 'package:wildgids/models/ui_models/map_amenity.dart';
import 'package:wildgids/utils/trail_geometry.dart';

const trailAmenityRadiusMeters = 500.0;

class NearbyTrailAmenity {
  const NearbyTrailAmenity(this.amenity, this.distanceMeters);

  final MapAmenity amenity;
  final double distanceMeters;
}

/// Geographic proximity to the original trail lines, not a confirmed route
/// association, accessible path or entrance. Does not require the user's GPS.
List<NearbyTrailAmenity> nearbyTrailAmenities({
  required ParkWalkingRoute route,
  required Iterable<MapAmenity> amenities,
  required String livingLabId,
}) {
  final nearby = <NearbyTrailAmenity>[];
  for (final amenity in amenities) {
    if (amenity.livingLabId != livingLabId ||
        amenity.isExample ||
        (amenity.category != AmenityCategory.parking &&
            amenity.category != AmenityCategory.toilet)) {
      continue;
    }
    final meters = distanceToTrailMeters(
      LatLng(amenity.latitude, amenity.longitude),
      route,
    );
    if (meters <= trailAmenityRadiusMeters) {
      nearby.add(NearbyTrailAmenity(amenity, meters));
    }
  }
  nearby.sort((a, b) {
    final distance = a.distanceMeters.compareTo(b.distanceMeters);
    return distance != 0 ? distance : a.amenity.id.compareTo(b.amenity.id);
  });
  return List.unmodifiable(nearby);
}
