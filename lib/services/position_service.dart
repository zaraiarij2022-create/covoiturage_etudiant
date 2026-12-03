import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class PositionException implements Exception {
  final String message;
  PositionException(this.message);
}


class PositionService {
  PositionService._();
  static final PositionService instance = PositionService._();

  final _db = FirebaseFirestore.instance;
  StreamSubscription<Position>? _sub;


  final ValueNotifier<String?> trajetActif = ValueNotifier<String?>(null);

  Future<void> demarrer(String trajetId) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw PositionException('Activez la localisation (GPS) du téléphone.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      throw PositionException('Permission de localisation refusée.');
    }

    await arreter();

    final uid = FirebaseAuth.instance.currentUser!.uid;
    final ref = _db.collection('positions').doc(trajetId);

    Future<void> ecrire(Position p) => ref.set({
      'conducteur': uid,
      'lat': p.latitude,
      'lng': p.longitude,
      'majLe': FieldValue.serverTimestamp(),
      'actif': true,
    });

    await ecrire(await Geolocator.getCurrentPosition());

    _sub = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 5),
      ),
    ).listen((p) => ecrire(p).catchError((_) {}));

    trajetActif.value = trajetId;
  }

  Future<void> arreter() async {
    await _sub?.cancel();
    _sub = null;
    final id = trajetActif.value;
    trajetActif.value = null;
    if (id != null) {
      await _db.collection('positions').doc(id).set(
        {'actif': false, 'majLe': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    }
  }
}