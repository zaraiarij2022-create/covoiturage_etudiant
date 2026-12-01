import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:latlong2/latlong.dart';

import '../models/trajet.dart';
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


  Future<List<Trajet>> rechercher({
    required Ville depart,
    required Ville arrivee,
    required DateTime jour,
  }) async {
    final debutJour = DateTime(jour.year, jour.month, jour.day);
    final finJour = debutJour.add(const Duration(days: 1));
    final maintenant = DateTime.now();

    final debut = maintenant.isAfter(debutJour) ? maintenant : debutJour;

    final snap = await _db
        .collection('trajets')
        .where('depart', isEqualTo: depart.nom)
        .where('arrivee', isEqualTo: arrivee.nom)
        .where('dateHeure', isGreaterThanOrEqualTo: Timestamp.fromDate(debut))
        .where('dateHeure', isLessThan: Timestamp.fromDate(finJour))
        .orderBy('dateHeure')
        .get();

    return snap.docs
        .map(Trajet.fromDoc)
        .where((t) => t.statut == 'ouvert')
        .toList();
  }

  Stream<List<Trajet>> mesTrajets() {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return _db
        .collection('trajets')
        .where('conducteur', isEqualTo: uid)
        .snapshots()
        .map((q) {
      final liste = q.docs.map(Trajet.fromDoc).toList();
      liste.sort((a, b) => b.dateHeure.compareTo(a.dateHeure));
      return liste;
    });
  }
}