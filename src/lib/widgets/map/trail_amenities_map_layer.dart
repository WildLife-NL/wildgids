import 'package:flutter/material.dart';
import 'package:wildgids/managers/map/amenity_map_controller.dart';
import 'package:wildgids/models/park_walking_route.dart';
import 'package:wildgids/models/ui_models/map_amenity.dart';
import 'package:wildgids/services/park_walking_routes_controller.dart';
import 'package:wildgids/utils/trail_amenities.dart';
import 'package:wildgids/widgets/map/amenity_map_widgets.dart';

/// Selected-route facilities stay individually visible while walking, even if
/// other amenities are clustered or hidden by the general category filters.
class TrailAmenitiesMapLayer extends StatefulWidget {
  const TrailAmenitiesMapLayer({
    super.key,
    required this.amenities,
    required this.routes,
  });

  final AmenityMapController amenities;
  final ParkWalkingRoutesController routes;

  @override
  State<TrailAmenitiesMapLayer> createState() => _TrailAmenitiesMapLayerState();
}

class _TrailAmenitiesMapLayerState extends State<TrailAmenitiesMapLayer> {
  ParkWalkingRoute? _route;
  List<MapAmenity>? _catalogue;
  Set<String> _pinnedIds = const {};

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.amenities, widget.routes]),
    builder: (context, _) {
      final route = widget.routes.enabled ? widget.routes.selected : null;
      if (!identical(route, _route) ||
          !identical(widget.amenities.amenities, _catalogue)) {
        _route = route;
        _catalogue = widget.amenities.amenities;
        _pinnedIds =
            route == null
                ? const {}
                : nearbyTrailAmenities(
                  route: route,
                  amenities: widget.amenities.amenities,
                  livingLabId: ParkWalkingRoutesController.zuidKennemerlandId,
                ).map((entry) => entry.amenity.id).toSet();
      }
      return AmenityMapLayer(
        controller: widget.amenities,
        pinnedAmenityIds: _pinnedIds,
      );
    },
  );
}
