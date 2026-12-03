import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/ai_resultat.dart';
import '../models/trajet.dart';
import '../models/ville.dart';
import '../services/trajet_service.dart';
import '../services/villes_service.dart';
import 'trajet_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  final AiResultat? initial;
  const SearchScreen({super.key, this.initial});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _service = TrajetService();

  List<Ville> _villes = [];
  Ville? _depart;
  Ville? _arrivee;
  DateTime? _date;
  TimeOfDay? _heureMin;
  TimeOfDay? _heureMax;
  final Set<String> _incertains = {};
  List<Trajet>? _resultats;

  bool _chargementVilles = true;
  bool _recherche = false;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _chargerVilles();
  }

  Future<void> _chargerVilles() async {
    try {
      final v = await VillesService().liste();
      if (!mounted) return;
      setState(() {
        _villes = v;
        _appliquerInitial();
      });
      // Si l'IA a tout compris, on lance la recherche (ce n'est pas une publication).
      if (widget.initial != null &&
          _depart != null &&
          _arrivee != null &&
          _date != null) {
        _rechercher();
      }
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Impossible de charger les villes.');
    } finally {
      if (mounted) setState(() => _chargementVilles = false);
    }
  }

  void _appliquerInitial() {
    final r = widget.initial;
    if (r == null) return;
    Ville? trouve(Ville? v) {
      if (v == null) return null;
      for (final x in _villes) {
        if (x.id == v.id) return x;
      }
      return null;
    }

    _depart = trouve(r.depart);
    _arrivee = trouve(r.arrivee);
    _date = r.date;
    _heureMin = r.heureMin;
    _heureMax = r.heureMax;
    _incertains
      ..clear()
      ..addAll(r.incertains);
  }

  InputDecoration _deco(String label, String champ) {
    final douteux = _incertains.contains(champ);
    return InputDecoration(
      labelText: label,
      helperText: douteux ? 'À vérifier ou compléter' : null,
      helperStyle: const TextStyle(color: Colors.orange),
      enabledBorder: douteux
          ? const UnderlineInputBorder(
          borderSide: BorderSide(color: Colors.orange, width: 2))
          : null,
    );
  }

  String _hh(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _choisirDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (d != null) {
      setState(() {
        _date = d;
        _incertains.remove('date');
      });
    }
  }

  Future<void> _rechercher() async {
    if (_depart == null || _arrivee == null || _date == null) {
      setState(() => _erreur = "Choisissez le départ, l'arrivée et la date.");
      return;
    }
    if (_depart!.id == _arrivee!.id) {
      setState(() => _erreur = "L'arrivée doit différer du départ.");
      return;
    }
    setState(() {
      _recherche = true;
      _erreur = null;
    });
    try {
      var r = await _service.rechercher(
        depart: _depart!,
        arrivee: _arrivee!,
        jour: _date!,
      );
      if (_heureMin != null || _heureMax != null) {
        final min = _heureMin == null ? 0 : _heureMin!.hour * 60 + _heureMin!.minute;
        final max =
        _heureMax == null ? 1439 : _heureMax!.hour * 60 + _heureMax!.minute;
        r = r.where((t) {
          final m = t.dateHeure.hour * 60 + t.dateHeure.minute;
          return m >= min && m <= max;
        }).toList();
      }
      if (mounted) setState(() => _resultats = r);
    } on FirebaseException catch (e) {
      if (mounted) {
        setState(() => _erreur = e.code == 'failed-precondition'
            ? 'Index Firestore manquant (ou en cours de création).'
            : 'Erreur : ${e.code}');
      }
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Erreur lors de la recherche.');
    } finally {
      if (mounted) setState(() => _recherche = false);
    }
  }

  String _prix(double p) =>
      p % 1 == 0 ? p.toStringAsFixed(0) : p.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final orange = const BorderSide(color: Colors.orange, width: 2);
    return Scaffold(
      appBar: AppBar(title: const Text('Chercher un trajet')),
      body: _chargementVilles
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (widget.initial != null)
                  Card(
                    color:
                    Theme.of(context).colorScheme.tertiaryContainer,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        "Critères pré-remplis par l'IA. Vérifiez-les, "
                            'surtout ceux signalés en orange.',
                      ),
                    ),
                  ),
                DropdownButtonFormField<Ville>(
                  initialValue: _depart,
                  decoration: _deco('Ville de départ', 'depart'),
                  items: _villes
                      .map((v) =>
                      DropdownMenuItem(value: v, child: Text(v.nom)))
                      .toList(),
                  onChanged: (v) => setState(() {
                    _depart = v;
                    _incertains.remove('depart');
                  }),
                ),
                DropdownButtonFormField<Ville>(
                  initialValue: _arrivee,
                  decoration: _deco("Ville d'arrivée", 'arrivee'),
                  items: _villes
                      .map((v) =>
                      DropdownMenuItem(value: v, child: Text(v.nom)))
                      .toList(),
                  onChanged: (v) => setState(() {
                    _arrivee = v;
                    _incertains.remove('arrivee');
                  }),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: _incertains.contains('date') ? orange : null,
                    ),
                    icon: const Icon(Icons.calendar_today),
                    label: Text(_date == null
                        ? 'Date'
                        : DateFormat('EEE d MMM y', 'fr').format(_date!)),
                    onPressed: _choisirDate,
                  ),
                ),
                if (_heureMin != null || _heureMax != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Chip(
                      label: Text(
                        'Heure : ${_heureMin == null ? '00:00' : _hh(_heureMin!)}'
                            ' – ${_heureMax == null ? '23:59' : _hh(_heureMax!)}',
                      ),
                      onDeleted: () {
                        setState(() {
                          _heureMin = null;
                          _heureMax = null;
                        });
                        if (_resultats != null) _rechercher();
                      },
                    ),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.search),
                    label: const Text('Rechercher'),
                    onPressed: _recherche ? null : _rechercher,
                  ),
                ),
                if (_erreur != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_erreur!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _contenuResultats()),
        ],
      ),
    );
  }

  Widget _contenuResultats() {
    if (_recherche) return const Center(child: CircularProgressIndicator());
    if (_resultats == null) {
      return const Center(child: Text('Lancez une recherche.'));
    }
    if (_resultats!.isEmpty) {
      return const Center(child: Text('Aucun trajet trouvé.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _resultats!.length,
      itemBuilder: (context, i) {
        final t = _resultats![i];
        final complet = t.placesRestantes <= 0;
        return Card(
          child: ListTile(
            leading: Text(
              DateFormat('HH:mm').format(t.dateHeure),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            title: Text('${t.depart} → ${t.arrivee}'),
            subtitle: Text(
              '${t.conducteurNom}\n'
                  '${complet ? 'Complet' : '${t.placesRestantes} place(s) restante(s)'}',
            ),
            isThreeLine: true,
            trailing: Text('${_prix(t.prix)} DT',
                style: Theme.of(context).textTheme.titleMedium),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TrajetDetailScreen(trajetId: t.id),
              ),
            ),
          ),
        );
      },
    );
  }
}