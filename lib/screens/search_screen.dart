import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/trajet.dart';
import '../models/ville.dart';
import '../services/trajet_service.dart';
import '../services/villes_service.dart';
import 'trajet_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _service = TrajetService();

  List<Ville> _villes = [];
  Ville? _depart;
  Ville? _arrivee;
  DateTime? _date;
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
      if (mounted) setState(() => _villes = v);
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Impossible de charger les villes.');
    } finally {
      if (mounted) setState(() => _chargementVilles = false);
    }
  }

  Future<void> _choisirDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _rechercher() async {
    if (_depart == null || _arrivee == null || _date == null) {
      setState(() => _erreur = 'Choisissez le départ, l\'arrivée et la date.');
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
      final r = await _service.rechercher(
        depart: _depart!,
        arrivee: _arrivee!,
        jour: _date!,
      );
      if (mounted) setState(() => _resultats = r);
    } on FirebaseException catch (e) {
      if (mounted) {
        setState(() => _erreur = e.code == 'failed-precondition'
            ? "Index Firestore manquant (ou en cours de création)."
            : 'Erreur : ${e.code}');
      }
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Erreur lors de la recherche.');
    } finally {
      if (mounted) setState(() => _recherche = false);
    }
  }

  String _prix(double p) => p % 1 == 0 ? p.toStringAsFixed(0) : p.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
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
                DropdownButtonFormField<Ville>(
                  initialValue: _depart,
                  decoration:
                  const InputDecoration(labelText: 'Ville de départ'),
                  items: _villes
                      .map((v) =>
                      DropdownMenuItem(value: v, child: Text(v.nom)))
                      .toList(),
                  onChanged: (v) => setState(() => _depart = v),
                ),
                DropdownButtonFormField<Ville>(
                  initialValue: _arrivee,
                  decoration:
                  const InputDecoration(labelText: "Ville d'arrivée"),
                  items: _villes
                      .map((v) =>
                      DropdownMenuItem(value: v, child: Text(v.nom)))
                      .toList(),
                  onChanged: (v) => setState(() => _arrivee = v),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today),
                    label: Text(_date == null
                        ? 'Date'
                        : DateFormat('EEE d MMM y', 'fr').format(_date!)),
                    onPressed: _choisirDate,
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
            onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => TrajetDetailScreen(trajetId: t.id),
              ),
            ),
          ),
        );
      },
    );
  }
}