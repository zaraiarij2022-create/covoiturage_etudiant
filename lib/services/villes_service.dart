import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/ville.dart';

class VillesService {
  final _col = FirebaseFirestore.instance.collection('villes');

  static const _data = [
    ('Gafsa', 34.425, 8.784),
    ('Sfax', 34.740, 10.760),
    ('Tunis', 36.806, 10.181),
    ('Sousse', 35.825, 10.636),
    ('Monastir', 35.778, 10.826),
    ('Mahdia', 35.504, 11.062),
    ('Kairouan', 35.678, 10.096),
    ('Gabès', 33.881, 10.098),
    ('Médenine', 33.355, 10.505),
    ('Tozeur', 33.919, 8.134),
    ('Kébili', 33.705, 8.969),
    ('Kasserine', 35.167, 8.836),
    ('Sidi Bouzid', 35.038, 9.485),
    ('Bizerte', 37.274, 9.874),
    ('Nabeul', 36.451, 10.735),
    ('Béja', 36.726, 9.182),
    ('Jendouba', 36.501, 8.780),
    ('Le Kef', 36.168, 8.705),
    ('Siliana', 36.085, 9.370),
    ('Zaghouan', 36.403, 10.143),
    ('Tataouine', 32.929, 10.451),
    ('Ben Arous', 36.753, 10.219),
    ('Ariana', 36.866, 10.164),
    ('Manouba', 36.809, 10.096),
  ];

  Future<void> initialiserSiVide() async {
    final snap = await _col.limit(1).get();
    if (snap.docs.isNotEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final v in _data) {
      batch.set(_col.doc(), {'nom': v.$1, 'lat': v.$2, 'lng': v.$3});
    }
    await batch.commit();
  }

  Future<List<Ville>> liste() async {
    final snap = await _col.orderBy('nom').get();
    return snap.docs.map(Ville.fromDoc).toList();
  }
}