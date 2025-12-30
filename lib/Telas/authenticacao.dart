import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'demandar.dart'; // Tela padrão para usuários
import 'Vizualizaradmin.dart'; // Tela alternativa para admin

class AuthScreen extends StatefulWidget {
  @override
  _AuthScreenState createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _nomeController = TextEditingController();
  bool isLogin = true;

  void _submit() async {
    try {
      if (isLogin) {
        // Login
        UserCredential userCredential = await _auth.signInWithEmailAndPassword(
          email: _emailController.text,
          password: _passwordController.text,
        );

        final uid = userCredential.user?.uid;
        final doc = await _firestore.collection('usuarios').doc(uid).get();

        bool isAdmin = false;
        if (doc.exists) {
          // Verifica se o campo admin é booleano ou string
          final adminField = doc['admin'];
          if (adminField is bool) {
            isAdmin = adminField;
          } else if (adminField is String) {
            isAdmin = adminField.toLowerCase() == 'true';
          }
        }

        if (isAdmin) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => AdminDashboardScreen()),
          );
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => DemandasScreen()),
          );
        }

        print('Usuário logado: ${userCredential.user?.email}, Admin: $isAdmin');

      } else {
        // Cadastro
        UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
          email: _emailController.text,
          password: _passwordController.text,
        );

        await _firestore.collection('usuarios').doc(userCredential.user?.uid).set({
          'email': _emailController.text,
          'nome': _nomeController.text,
          'senha': _passwordController.text,
          'admin': false, // padrão para novo usuário
        });

        print('Usuário cadastrado: ${userCredential.user?.email}, Nome: ${_nomeController.text}');
      }
    } catch (e) {
      print('Erro: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isLogin ? 'Login' : 'Cadastro'),
        backgroundColor: Colors.blueAccent,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!isLogin)
              Column(
                children: [
                  TextField(
                    controller: _nomeController,
                    decoration: InputDecoration(
                      labelText: 'Nome',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                  SizedBox(height: 16),
                ],
              ),
            TextField(
              controller: _emailController,
              decoration: InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.email),
              ),
            ),
            SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              decoration: InputDecoration(
                labelText: 'Senha',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock),
              ),
              obscureText: true,
            ),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: _submit,
              child: Text(isLogin ? 'Entrar' : 'Cadastrar'),
              style: ElevatedButton.styleFrom(
                foregroundColor: Colors.blueAccent,
                padding: EdgeInsets.symmetric(vertical: 15, horizontal: 20),
                textStyle: TextStyle(fontSize: 16),
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  isLogin = !isLogin;
                });
              },
              child: Text(isLogin ? 'Não tem uma conta? Cadastre-se' : 'Já tem uma conta? Faça login'),
            ),
          ],
        ),
      ),
    );
  }
}
