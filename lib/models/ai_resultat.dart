import 'package:flutter/material.dart' show TimeOfDay;

import 'ville.dart';

class AiResultat {
  final bool publier;
  final Ville? depart;
  final Ville? arrivee;
  final DateTime? date;
  final TimeOfDay? heure;
  final TimeOfDay? heureMin;
  final TimeOfDay? heureMax;
  final int? places;
  final double? prix;

  final Set<String> incertains;

  const AiResultat({
    required this.publier,
    this.depart,
    this.arrivee,
    this.date,
    this.heure,
    this.heureMin,
    this.heureMax,
    this.places,
    this.prix,
    this.incertains = const {},
  });
}