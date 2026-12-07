import 'package:flutter_test/flutter_test.dart';
import 'package:wildgids/models/animal_waarneming_models/animal_pin.dart';
import 'package:wildgids/utils/animal_location_notification.dart';

void main() {
  AnimalPin pin(String id, String? species) => AnimalPin(
    id: id,
    lat: 52.4,
    lon: 4.6,
    seenAt: DateTime.utc(2026, 11, 1),
    speciesName: species,
  );

  test(
    'six records of one species are locations, not six species or live arrivals',
    () {
      final message = animalLocationNotification([
        for (var i = 0; i < 6; i++) pin('$i', 'Wisent'),
      ]);
      expect(message.title, '6 dierlocaties op de kaart');
      expect(
        message.body,
        'Laatst bekende locaties: Wisent. Dieren kunnen verplaatst zijn.',
      );
    },
  );

  test(
    'one older record remains explicitly last-known, with singular grammar',
    () {
      final message = animalLocationNotification([pin('a', ' Wisent ')]);
      expect(message.title, 'Dierlocatie op de kaart');
      expect(
        message.body,
        'Wisent: laatst bekende locatie. Het dier kan inmiddels verplaatst zijn.',
      );
    },
  );

  test(
    'counts unique IDs and lists distinct species rather than one arbitrary sample',
    () {
      final message = animalLocationNotification([
        pin('a', 'Wisent'),
        pin('b', 'Bever'),
        pin('c', 'wisent'),
        pin('a', 'Wisent'),
      ]);
      expect(message.title, '3 dierlocaties op de kaart');
      expect(
        message.body,
        'Laatst bekende locaties: Bever en Wisent. Dieren kunnen verplaatst zijn.',
      );
    },
  );

  test(
    'bounds species examples and does not invent a species for missing names',
    () {
      final message = animalLocationNotification([
        pin('a', 'Wisent'),
        pin('b', 'Bever'),
        pin('c', 'Eekhoorn'),
        pin('d', 'Vos'),
        pin('e', null),
      ]);
      expect(message.title, '5 dierlocaties op de kaart');
      expect(
        message.body,
        'Laatst bekende locaties van o.a. Bever, Eekhoorn en Vos. Dieren kunnen verplaatst zijn.',
      );
      expect(
        animalLocationNotification([pin('x', ' ')]).body,
        'Dit is een laatst bekende dierlocatie. Het dier kan inmiddels verplaatst zijn.',
      );
      expect(() => animalLocationNotification([]), throwsArgumentError);
    },
  );
}
