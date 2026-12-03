import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';

import '../models/demande.dart';
import '../models/trajet.dart';
import '../services/demande_service.dart';
import '../services/position_service.dart';
import 'suivi_screen.dart';

Future<void> _executer(BuildContext context, Future<void> Function() action,
    String succes) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    messenger.showSnackBar(SnackBar(content: Text(succes)));
  } on DemandeException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } on PositionException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (_) {
    messenger
        .showSnackBar(const SnackBar(content: Text('Une erreur est survenue.')));
  }
}

class TrajetDetailScreen extends StatelessWidget {
  final String trajetId;
  const TrajetDetailScreen({super.key, required this.trajetId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Détail du trajet')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('trajets')
            .doc(trajetId)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Erreur de chargement.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snap.data!.exists) {
            return const Center(child: Text('Trajet introuvable.'));
          }
          final t = Trajet.fromDoc(snap.data!);
          final moi = FirebaseAuth.instance.currentUser!.uid;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('${t.depart} → ${t.arrivee}',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(DateFormat("EEEE d MMMM y 'à' HH:mm", 'fr')
                  .format(t.dateHeure)),
              const SizedBox(height: 12),
              _Conducteur(t: t),
              const SizedBox(height: 12),
              Row(
                children: [
                  Chip(label: Text('${t.placesRestantes} place(s) restante(s)')),
                  const SizedBox(width: 8),
                  Chip(
                    label: Text(
                        '${t.prix.toStringAsFixed(t.prix % 1 == 0 ? 0 : 2)} DT'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Point de rendez-vous',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              SizedBox(
                height: 220,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: FlutterMap(
                    options: MapOptions(initialCenter: t.rdv, initialZoom: 14),
                    children: [
                      TileLayer(
                        urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.covoiturage_etudiant',
                      ),
                      MarkerLayer(markers: [
                        Marker(
                          point: t.rdv,
                          width: 40,
                          height: 40,
                          alignment: Alignment.topCenter,
                          child: const Icon(Icons.location_on,
                              color: Colors.red, size: 40),
                        ),
                      ]),
                      const RichAttributionWidget(attributions: [
                        TextSourceAttribution('© OpenStreetMap contributors'),
                      ]),
                    ],
                  ),
                ),
              ),
              const Divider(height: 32),
              if (t.conducteur == moi)
                _SectionConducteur(t: t)
              else
                _SectionPassager(t: t),
            ],
          );
        },
      ),
    );
  }
}

class _Conducteur extends StatelessWidget {
  final Trajet t;
  const _Conducteur({required this.t});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future:
      FirebaseFirestore.instance.collection('users').doc(t.conducteur).get(),
      builder: (context, snap) {
        final d = snap.data?.data();
        final v = d?['vehicule'] as Map<String, dynamic>?;
        final vehicule = v == null ? '' : ' · ${v['marque']} ${v['couleur']}';
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: Text(t.conducteurNom),
          subtitle: Text('Conducteur$vehicule'),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- PASSAGER

class _SectionPassager extends StatefulWidget {
  final Trajet t;
  const _SectionPassager({required this.t});

  @override
  State<_SectionPassager> createState() => _SectionPassagerState();
}

class _SectionPassagerState extends State<_SectionPassager> {
  final _service = DemandeService();
  int _places = 1;
  bool _envoi = false;

  Future<void> _lancer(Future<void> Function() action, String ok) async {
    setState(() => _envoi = true);
    await _executer(context, action, ok);
    if (mounted) setState(() => _envoi = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return StreamBuilder<Demande?>(
      stream: _service.maDemande(t.id),
      builder: (context, snap) {
        final d = snap.data;
        final statut = d?.statut;

        if (statut == 'en_attente') {
          return Column(children: [
            const ListTile(
              leading: Icon(Icons.hourglass_top),
              title: Text('Demande en attente de réponse'),
            ),
            OutlinedButton(
              onPressed: _envoi
                  ? null
                  : () => _lancer(
                      () => _service.annuler(t.id), 'Demande annulée'),
              child: const Text('Annuler ma demande'),
            ),
          ]);
        }

        if (statut == 'acceptee') {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: const Icon(Icons.check_circle, color: Colors.green),
                title: Text('Réservation acceptée (${d!.places} place(s))'),
                subtitle: Text(
                    'Téléphone du conducteur : ${d.telephoneConducteur ?? '—'}'),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.directions_car),
                label: const Text('Suivre le conducteur'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SuiviScreen(trajetId: t.id, rdv: t.rdv),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _envoi
                    ? null
                    : () => _lancer(
                        () => _service.annuler(t.id), 'Réservation annulée'),
                child: const Text('Annuler ma réservation'),
              ),
            ],
          );
        }

        // Pas de demande, refusée ou annulée : on peut réserver
        final indispo =
            t.placesRestantes <= 0 || !t.dateHeure.isAfter(DateTime.now());
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (statut == 'refusee')
              const ListTile(
                leading: Icon(Icons.cancel, color: Colors.red),
                title: Text('Votre dernière demande a été refusée'),
              ),
            DropdownButtonFormField<int>(
              initialValue: _places,
              decoration: const InputDecoration(labelText: 'Nombre de places'),
              items: [1, 2]
                  .map((n) => DropdownMenuItem(value: n, child: Text('$n')))
                  .toList(),
              onChanged: (n) => setState(() => _places = n ?? 1),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: (_envoi || indispo)
                  ? null
                  : () => _lancer(
                      () => _service.demander(t, _places), 'Demande envoyée'),
              child: Text(indispo ? 'Indisponible' : 'Réserver'),
            ),
          ],
        );
      },
    );
  }
}

// --------------------------------------------------------------- CONDUCTEUR

class _SectionConducteur extends StatefulWidget {
  final Trajet t;
  const _SectionConducteur({required this.t});

  @override
  State<_SectionConducteur> createState() => _SectionConducteurState();
}

class _SectionConducteurState extends State<_SectionConducteur> {
  final _service = DemandeService();

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PartagePosition(t: t),
        const SizedBox(height: 16),
        Text('Demandes reçues',
            style: Theme.of(context).textTheme.titleMedium),
        StreamBuilder<List<Demande>>(
          stream: _service.demandesRecues(t.id),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final liste = snap.data!;
            if (liste.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Aucune demande pour le moment.'),
              );
            }
            return Column(
              children: liste.map((d) {
                return Card(
                  child: ListTile(
                    title: Text('${d.passagerNom} · ${d.places} place(s)'),
                    subtitle: Text(d.libelle),
                    trailing: d.statut == 'en_attente'
                        ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.check,
                              color: Colors.green),
                          onPressed: () => _executer(
                              context,
                                  () => _service.accepter(t.id, d.id),
                              'Demande acceptée'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.red),
                          onPressed: () => _executer(
                              context,
                                  () => _service.refuser(t.id, d.id),
                              'Demande refusée'),
                        ),
                      ],
                    )
                        : null,
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class _PartagePosition extends StatelessWidget {
  final Trajet t;
  const _PartagePosition({required this.t});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final memeJour = now.year == t.dateHeure.year &&
        now.month == t.dateHeure.month &&
        now.day == t.dateHeure.day;

    return ValueListenableBuilder<String?>(
      valueListenable: PositionService.instance.trajetActif,
      builder: (context, actif, _) {
        final enCours = actif == t.id;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  enCours ? 'Partage de position actif' : 'Suivi en direct',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (!memeJour && !enCours)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text('Disponible le jour du départ.'),
                  ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  icon: Icon(enCours ? Icons.stop : Icons.play_arrow),
                  label: Text(
                      enCours ? 'Arrêter le partage' : 'Démarrer le partage'),
                  onPressed: enCours
                      ? () => _executer(context,
                      PositionService.instance.arreter, 'Partage arrêté')
                      : memeJour
                      ? () => _executer(
                      context,
                          () => PositionService.instance.demarrer(t.id),
                      'Partage démarré')
                      : null,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}