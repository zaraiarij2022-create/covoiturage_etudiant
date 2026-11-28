import 'package:flutter/material.dart';

import '../services/profil_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = ProfilService();
  final _nom = TextEditingController();
  final _marque = TextEditingController();
  final _couleur = TextEditingController();
  bool _chargement = true;
  bool _envoi = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final p = await _service.lire();
    _nom.text = (p['nom'] ?? '') as String;
    final v = p['vehicule'] as Map<String, dynamic>?;
    _marque.text = (v?['marque'] ?? '') as String;
    _couleur.text = (v?['couleur'] ?? '') as String;
    if (mounted) setState(() => _chargement = false);
  }

  @override
  void dispose() {
    _nom.dispose();
    _marque.dispose();
    _couleur.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _envoi = true);
    try {
      await _service.enregistrer(
        nom: _nom.text,
        marque: _marque.text,
        couleur: _couleur.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profil enregistré')));
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Erreur lors de l'enregistrement")));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  String? _requis(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Champ requis' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mon profil')),
      body: _chargement
          ? const Center(child: CircularProgressIndicator())
          : Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nom,
              decoration: const InputDecoration(labelText: 'Nom'),
              validator: _requis,
            ),
            const SizedBox(height: 16),
            Text('Véhicule (pour proposer des trajets)',
                style: Theme.of(context).textTheme.titleMedium),
            TextFormField(
              controller: _marque,
              decoration: const InputDecoration(labelText: 'Marque'),
              validator: _requis,
            ),
            TextFormField(
              controller: _couleur,
              decoration: const InputDecoration(labelText: 'Couleur'),
              validator: _requis,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _envoi ? null : _enregistrer,
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}