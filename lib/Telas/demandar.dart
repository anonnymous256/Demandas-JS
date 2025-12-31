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
  final TextEditingController _observacaoController = TextEditingController();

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

  List<String> tipos = [];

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
    // 🔒 VALIDAÇÃO DOS CAMPOS OBRIGATÓRIOS
    if (_empresaSelecionada == null ||
        _nomeClienteController.text.trim().isEmpty ||
        _idClienteController.text.trim().isEmpty ||
        _tipoSelecionado == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preencha todos os campos obrigatórios (*)'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        DocumentSnapshot userDoc = await FirebaseFirestore.instance
            .collection('usuarios')
            .doc(user.uid)
            .get();

        String nomeAtendente = '';
        if (userDoc.exists && userDoc['nome'] != null) {
          nomeAtendente = userDoc['nome'];
        }

        await FirebaseFirestore.instance.collection('demandas').add({
          'atendente': nomeAtendente,
          'email': user.email,
          'nome_cliente': _nomeClienteController.text.trim(),
          'id_cliente': _idClienteController.text.trim(),

          // ✅ OPCIONAIS
          'informacoes': _informacoesController.text.trim(),
          'observacao': _observacaoController.text.trim(),

          'empresa': _empresaSelecionada,
          'tipo': _tipoSelecionado,
          'status': 'pendente',
          'timestamp': Timestamp.now(),
        });

        _limparCampos();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Demanda cadastrada com sucesso'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('Erro ao salvar demanda: $e');
    }
  }

  void _limparCampos() {
    _nomeClienteController.clear();
    _idClienteController.clear();
    _informacoesController.clear();
    _observacaoController.clear();
    setState(() {
      _empresaSelecionada = null;
      _tipoSelecionado = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cadastrar Demandas'),
        backgroundColor: Colors.blueAccent,
        actions: [
          IconButton(
            tooltip: 'Verificar demandas',
            icon: const Icon(Icons.list_alt),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => VerificarDemandasScreen(),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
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
              onChanged: (v) => setState(() => _empresaSelecionada = v),
              decoration: const InputDecoration(
                labelText: 'Empresa *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.business),
              ),
              items: empresas
                  .map((e) =>
                      DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _nomeClienteController,
              decoration: const InputDecoration(
                labelText: 'Nome do Cliente *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _idClienteController,
              decoration: const InputDecoration(
                labelText: 'ID do Cliente *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.confirmation_number),
              ),
            ),
            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              value: _tipoSelecionado,
              onChanged: (v) => setState(() => _tipoSelecionado = v),
              decoration: const InputDecoration(
                labelText: 'Tipo de Demanda *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.category),
              ),
              items: tipos
                  .map((t) =>
                      DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _informacoesController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Informações adicionais',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.info_outline),
              ),
            ),
            const SizedBox(height: 16),

            TextFormField(
              controller: _observacaoController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Observação (opcional)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.comment),
              ),
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submitDemanda,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Enviar Demanda',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
