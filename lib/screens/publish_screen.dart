import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../models/ai_resultat.dart';
import '../models/ville.dart';
import '../services/profil_service.dart';
import '../services/trajet_service.dart';
import '../services/villes_service.dart';
import 'profile_screen.dart';

class PublishScreen extends StatefulWidget {
  final AiResultat? initial;
  const PublishScreen({super.key, this.initial});

  @override
  State<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<PublishScreen> {
  final _formKey = GlobalKey<FormState>();
  final _prix = TextEditingController();

  List<Ville> _villes = [];
  Ville? _depart;
  Ville? _arrivee;
  DateTime? _date;
  TimeOfDay? _heure;
  int _places = 3;
  LatLng? _rdv;
  final Set<String> _incertains = {};

  bool _chargement = true;
  bool _envoi = false;
  bool _vehiculeManquant = false;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _chargerVilles();
  }

  @override
  void dispose() {
    _prix.dispose();
    super.dispose();
  }

  Future<void> _chargerVilles() async {
    try {
      final v = await VillesService().liste();
      if (mounted) {
        setState(() {
          _villes = v;
          _appliquerInitial();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Impossible de charger les villes.');
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  /// Pré-remplit le formulaire avec la réponse (vérifiée) de l'IA.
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
    _heure = r.heure;
    if (r.places != null) _places = r.places!;
    if (r.prix != null) {
      _prix.text =
      r.prix! % 1 == 0 ? r.prix!.toStringAsFixed(0) : r.prix!.toString();
    }
    _incertains
      ..clear()
      ..addAll(r.incertains);
  }

  InputDecoration _deco(String label, String champ, {String? suffix}) {
    final douteux = _incertains.contains(champ);
    return InputDecoration(
      labelText: label,
      suffixText: suffix,
      helperText: douteux ? 'À vérifier ou compléter' : null,
      helperStyle: const TextStyle(color: Colors.orange),
      enabledBorder: douteux
          ? const UnderlineInputBorder(
          borderSide: BorderSide(color: Colors.orange, width: 2))
          : null,
    );
  }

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

  Future<void> _choisirHeure() async {
    final h = await showTimePicker(
      context: context,
      initialTime: _heure ?? TimeOfDay.now(),
    );
    if (h != null) {
      setState(() {
        _heure = h;
        _incertains.remove('heure');
      });
    }
  }

  Future<void> _publier() async {
    if (!_formKey.currentState!.validate()) return;
    if (_date == null || _heure == null) {
      setState(() => _erreur = "Choisissez la date et l'heure.");
      return;
    }
    final dateHeure = DateTime(
        _date!.year, _date!.month, _date!.day, _heure!.hour, _heure!.minute);
    if (!dateHeure.isAfter(DateTime.now())) {
      setState(() => _erreur = "La date et l'heure doivent être dans le futur.");
      return;
    }
    if (_rdv == null) {
      setState(() =>
      _erreur = 'Touchez la carte pour choisir le point de rendez-vous.');
      return;
    }
    final prix = double.parse(_prix.text.trim().replaceAll(',', '.'));

    // Formulaire pré-rempli par l'IA : confirmation explicite obligatoire.
    if (widget.initial != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Confirmer la publication'),
          content: Text(_apercu()),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Modifier'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Publier'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() {
      _envoi = true;
      _erreur = null;
      _vehiculeManquant = false;
    });
    try {
      final profil = await ProfilService().lire();
      if (profil['vehicule'] == null) {
        setState(() {
          _vehiculeManquant = true;
          _erreur = "Renseignez d'abord votre véhicule dans votre profil.";
        });
        return;
      }
      await TrajetService().publier(
        depart: _depart!,
        arrivee: _arrivee!,
        dateHeure: dateHeure,
        places: _places,
        prix: prix,
        rdv: _rdv!,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Trajet publié ✅')));
      Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Erreur lors de la publication.');
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  String _apercu() {
    if (_depart == null || _arrivee == null || _date == null || _heure == null) {
      return 'Complétez le formulaire pour voir un aperçu.';
    }
    final d = DateTime(
        _date!.year, _date!.month, _date!.day, _heure!.hour, _heure!.minute);
    final quand = DateFormat("EEE d MMM 'à' HH:mm", 'fr').format(d);
    return '${_depart!.nom} → ${_arrivee!.nom}\n$quand · $_places place(s) · '
        '${_prix.text.isEmpty ? '?' : _prix.text} DT par place';
  }

  @override
  Widget build(BuildContext context) {
    final centre = _depart != null
        ? LatLng(_depart!.lat, _depart!.lng)
        : const LatLng(34.0, 9.0);
    final orange = const BorderSide(color: Colors.orange, width: 2);

    return Scaffold(
      appBar: AppBar(title: const Text('Proposer un trajet')),
      body: _chargement
          ? const Center(child: CircularProgressIndicator())
          : Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.initial != null)
              Card(
                color: Theme.of(context).colorScheme.tertiaryContainer,
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    "Formulaire pré-rempli par l'IA. Vérifiez chaque champ, "
                        "surtout ceux signalés en orange. Rien n'est publié "
                        "tant que vous n'avez pas confirmé.",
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
                _rdv = null;
                _incertains.remove('depart');
              }),
              validator: (v) => v == null ? 'Choisissez une ville' : null,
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
              validator: (v) {
                if (v == null) return 'Choisissez une ville';
                if (v.id == _depart?.id) {
                  return "L'arrivée doit différer du départ";
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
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
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: _incertains.contains('heure') ? orange : null,
                    ),
                    icon: const Icon(Icons.access_time),
                    label: Text(_heure == null
                        ? 'Heure'
                        : _heure!.format(context)),
                    onPressed: _choisirHeure,
                  ),
                ),
              ],
            ),
            DropdownButtonFormField<int>(
              initialValue: _places,
              decoration: _deco('Places disponibles', 'places'),
              items: [1, 2, 3, 4]
                  .map((n) =>
                  DropdownMenuItem(value: n, child: Text('$n')))
                  .toList(),
              onChanged: (n) => setState(() {
                _places = n ?? 3;
                _incertains.remove('places');
              }),
            ),
            TextFormField(
              controller: _prix,
              keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
              decoration: _deco('Prix par place', 'prix', suffix: 'DT'),
              onChanged: (_) => setState(() => _incertains.remove('prix')),
              validator: (v) {
                final p = double.tryParse(
                    (v ?? '').trim().replaceAll(',', '.'));
                return (p == null || p <= 0) ? 'Prix invalide' : null;
              },
            ),
            const SizedBox(height: 16),
            Text('Point de rendez-vous (touchez la carte)',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SizedBox(
              height: 260,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: FlutterMap(
                  key: ValueKey(_depart?.id),
                  options: MapOptions(
                    initialCenter: centre,
                    initialZoom: _depart != null ? 12 : 6,
                    interactionOptions: const InteractionOptions(
                      flags:
                      InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    onTap: (_, point) => setState(() => _rdv = point),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName:
                      'com.example.covoiturage_etudiant',
                    ),
                    if (_rdv != null)
                      MarkerLayer(markers: [
                        Marker(
                          point: _rdv!,
                          width: 40,
                          height: 40,
                          alignment: Alignment.topCenter,
                          child: const Icon(Icons.location_on,
                              color: Colors.red, size: 40),
                        ),
                      ]),
                    const RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution(
                            '© OpenStreetMap contributors'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text('Aperçu\n${_apercu()}'),
              ),
            ),
            if (_erreur != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_erreur!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                    if (_vehiculeManquant)
                      TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ProfileScreen()),
                        ),
                        child: const Text('Ouvrir mon profil'),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _envoi ? null : _publier,
              child: _envoi
                  ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Publier'),
            ),
          ],
        ),
      ),
    );
  }
}