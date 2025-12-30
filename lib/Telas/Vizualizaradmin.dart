import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'authenticacao.dart';

class AdminDashboardScreen extends StatefulWidget {
  @override
  _AdminDashboardScreenState createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? _statusSelecionado;
  String? _atendenteSelecionado;
  String? _tipoSelecionado;
  DateTime? _dataInicio;
  DateTime? _dataFim;

  List<String> _statusOpcoes = ['pendente', 'em observação', 'concluída'];
  List<String> _usuarios = [];
  List<String> _tipos = [];

  @override
  void initState() {
    super.initState();
    _carregarUsuarios();
    _carregarTipos();
  }

  void _carregarUsuarios() async {
    try {
      final snapshot = await _firestore.collection('usuarios').get();
      setState(() {
        _usuarios = snapshot.docs.map((doc) => doc['nome'] as String).toList();
      });
    } catch (e) {
      print("❌ Erro ao carregar usuários: $e");
    }
  }

  void _carregarTipos() async {
    try {
      final snapshot = await _firestore.collection('Tipo').get();
      setState(() {
        _tipos = snapshot.docs.map((doc) => doc['nome'] as String).toList();
      });
    } catch (e) {
      print("❌ Erro ao carregar tipos: $e");
    }
  }

  Future<void> _alterarStatus(String docId, String novoStatus) async {
    try {
      await _firestore.collection('demandas').doc(docId).update({'status': novoStatus});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Status atualizado para "$novoStatus"'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      print("❌ Erro ao alterar status: $e");
    }
  }

  Stream<QuerySnapshot> _filtrarDemandas() {
    Query query = _firestore.collection('demandas').orderBy('timestamp', descending: true);

    if (_statusSelecionado != null) query = query.where('status', isEqualTo: _statusSelecionado);
    if (_atendenteSelecionado != null) query = query.where('atendente', isEqualTo: _atendenteSelecionado);
    if (_tipoSelecionado != null) query = query.where('tipo', isEqualTo: _tipoSelecionado);
    if (_dataInicio != null) query = query.where('timestamp', isGreaterThanOrEqualTo: _dataInicio);
    if (_dataFim != null) query = query.where('timestamp', isLessThanOrEqualTo: _dataFim);

    return query.snapshots().handleError((error) {
      print("⚠️ ERRO FIRESTORE (índice ausente): $error");
      // Se aparecer algo como:
      // "This query requires an index. You can create it here: <link>"
      // Clique no link no console para criar o índice automaticamente.
    });
  }

  void _limparFiltros() {
    setState(() {
      _statusSelecionado = null;
      _atendenteSelecionado = null;
      _tipoSelecionado = null;
      _dataInicio = null;
      _dataFim = null;
    });
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pendente':
        return Colors.orange;
      case 'em observação':
        return Colors.amber;
      case 'concluída':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        title: Text('Painel Administrativo'),
        backgroundColor: Colors.blueAccent,
        elevation: 3,
        actions: [
          IconButton(
            icon: Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () async {
              await _auth.signOut();
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => AuthScreen()));
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore.collection('demandas').snapshots(),
        builder: (context, snapshotAll) {
          if (!snapshotAll.hasData) return Center(child: CircularProgressIndicator());

          // Resumo dos status
          int pendentes = snapshotAll.data!.docs.where((d) => d['status'] == 'pendente').length;
          int observacao = snapshotAll.data!.docs.where((d) => d['status'] == 'em observação').length;
          int concluidas = snapshotAll.data!.docs.where((d) => d['status'] == 'concluída').length;

          return Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                // ---------- Cards de Resumo ----------
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildResumoCard('Pendentes', pendentes, Colors.orange),
                    _buildResumoCard('Em observação', observacao, Colors.amber),
                    _buildResumoCard('Concluídas', concluidas, Colors.green),
                  ],
                ),
                SizedBox(height: 16),

                // ---------- Gráfico ----------
                _buildGrafico(pendentes, observacao, concluidas),
                SizedBox(height: 16),

                // ---------- Filtros ----------
                _buildFiltros(context),
                SizedBox(height: 10),

                // ---------- Lista de Demandas ----------
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: _filtrarDemandas(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        print("⚠️ ERRO FIRESTORE STREAM: ${snapshot.error}");
                        return Center(child: Text("Erro ao carregar demandas. Veja o log."));
                      }
                      if (!snapshot.hasData) return Center(child: CircularProgressIndicator());
                      if (snapshot.data!.docs.isEmpty) return Center(child: Text("Nenhuma demanda encontrada."));

                      return ListView.builder(
                        itemCount: snapshot.data!.docs.length,
                        itemBuilder: (context, index) {
                          var d = snapshot.data!.docs[index];
                          return Card(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            margin: EdgeInsets.symmetric(vertical: 6),
                            elevation: 2,
                            child: ListTile(
                              title: Text(
                                d['tipo'],
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Empresa: ${d['empresa']}'),
                                  Text('Cliente: ${d['nome_cliente']}'),
                                  Text('Atendente: ${d['atendente']}'),
                                  if (d['informacoes'] != null && d['informacoes'].isNotEmpty)
                                    Text('Info: ${d['informacoes']}'),
                                  SizedBox(height: 4),
                                  DropdownButton<String>(
                                    value: d['status'],
                                    items: _statusOpcoes
                                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                                        .toList(),
                                    onChanged: (novo) {
                                      if (novo != null) _alterarStatus(d.id, novo);
                                    },
                                  ),
                                ],
                              ),
                              trailing: Chip(
                                label: Text(d['status']),
                                backgroundColor: _getStatusColor(d['status']),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------- COMPONENTES VISUAIS ----------

  Widget _buildResumoCard(String titulo, int quantidade, Color cor) {
    return Expanded(
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 4),
        padding: EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 6)],
        ),
        child: Column(
          children: [
            Text(titulo, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            SizedBox(height: 6),
            Text(
              '$quantidade',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: cor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrafico(int pendentes, int observacao, int concluidas) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 5)],
      ),
      padding: EdgeInsets.all(12),
      child: PieChart(
        PieChartData(
          centerSpaceRadius: 40,
          sectionsSpace: 3,
          sections: [
            PieChartSectionData(
              color: Colors.orange,
              value: pendentes.toDouble(),
              title: 'Pend.\n$pendentes',
              radius: 60,
              titleStyle: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            ),
            PieChartSectionData(
              color: Colors.amber,
              value: observacao.toDouble(),
              title: 'Obs.\n$observacao',
              radius: 60,
              titleStyle: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            ),
            PieChartSectionData(
              color: Colors.green,
              value: concluidas.toDouble(),
              title: 'Conc.\n$concluidas',
              radius: 60,
              titleStyle: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFiltros(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 5)],
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          DropdownButton<String>(
            hint: Text('Status'),
            value: _statusSelecionado,
            items: _statusOpcoes.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
            onChanged: (val) => setState(() => _statusSelecionado = val),
          ),
          DropdownButton<String>(
            hint: Text('Atendente'),
            value: _atendenteSelecionado,
            items: _usuarios.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
            onChanged: (val) => setState(() => _atendenteSelecionado = val),
          ),
          DropdownButton<String>(
            hint: Text('Tipo'),
            value: _tipoSelecionado,
            items: _tipos.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
            onChanged: (val) => setState(() => _tipoSelecionado = val),
          ),
          ElevatedButton.icon(
            icon: Icon(Icons.date_range),
            label: Text(_dataInicio != null
                ? "Início: ${_dataInicio!.toLocal().toString().split(' ')[0]}"
                : "Data Início"),
            onPressed: () async {
              DateTime? d = await showDatePicker(
                context: context,
                initialDate: _dataInicio ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (d != null) setState(() => _dataInicio = d);
            },
          ),
          ElevatedButton.icon(
            icon: Icon(Icons.date_range),
            label: Text(_dataFim != null
                ? "Fim: ${_dataFim!.toLocal().toString().split(' ')[0]}"
                : "Data Fim"),
            onPressed: () async {
              DateTime? d = await showDatePicker(
                context: context,
                initialDate: _dataFim ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (d != null) setState(() => _dataFim = d);
            },
          ),
          TextButton(onPressed: _limparFiltros, child: Text('Limpar filtros')),
        ],
      ),
    );
  }
}
