import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/demande.dart';
import '../models/trajet.dart';
import '../services/demande_service.dart';
import '../services/trajet_service.dart';
import 'trajet_detail_screen.dart';

class MesTrajetsScreen extends StatelessWidget {
  const MesTrajetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mes trajets'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Conducteur'), Tab(text: 'Passager')],
          ),
        ),
        body: const TabBarView(
          children: [_OngletConducteur(), _OngletPassager()],
        ),
      ),
    );
  }
}

class _OngletConducteur extends StatelessWidget {
  const _OngletConducteur();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Trajet>>(
      stream: TrajetService().mesTrajets(),
      builder: (context, snap) {
        if (snap.hasError) {
          debugPrint('mesTrajets: ${snap.error}');
          return const Center(child: Text('Erreur de chargement.'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final liste = snap.data!;
        if (liste.isEmpty) {
          return const Center(child: Text("Vous n'avez publié aucun trajet."));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: liste.length,
          itemBuilder: (context, i) {
            final t = liste[i];
            return Card(
              child: ListTile(
                title: Text('${t.depart} → ${t.arrivee}'),
                subtitle: Text(
                  '${DateFormat("EEE d MMM 'à' HH:mm", 'fr').format(t.dateHeure)}\n'
                      '${t.placesRestantes}/${t.placesTotal} place(s) restante(s)',
                ),
                isThreeLine: true,
                trailing: _BadgeEnAttente(trajetId: t.id),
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
      },
    );
  }
}

/// Petit badge : nombre de demandes en attente pour ce trajet.
class _BadgeEnAttente extends StatelessWidget {
  final String trajetId;
  const _BadgeEnAttente({required this.trajetId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Demande>>(
      stream: DemandeService().demandesRecues(trajetId),
      builder: (context, snap) {
        final n =
            snap.data?.where((d) => d.statut == 'en_attente').length ?? 0;
        if (n == 0) return const SizedBox.shrink();
        return Chip(
          label: Text('$n en attente'),
          backgroundColor: Theme.of(context).colorScheme.tertiaryContainer,
        );
      },
    );
  }
}

class _OngletPassager extends StatelessWidget {
  const _OngletPassager();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Demande>>(
      stream: DemandeService().mesReservations(),
      builder: (context, snap) {
        if (snap.hasError) {
          debugPrint('mesReservations: ${snap.error}');
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Erreur de chargement (index Firestore manquant ?).',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final liste = snap.data!;
        if (liste.isEmpty) {
          return const Center(child: Text("Vous n'avez aucune réservation."));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: liste.length,
          itemBuilder: (context, i) => _CarteReservation(demande: liste[i]),
        );
      },
    );
  }
}

class _CarteReservation extends StatelessWidget {
  final Demande demande;
  const _CarteReservation({required this.demande});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('trajets')
          .doc(demande.trajetId)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Card(child: ListTile(title: Text('Chargement...')));
        }
        if (!snap.data!.exists) {
          return const Card(child: ListTile(title: Text('Trajet supprimé')));
        }
        final t = Trajet.fromDoc(snap.data!);
        return Card(
          child: ListTile(
            title: Text('${t.depart} → ${t.arrivee}'),
            subtitle: Text(
              '${DateFormat("EEE d MMM 'à' HH:mm", 'fr').format(t.dateHeure)}\n'
                  '${demande.places} place(s) · ${demande.libelle}',
            ),
            isThreeLine: true,
            trailing: Icon(
              demande.statut == 'acceptee'
                  ? Icons.check_circle
                  : demande.statut == 'en_attente'
                  ? Icons.hourglass_top
                  : Icons.cancel,
              color: demande.statut == 'acceptee'
                  ? Colors.green
                  : demande.statut == 'en_attente'
                  ? Colors.orange
                  : Colors.red,
            ),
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