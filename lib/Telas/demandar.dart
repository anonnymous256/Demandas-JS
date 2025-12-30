import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'ListarDemandas.dart';
import 'authenticacao.dart';

class DemandasScreen extends StatefulWidget {
  @override
  _DemandasScreenState createState() => _DemandasScreenState();
}

class _DemandasScreenState extends State<DemandasScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final TextEditingController _nomeClienteController = TextEditingController();
  final TextEditingController _idClienteController = TextEditingController();
  final TextEditingController _informacoesController = TextEditingController();
  String? _empresaSelecionada;
  String? _tipoSelecionado;

  List<String> empresas = [
    "JS FSA",
    "JS SSA",
    "Bora Fibra",
    "Bora Full",
    "Boa Vista",
    "Bahia"
  ];

  List<String> tipos = []; // Lista para armazenar os tipos de demanda

  @override
  void initState() {
    super.initState();
    _carregarTipos();
  }

  void _carregarTipos() async {
    QuerySnapshot snapshot = await _firestore.collection('Tipo').get();
    setState(() {
      tipos = snapshot.docs.map((doc) => doc['nome'] as String).toList();
    });
  }

  void _submitDemanda() async {
  try {
    User? user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      // Buscar o nome do atendente no Firestore
      DocumentSnapshot userDoc =
          await FirebaseFirestore.instance.collection('usuarios').doc(user.uid).get();

      String nomeAtendente = '';
      if (userDoc.exists && userDoc['nome'] != null) {
        nomeAtendente = userDoc['nome'];
      }

      await FirebaseFirestore.instance.collection('demandas').add({
        'atendente': nomeAtendente,
        'email': user.email,
        'nome_cliente': _nomeClienteController.text,
        'id_cliente': _idClienteController.text,
        'informacoes': _informacoesController.text,
        'empresa': _empresaSelecionada,
        'tipo': _tipoSelecionado,
        'status': 'pendente',
        'timestamp': FieldValue.serverTimestamp(),
      });

      print('Demanda salva com sucesso com atendente: $nomeAtendente');
      _limparCampos();
    }
  } catch (e) {
    print('Erro ao salvar demanda: $e');
  }
}

  void _limparCampos() {
    _nomeClienteController.clear();
    _idClienteController.clear();
    _informacoesController.clear();
    setState(() {
      _empresaSelecionada = null;
      _tipoSelecionado = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Cadastrar Demandas'),
        backgroundColor: Colors.blueAccent,
        actions: [
          IconButton(
            tooltip: 'Verificar demandas',
            icon: Icon(Icons.list_alt),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => VerificarDemandasScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Logout',
            icon: Icon(Icons.logout),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => AuthScreen()),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              value: _empresaSelecionada,
              onChanged: (newValue) => setState(() => _empresaSelecionada = newValue),
              decoration: InputDecoration(
                labelText: 'Empresa *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.business),
              ),
              items: empresas
                  .map((empresa) => DropdownMenuItem(value: empresa, child: Text(empresa)))
                  .toList(),
            ),
            SizedBox(height: 16),
            TextFormField(
              controller: _nomeClienteController,
              decoration: InputDecoration(
                labelText: 'Nome do Cliente *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            SizedBox(height: 16),
            TextFormField(
              controller: _idClienteController,
              decoration: InputDecoration(
                labelText: 'ID do Cliente *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.confirmation_number),
              ),
            ),
            SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _tipoSelecionado,
              onChanged: (newValue) => setState(() => _tipoSelecionado = newValue),
              decoration: InputDecoration(
                labelText: 'Tipo de Demanda *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.category),
              ),
              items: tipos
                  .map((tipo) => DropdownMenuItem(value: tipo, child: Text(tipo)))
                  .toList(),
            ),
            SizedBox(height: 16),
            TextFormField(
              controller: _informacoesController,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Informações adicionais',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.info_outline),
              ),
            ),
            SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submitDemanda,
                child: Text('Enviar Demanda'),
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  textStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
