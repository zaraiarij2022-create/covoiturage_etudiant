import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:latlong2/latlong.dart';

import '../models/ville.dart';

class TrajetService {
  final _db = FirebaseFirestore.instance;

  Future<void> publier({
    required Ville depart,
    required Ville arrivee,
    required DateTime dateHeure,
    required int places,
    required double prix,
    required LatLng rdv,
  }) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final profil = await _db.collection('users').doc(uid).get();

    await _db.collection('trajets').add({
      'conducteur': uid,
      'conducteurNom': profil.data()?['nom'] ?? '',
      'depart': depart.nom,
      'arrivee': arrivee.nom,
      'dateHeure': Timestamp.fromDate(dateHeure),
      'placesTotal': places,
      'placesRestantes': places,
      'prix': prix,
      'rdv': GeoPoint(rdv.latitude, rdv.longitude),
      'statut': 'ouvert',
    });
  }
}