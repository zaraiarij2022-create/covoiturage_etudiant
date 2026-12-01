import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/demande.dart';
import '../models/trajet.dart';

class DemandeException implements Exception {
  final String message;
  DemandeException(this.message);
}

class DemandeService {
  final _db = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  DocumentReference<Map<String, dynamic>> _trajet(String id) =>
      _db.collection('trajets').doc(id);

  DocumentReference<Map<String, dynamic>> _demande(String trajetId, String pid) =>
      _trajet(trajetId).collection('demandes').doc(pid);

  Stream<Demande?> maDemande(String trajetId) => _demande(trajetId, _uid)
      .snapshots()
      .map((s) => s.exists ? Demande.fromDoc(s) : null);

  Stream<List<Demande>> demandesRecues(String trajetId) => _trajet(trajetId)
      .collection('demandes')
      .orderBy('creeLe')
      .snapshots()
      .map((q) => q.docs.map(Demande.fromDoc).toList());

  Stream<List<Demande>> mesReservations() => _db
      .collectionGroup('demandes')
      .where('passagerId', isEqualTo: _uid)
      .snapshots()
      .map((q) => q.docs.map(Demande.fromDoc).toList());

  Future<void> demander(Trajet t, int places) async {
    if (t.conducteur == _uid) {
      throw DemandeException('Vous ne pouvez pas réserver votre propre trajet.');
    }
    if (places < 1 || places > 2) {
      throw DemandeException('Vous pouvez demander 1 ou 2 places.');
    }
    if (!t.dateHeure.isAfter(DateTime.now())) {
      throw DemandeException('Ce trajet est déjà passé.');
    }
    final ref = _demande(t.id, _uid);
    final existante = await ref.get();
    final statut = existante.data()?['statut'];
    if (statut == 'en_attente' || statut == 'acceptee') {
      throw DemandeException('Vous avez déjà une demande pour ce trajet.');
    }
    final profil = await _db.collection('users').doc(_uid).get();
    await ref.set({
      'trajetId': t.id,
      'passagerId': _uid,
      'passagerNom': profil.data()?['nom'] ?? '',
      'places': places,
      'statut': 'en_attente',
      'telephoneConducteur': null,
      'creeLe': FieldValue.serverTimestamp(),
    });
  }


  Future<void> accepter(String trajetId, String passagerId) {
    return _db.runTransaction((tx) async {
      final tRef = _trajet(trajetId);
      final dRef = _demande(trajetId, passagerId);

      final t = await tx.get(tRef);
      final d = await tx.get(dRef);
      final prive = await tx.get(_db.collection('users_prive').doc(_uid));

      if (!t.exists || !d.exists) {
        throw DemandeException('Demande introuvable.');
      }
      if (t.data()!['conducteur'] != _uid) {
        throw DemandeException('Seul le conducteur peut accepter.');
      }
      if (d.data()!['statut'] != 'en_attente') {
        throw DemandeException('Cette demande a déjà été traitée.');
      }
      final restantes = (t.data()!['placesRestantes'] as num).toInt();
      final places = (d.data()!['places'] as num).toInt();
      if (places > restantes) {
        throw DemandeException(
            'Impossible : il ne reste que $restantes place(s).');
      }
      tx.update(tRef, {'placesRestantes': restantes - places});
      tx.update(dRef, {
        'statut': 'acceptee',
        'telephoneConducteur': prive.data()?['telephone'],
      });
    });
  }

  Future<void> refuser(String trajetId, String passagerId) {
    return _db.runTransaction((tx) async {
      final dRef = _demande(trajetId, passagerId);
      final d = await tx.get(dRef);
      if (!d.exists || d.data()!['statut'] != 'en_attente') {
        throw DemandeException('Cette demande a déjà été traitée.');
      }
      tx.update(dRef, {'statut': 'refusee'});
    });
  }
  
  Future<void> annuler(String trajetId) {
    return _db.runTransaction((tx) async {
      final tRef = _trajet(trajetId);
      final dRef = _demande(trajetId, _uid);
      final t = await tx.get(tRef);
      final d = await tx.get(dRef);
      if (!d.exists) return;
      final statut = d.data()!['statut'];
      if (statut == 'annulee' || statut == 'refusee') return;

      if (statut == 'acceptee') {
        final restantes = (t.data()!['placesRestantes'] as num).toInt();
        final total = (t.data()!['placesTotal'] as num).toInt();
        final places = (d.data()!['places'] as num).toInt();
        tx.update(tRef, {'placesRestantes': min(total, restantes + places)});
      }
      tx.update(dRef, {'statut': 'annulee', 'telephoneConducteur': null});
    });
  }
}