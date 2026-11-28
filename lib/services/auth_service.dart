import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> register({
    required String nom,
    required String telephone,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = cred.user!.uid;

    // Profil public (visible par les autres utilisateurs)
    await _db.collection('users').doc(uid).set({
      'nom': nom.trim(),
      'photoUrl': null,
      'vehicule': null,
      'noteMoyenne': 0,
      'nbAvis': 0,
    });

    // Données privées : le téléphone n'est lisible que par son propriétaire
    await _db.collection('users_prive').doc(uid).set({
      'telephone': telephone.trim(),
    });
  }

  Future<void> signOut() => _auth.signOut();
}