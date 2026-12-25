import 'package:flutter/material.dart';

import '../l10n/strings.dart';

/// Vehicle kinds. The names are stored in Firestore and checked by
/// firestore.rules (vehicleTypes) - keep both in step.
enum VehicleType {
  bus(Icons.directions_bus, 'Bus', 'बस', 'بس', 40),
  minibus(Icons.airport_shuttle, 'Minibus', 'मिनी बस', 'منی بس', 20),
  jeep(
    Icons.directions_car,
    'Shared jeep (Sumo, Bolero, trekker)',
    'शेयर जीप (सूमो, बोलेरो, ट्रेकर)',
    'شیئر جیپ (سومو، بولیرو، ٹریکر)',
    10,
  ),
  van(
    Icons.airport_shuttle,
    'Van (Magic, Winger, Eeco)',
    'वैन (मैजिक, विंगर, ईको)',
    'وین (میجک، ونگر، ایکو)',
    8,
  ),
  taxi(Icons.local_taxi, 'Shared taxi', 'शेयर टैक्सी', 'شیئر ٹیکسی', 4),
  auto(Icons.electric_rickshaw, 'Shared auto', 'शेयर ऑटो', 'شیئر آٹو', 3),
  tempo(
    Icons.electric_rickshaw,
    'Tempo, Vikram',
    'टेम्पो, विक्रम',
    'ٹیمپو، وکرم',
    8,
  ),
  erickshaw(
    Icons.electric_rickshaw,
    'E-rickshaw, toto',
    'ई-रिक्शा, टोटो',
    'ای رکشا، ٹوٹو',
    4,
  ),
  train(Icons.train, 'Train', 'ट्रेन', 'ٹرین', 80),
  ferry(Icons.directions_boat, 'Ferry, boat', 'फ़ेरी, नाव', 'فیری، کشتی', 30),
  other(Icons.commute, 'Something else', 'कुछ और', 'کچھ اور', 6);

  const VehicleType(this.icon, this.en, this.hi, this.ur, this.defaultSeats);

  final IconData icon;
  final String en, hi, ur;
  final int defaultSeats;

  String get value => name;
  String label(S s) => switch (s.lang) {
    AppLang.en => en,
    AppLang.hi => hi,
    AppLang.ur => ur,
  };

  static VehicleType fromValue(String? value) =>
      VehicleType.values.asNameMap()[value] ?? VehicleType.other;
}
