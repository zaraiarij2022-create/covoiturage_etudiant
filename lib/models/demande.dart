import 'package:cloud_firestore/cloud_firestore.dart';

class Demande {
  final String id;
  final String passagerNom;
  final int places;
  final String statut;
  final String? telephoneConducteur;

  const Demande({
    required this.id,
    required this.passagerNom,
    required this.places,
    required this.statut,
    this.telephoneConducteur,
  });

  factory Demande.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return Demande(
      id: doc.id,
      passagerNom: (d['passagerNom'] ?? '') as String,
      places: (d['places'] as num).toInt(),
      statut: d['statut'] as String,
      telephoneConducteur: d['telephoneConducteur'] as String?,
    );
  }
}