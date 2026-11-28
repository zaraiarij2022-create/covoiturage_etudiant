import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

class Trajet {
  final String id;
  final String conducteur;
  final String conducteurNom;
  final String depart;
  final String arrivee;
  final DateTime dateHeure;
  final int placesTotal;
  final int placesRestantes;
  final double prix;
  final LatLng rdv;
  final String statut;

  const Trajet({
    required this.id,
    required this.conducteur,
    required this.conducteurNom,
    required this.depart,
    required this.arrivee,
    required this.dateHeure,
    required this.placesTotal,
    required this.placesRestantes,
    required this.prix,
    required this.rdv,
    required this.statut,
  });

  factory Trajet.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    final gp = d['rdv'] as GeoPoint;
    return Trajet(
      id: doc.id,
      conducteur: d['conducteur'] as String,
      conducteurNom: (d['conducteurNom'] ?? '') as String,
      depart: d['depart'] as String,
      arrivee: d['arrivee'] as String,
      dateHeure: (d['dateHeure'] as Timestamp).toDate(),
      placesTotal: (d['placesTotal'] as num).toInt(),
      placesRestantes: (d['placesRestantes'] as num).toInt(),
      prix: (d['prix'] as num).toDouble(),
      rdv: LatLng(gp.latitude, gp.longitude),
      statut: (d['statut'] ?? 'ouvert') as String,
    );
  }
}