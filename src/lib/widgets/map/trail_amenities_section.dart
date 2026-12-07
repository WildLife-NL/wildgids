import 'package:flutter/material.dart';
import 'package:wildgids/managers/map/amenity_map_controller.dart';
import 'package:wildgids/models/park_walking_route.dart';
import 'package:wildgids/models/ui_models/map_amenity.dart';
import 'package:wildgids/services/park_walking_routes_controller.dart';
import 'package:wildgids/utils/trail_amenities.dart';
import 'package:wildgids/widgets/guide/guide_style.dart';
import 'package:wildgids/widgets/map/amenity_map_widgets.dart';

/// Reuses the map catalogue, independently of the user's map-category filters.
/// A compact, icon-only indication. Individual facilities remain on the map.
class TrailAmenitiesSection extends StatefulWidget {
  const TrailAmenitiesSection({
    super.key,
    required this.route,
    required this.controller,
  });

  final ParkWalkingRoute route;
  final AmenityMapController controller;

  @override
  State<TrailAmenitiesSection> createState() => _TrailAmenitiesSectionState();
}

class _TrailAmenitiesSectionState extends State<TrailAmenitiesSection> {
  ParkWalkingRoute? _route;
  List<MapAmenity>? _catalogue;
  List<NearbyTrailAmenity> _nearby = const [];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      if (!identical(_route, widget.route) ||
          !identical(_catalogue, controller.amenities)) {
        _route = widget.route;
        _catalogue = controller.amenities;
        _nearby = nearbyTrailAmenities(
          route: widget.route,
          amenities: controller.amenities,
          livingLabId: ParkWalkingRoutesController.zuidKennemerlandId,
        );
      }
      if (controller.isLoading) {
        return const SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            semanticsLabel: 'Parkeerplaatsen en toiletten laden',
          ),
        );
      }
      if (controller.error != null) {
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: IconButton(
            tooltip: 'Voorzieningen opnieuw laden',
            onPressed: controller.load,
            color: GuideStyle.muted,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.refresh),
          ),
        );
      }
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final category in [
            AmenityCategory.parking,
            AmenityCategory.toilet,
          ])
            if (_nearby.any((entry) => entry.amenity.category == category))
              Tooltip(
                message: '${category.label} binnen 500 m van de route',
                excludeFromSemantics: true,
                child: Semantics(
                  image: true,
                  label: '${category.label} binnen 500 m van de route',
                  child: ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: 48,
                      child: Center(
                        child: Icon(
                          amenityIcon(category),
                          color: amenityColor(category),
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
        ],
      );
    },
  );
}
