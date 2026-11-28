import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _auth = AuthService();
  final _nom = TextEditingController();
  final _telephone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _inscription = false;
  bool _chargement = false;
  String? _erreur;

  @override
  void dispose() {
    _nom.dispose();
    _telephone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._-]+@([A-Za-z0-9-]+\.)+[A-Za-z]{2,}$',
  );

  bool _emailValide(String? v) => v != null && _emailRegex.hasMatch(v.trim());

  static final RegExp _nomRegex = RegExp(
    r"^[A-Za-zÀ-ÖØ-öø-ÿ]+([ '\-][A-Za-zÀ-ÖØ-öø-ÿ]+)*$",
  );
  bool _nomValide(String? v) => v != null && _nomRegex.hasMatch(v.trim());

  String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Adresse e-mail invalide.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'E-mail ou mot de passe incorrect.';
      case 'email-already-in-use':
        return 'Cet e-mail est déjà utilisé.';
      case 'weak-password':
        return 'Mot de passe trop faible (6 caractères minimum).';
      case 'operation-not-allowed':
        return "La connexion par e-mail n'est pas activée dans Firebase.";
      case 'network-request-failed':
        return 'Pas de connexion Internet.';
      default:
        return 'Erreur : ${e.code}';
    }
  }

  Future<void> _valider() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _chargement = true;
      _erreur = null;
    });
    try {
      if (_inscription) {
        await _auth.register(
          nom: _nom.text,
          telephone: _telephone.text,
          email: _email.text,
          password: _password.text,
        );
      } else {
        await _auth.signIn(_email.text, _password.text);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _erreur = _message(e));
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  Text(
                    'Covoiturage étudiant',
                    style: Theme.of(context).textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (_inscription) ...[
                    TextFormField(
                      controller: _nom,
                      decoration: const InputDecoration(labelText: 'Nom'),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Nom requis';
                        if (!_nomValide(v)) return 'Le nom ne doit contenir que des lettres';
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: _telephone,
                      keyboardType: TextInputType.phone,
                      decoration:
                      const InputDecoration(labelText: 'Téléphone'),
                      validator: (v) => (v == null || v.trim().length < 8 || v.trim().length > 8)
                          ? 'Numéro invalide'
                          : null,
                    ),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'E-mail'),
                    validator: (v) => _emailValide(v) ? null : 'E-mail invalide',
                  ),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration:
                    const InputDecoration(labelText: 'Mot de passe'),
                    validator: (v) => (v == null || v.length < 6)
                        ? '6 caractères minimum'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  if (_erreur != null)
                    Text(_erreur!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _chargement ? null : _valider,
                      child: _chargement
                          ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                          : Text(_inscription ? "S'inscrire" : 'Se connecter'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _inscription = !_inscription;
                      _erreur = null;
                    }),
                    child: Text(_inscription
                        ? 'Déjà un compte ? Se connecter'
                        : 'Pas de compte ? Créer un compte'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}