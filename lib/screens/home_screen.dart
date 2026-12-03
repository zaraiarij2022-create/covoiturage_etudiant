import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/ai_service.dart';
import '../services/auth_service.dart';
import '../services/villes_service.dart';
import 'mes_trajets_screen.dart';
import 'profile_screen.dart';
import 'publish_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _phrase = TextEditingController();
  final _ai = AiService();
  bool _analyse = false;
  String? _erreurIa;

  @override
  void initState() {
    super.initState();
    VillesService().initialiserSiVide().catchError((_) {});
  }

  @override
  void dispose() {
    _phrase.dispose();
    super.dispose();
  }

  Future<void> _decrire() async {
    setState(() {
      _analyse = true;
      _erreurIa = null;
    });
    try {
      final villes = await VillesService().liste();
      final r = await _ai.analyser(_phrase.text, villes);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
          r.publier ? PublishScreen(initial: r) : SearchScreen(initial: r),
        ),
      );
    } on AiException catch (e) {
      if (mounted) setState(() => _erreurIa = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _erreurIa =
        "Impossible d'analyser la phrase. Utilisez les boutons ci-dessous.");
      }
    } finally {
      if (mounted) setState(() => _analyse = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Accueil'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ProfileScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => AuthService().signOut(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Connecté : ${user?.email}'),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Décrire mon trajet',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _phrase,
                    maxLines: 2,
                    maxLength: 300,
                    decoration: const InputDecoration(
                      hintText:
                      'Ex : Gafsa vers Sfax vendredi 14h, 3 places, 12 dinars',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  FilledButton.icon(
                    icon: _analyse
                        ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : const Icon(Icons.auto_awesome),
                    label: Text(
                        _analyse ? 'Analyse en cours...' : "Remplir avec l'IA"),
                    onPressed: _analyse ? null : _decrire,
                  ),
                  if (_erreurIa != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(_erreurIa!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    ),
                  const SizedBox(height: 4),
                  const Text(
                    "L'IA pré-remplit le formulaire : vous vérifiez et confirmez avant toute publication.",
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Proposer un trajet'),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const PublishScreen())),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.search),
            label: const Text('Chercher un trajet'),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SearchScreen())),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.list_alt),
            label: const Text('Mes trajets'),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const MesTrajetsScreen())),
          ),
        ],
      ),
    );
  }
}