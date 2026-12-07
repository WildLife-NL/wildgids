import 'package:wildgids/models/animal_waarneming_models/animal_pin.dart';

/// A newly loaded marker is a last-known location, not confirmation that an
/// animal has just arrived nearby. Count records, rather than species names.
({String title, String body}) animalLocationNotification(
  Iterable<AnimalPin> addedPins,
) {
  final pins = {for (final pin in addedPins) pin.id: pin}.values.toList();
  if (pins.isEmpty) {
    throw ArgumentError.value(addedPins, 'addedPins', 'Expected animal pins');
  }
  final species = <String, String>{};
  var hasUnknownSpecies = false;
  for (final pin in pins) {
    final name = pin.speciesName?.trim() ?? '';
    if (name.isEmpty) {
      hasUnknownSpecies = true;
    } else {
      species.putIfAbsent(name.toLowerCase(), () => name);
    }
  }
  final names =
      species.values.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  final shown = names.take(3).toList();
  final label =
      shown.length < 2
          ? shown.join()
          : '${shown.take(shown.length - 1).join(', ')} en ${shown.last}';
  final String description;
  if (names.isEmpty) {
    description =
        pins.length == 1
            ? 'Dit is een laatst bekende dierlocatie.'
            : 'Dit zijn laatst bekende dierlocaties.';
  } else if (pins.length == 1) {
    description = '$label: laatst bekende locatie.';
  } else if (names.length > shown.length || hasUnknownSpecies) {
    description = 'Laatst bekende locaties van o.a. $label.';
  } else {
    description = 'Laatst bekende locaties: $label.';
  }
  return (
    title:
        pins.length == 1
            ? 'Dierlocatie op de kaart'
            : '${pins.length} dierlocaties op de kaart',
    body:
        '$description ${pins.length == 1 ? 'Het dier kan inmiddels verplaatst zijn.' : 'Dieren kunnen verplaatst zijn.'}',
  );
}
