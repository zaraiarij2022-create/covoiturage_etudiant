import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ProfilService {
  final _db = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  Future<Map<String, dynamic>> lire() async {
    final doc = await _db.collection('users').doc(_uid).get();
    return doc.data() ?? {};
  }

  Future<void> enregistrer({
    required String nom,
    required String marque,
    required String couleur,
  }) {
    return _db.collection('users').doc(_uid).set({
      'nom': nom.trim(),
      'vehicule': {'marque': marque.trim(), 'couleur': couleur.trim()},
    }, SetOptions(merge: true));
  }
}