import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

class SuiviScreen extends StatefulWidget {
  final String trajetId;
  final LatLng rdv;
  const SuiviScreen({super.key, required this.trajetId, required this.rdv});

  @override
  State<SuiviScreen> createState() => _SuiviScreenState();
}

class _SuiviScreenState extends State<SuiviScreen> {
  final _map = MapController();
  bool _centre = false;
  LatLng? _derniere;

  void _centrer(LatLng p) {
    try {
      _map.move(p, 14);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Suivi en direct')),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Recentrer',
        onPressed: () => _centrer(_derniere ?? widget.rdv),
        child: const Icon(Icons.my_location),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('positions')
            .doc(widget.trajetId)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Position non accessible.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = snap.data!.data();
          final actif = d != null && d['actif'] == true;
          LatLng? cond;
          String info = "Le conducteur n'a pas (encore) démarré le partage.";
          if (actif) {
            cond = LatLng((d['lat'] as num).toDouble(), (d['lng'] as num).toDouble());
            final km = const Distance()
                .as(LengthUnit.Kilometer, cond, widget.rdv)
                .toStringAsFixed(1);
            final maj = d['majLe'] as Timestamp?;
            info = 'À $km km du point de rendez-vous'
                '${maj == null ? '' : ' · mis à jour à ${DateFormat('HH:mm:ss').format(maj.toDate())}'}';
            _derniere = cond;
            if (!_centre) {
              _centre = true;
              final c = cond;
              WidgetsBinding.instance.addPostFrameCallback((_) => _centrer(c));
            }
          }
          return Column(
            children: [
              Expanded(
                child: FlutterMap(
                  mapController: _map,
                  options: MapOptions(initialCenter: widget.rdv, initialZoom: 13),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.covoiturage_etudiant',
                    ),
                    MarkerLayer(markers: [
                      Marker(
                        point: widget.rdv,
                        width: 40,
                        height: 40,
                        alignment: Alignment.topCenter,
                        child: const Icon(Icons.location_on,
                            color: Colors.red, size: 40),
                      ),
                      if (cond != null)
                        Marker(
                          point: cond,
                          width: 40,
                          height: 40,
                          child: const Icon(Icons.directions_car,
                              color: Colors.blue, size: 36),
                        ),
                    ]),
                    const RichAttributionWidget(attributions: [
                      TextSourceAttribution('© OpenStreetMap contributors'),
                    ]),
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                child: Text(info, textAlign: TextAlign.center),
              ),
            ],
          );
        },
      ),
    );
  }
}