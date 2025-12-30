import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'demandar.dart';
import 'authenticacao.dart';

class VerificarDemandasScreen extends StatefulWidget {
  @override
  _VerificarDemandasScreenState createState() => _VerificarDemandasScreenState();
}

class _VerificarDemandasScreenState extends State<VerificarDemandasScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String _statusSelecionado = 'pendente';
  List<String> _statusOpcoes = ['pendente', 'em observação', 'concluída'];

  DateTime? _dataInicio;
  DateTime? _dataFim;
  int _paginaAtual = 0;
  final int _limit = 5;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Verificar Demandas'),
        backgroundColor: Colors.blueAccent,
        actions: [
          IconButton(
            tooltip: 'back',
            icon: Icon(Icons.arrow_back),
            onPressed: () async {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => DemandasScreen()),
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
              value: _statusSelecionado,
              onChanged: (newValue) {
                setState(() {
                  _statusSelecionado = newValue!;
                  _paginaAtual = 0;
                });
              },
              decoration: InputDecoration(
                labelText: 'Selecionar Status',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.filter_alt),
              ),
              items: _statusOpcoes
                  .map((status) => DropdownMenuItem(value: status, child: Text(status)))
                  .toList(),
            ),
            SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      DateTime? dataSelecionada = await showDatePicker(
                        context: context,
                        initialDate: _dataInicio ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (dataSelecionada != null) {
                        setState(() => _dataInicio = dataSelecionada);
                      }
                    },
                    icon: Icon(Icons.date_range),
                    label: Text('Início: ${_dataInicio?.toLocal().toString().split(' ')[0] ?? 'Selecionar'}'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueAccent,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      DateTime? dataSelecionada = await showDatePicker(
                        context: context,
                        initialDate: _dataFim ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (dataSelecionada != null) {
                        setState(() => _dataFim = dataSelecionada);
                      }
                    },
                    icon: Icon(Icons.date_range),
                    label: Text('Fim: ${_dataFim?.toLocal().toString().split(' ')[0] ?? 'Selecionar'}'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueAccent,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            Container(
              height: 400, // Altura fixa para o ListView
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestore
                    .collection('demandas')
                    .where('email', isEqualTo: _auth.currentUser?.email)
                    .where('status', isEqualTo: _statusSelecionado)
                    .where('timestamp', isGreaterThanOrEqualTo: _dataInicio ?? DateTime(2000))
                    .where('timestamp', isLessThanOrEqualTo: _dataFim ?? DateTime.now())
                    .orderBy('timestamp', descending: true)
                    .limit(_limit)
                    .snapshots()
                    .handleError((error) => print('ERRO FIRESTORE: $error')),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text('Erro: ${snapshot.error}'));
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return Center(child: Text('Nenhuma demanda encontrada.'));
                  }
                  return ListView.builder(
                    itemCount: snapshot.data!.docs.length,
                    itemBuilder: (context, index) {
                      var demanda = snapshot.data!.docs[index];
                      return Card(
                        margin: EdgeInsets.symmetric(vertical: 8),
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          contentPadding: EdgeInsets.all(12),
                          title: Text(
                            demanda['tipo'],
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Empresa: ${demanda['empresa']}'),
                              Text('Cliente: ${demanda['nome_cliente']}'),
                              Text('ID do Cliente: ${demanda['id_cliente']}'),
                              if (demanda['informacoes'] != null && demanda['informacoes'].isNotEmpty)
                                Text('Informações: ${demanda['informacoes']}'),
                            ],
                          ),
                          trailing: Chip(
                            label: Text(demanda['status']),
                            backgroundColor: _getStatusColor(demanda['status']),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton.icon(
                  onPressed: _paginaAtual > 0 ? () => setState(() => _paginaAtual--) : null,
                  icon: Icon(Icons.arrow_back),
                  label: Text('Anterior'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    foregroundColor: Colors.white,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => setState(() => _paginaAtual++),
                  icon: Icon(Icons.arrow_forward),
                  label: Text('Próximo'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pendente':
        return Colors.orange;
      case 'em observação':
        return Colors.yellow;
      case 'concluída':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
}
