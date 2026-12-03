import 'dart:async';
import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:intl/intl.dart';

import '../models/ai_resultat.dart';
import '../models/ville.dart';

class AiException implements Exception {
  final String message;
  AiException(this.message);
}

class AiService {
  // Modèles essayés dans l'ordre : si l'un est surchargé ou trop lent,
  // on passe automatiquement au suivant.
  static const List<String> _modeles = [
    'gemini-3.8-flash',
    'gemini-3.6-flash',
    'gemini-3.5-flash-lite',
  ];

  static final Schema _schema = Schema.object(
    properties: {
      'intention': Schema.enumString(enumValues: ['publier', 'rechercher']),
      'depart': Schema.string(),
      'arrivee': Schema.string(),
      'date': Schema.string(),
      'heure': Schema.string(),
      'heure_min': Schema.string(),
      'heure_max': Schema.string(),
      'places': Schema.integer(),
      'prix_par_place': Schema.number(),
      'champs_incertains': Schema.array(items: Schema.string()),
    },
    optionalProperties: [
      'depart',
      'arrivee',
      'date',
      'heure',
      'heure_min',
      'heure_max',
      'places',
      'prix_par_place',
    ],
  );

  GenerativeModel _creer(String nomModele) {
    return FirebaseAI.googleAI().generativeModel(
      model: nomModele,
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        responseSchema: _schema,
        temperature: 0,
      ),
    );
  }

  String _prompt(String phrase, List<Ville> villes, DateTime now) {
    final jour = DateFormat('yyyy-MM-dd EEEE', 'fr').format(now);
    final liste = villes.map((v) => v.nom).join(', ');
    return '''
Tu extrais les informations d'une phrase de covoiturage entre villes tunisiennes.
La phrase peut être en français, en arabe ou en dialecte tunisien.
Date du jour : $jour.
Villes autorisées : $liste.

Règles :
- "intention" vaut "publier" si la personne propose un trajet (je pars, j'ai des places...), "rechercher" si elle cherche un trajet.
- "depart" et "arrivee" : EXACTEMENT un nom de la liste des villes autorisées. Sinon, omets le champ.
- "date" : format YYYY-MM-DD, calculée à partir de la date du jour (le prochain jour correspondant pour "vendredi", "demain"...).
- "heure" : format HH:mm en 24 h (pour publier).
- Pour une recherche avec une heure vague : "heure_min" et "heure_max" (matin 06:00-12:00, après-midi 12:00-18:00, soir 18:00-23:59).
- "places" : entier. "prix_par_place" : nombre en dinars.
- Si une information est absente ou douteuse, omets le champ et ajoute son nom dans "champs_incertains".
- N'invente jamais rien.

Phrase de l'utilisateur :
"""$phrase"""
''';
  }

  Future<AiResultat> analyser(String phrase, List<Ville> villes) async {
    final texte = phrase.trim();
    if (texte.length < 5) {
      throw AiException('Écrivez une phrase un peu plus complète.');
    }
    if (texte.length > 300) {
      throw AiException('Phrase trop longue (300 caractères maximum).');
    }

    final maintenant = DateTime.now();
    final prompt = _prompt(texte, villes, maintenant);

    String? brut;
    final rapport = <String>[];
    for (final nomModele in _modeles) {
      try {
        final reponse = await _creer(nomModele)
            .generateContent([Content.text(prompt)])
            .timeout(const Duration(seconds: 15));
        brut = reponse.text ?? '';
        break; // succès : on arrête
      } on TimeoutException {
        rapport.add('$nomModele : timeout');
        debugPrint('Erreur IA ($nomModele): timeout');
      } catch (e) {
        final d = e.toString().replaceAll('\n', ' ');
        rapport.add('$nomModele : ${d.length > 120 ? d.substring(0, 120) : d}');
        debugPrint('Erreur IA ($nomModele): $e');
      }
    }

    if (brut == null) {
      throw AiException("Service d'IA indisponible.\n${rapport.join('\n')}");
    }

    Map<String, dynamic> json;
    try {
      json = jsonDecode(brut) as Map<String, dynamic>;
    } catch (_) {
      throw AiException(
          "Réponse de l'IA illisible. Reformulez ou remplissez le formulaire à la main.");
    }

    final intention = json['intention'];
    if (intention != 'publier' && intention != 'rechercher') {
      throw AiException(
          "Je n'ai pas compris si vous proposez ou cherchez un trajet. Reformulez.");
    }
    final publier = intention == 'publier';
    final aujourdhui =
    DateTime(maintenant.year, maintenant.month, maintenant.day);

    final incertains = <String>{};
    final bruts = json['champs_incertains'];
    if (bruts is List) {
      for (final e in bruts) {
        final nom = e.toString();
        incertains.add(nom == 'prix_par_place' ? 'prix' : nom);
      }
    }

    final depart = _ville(json['depart'], villes);
    Ville? arrivee = _ville(json['arrivee'], villes);
    if (depart != null && arrivee != null && depart.id == arrivee.id) {
      arrivee = null;
    }

    DateTime? date = _date(json['date']);
    if (date != null && date.isBefore(aujourdhui)) date = null;

    TimeOfDay? heure = _heure(json['heure']);
    if (publier && date != null && heure != null) {
      final dh =
      DateTime(date.year, date.month, date.day, heure.hour, heure.minute);
      if (!dh.isAfter(maintenant)) heure = null;
    }

    int? places;
    final p = json['places'];
    if (p is num && p == p.toInt()) places = p.toInt();
    if (places != null && (places < 1 || places > 4)) places = null;

    double? prix;
    final pr = json['prix_par_place'];
    if (pr is num) prix = pr.toDouble();
    if (prix != null && (prix <= 0 || prix > 1000)) prix = null;

    TimeOfDay? hMin;
    TimeOfDay? hMax;
    if (!publier) {
      hMin = _heure(json['heure_min']);
      hMax = _heure(json['heure_max']);
      if (hMin == null && hMax == null && heure != null) {
        hMin = _decale(heure, -60);
        hMax = _decale(heure, 60);
      }
      if (hMin != null && hMax != null && _min(hMin) > _min(hMax)) {
        hMin = null;
        hMax = null;
      }
    }

    void exiger(String champ, bool present) {
      if (!present) incertains.add(champ);
    }

    exiger('depart', depart != null);
    exiger('arrivee', arrivee != null);
    exiger('date', date != null);
    if (publier) {
      exiger('heure', heure != null);
      exiger('places', places != null);
      exiger('prix', prix != null);
    }

    return AiResultat(
      publier: publier,
      depart: depart,
      arrivee: arrivee,
      date: date,
      heure: heure,
      heureMin: hMin,
      heureMax: hMax,
      places: places,
      prix: prix,
      incertains: incertains,
    );
  }

  Ville? _ville(dynamic v, List<Ville> villes) {
    if (v is! String) return null;
    final n = v.trim().toLowerCase();
    for (final x in villes) {
      if (x.nom.trim().toLowerCase() == n) return x;
    }
    return null;
  }

  DateTime? _date(dynamic v) {
    if (v is! String) return null;
    final d = DateTime.tryParse(v.trim());
    if (d == null) return null;
    return DateTime(d.year, d.month, d.day);
  }

  TimeOfDay? _heure(dynamic v) {
    if (v is! String) return null;
    final m = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(v.trim());
    if (m == null) return null;
    return TimeOfDay(
        hour: int.parse(m.group(1)!), minute: int.parse(m.group(2)!));
  }

  int _min(TimeOfDay t) => t.hour * 60 + t.minute;

  TimeOfDay _decale(TimeOfDay t, int minutes) {
    final total = (_min(t) + minutes).clamp(0, 1439).toInt();
    return TimeOfDay(hour: total ~/ 60, minute: total % 60);
  }
}