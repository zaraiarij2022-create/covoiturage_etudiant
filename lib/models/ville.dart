import 'package:cloud_firestore/cloud_firestore.dart';

class Ville {
  final String id;
  final String nom;
  final double lat;
  final double lng;

  const Ville({
    required this.id,
    required this.nom,
    required this.lat,
    required this.lng,
  });

  factory Ville.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return Ville(
      id: doc.id,
      nom: d['nom'] as String,
      lat: (d['lat'] as num).toDouble(),
      lng: (d['lng'] as num).toDouble(),
    );
  }
}