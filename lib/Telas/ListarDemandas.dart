import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'demandar.dart';

class VerificarDemandasScreen extends StatefulWidget {
  @override
  State<VerificarDemandasScreen> createState() =>
      _VerificarDemandasScreenState();
}

class _VerificarDemandasScreenState extends State<VerificarDemandasScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String _statusSelecionado = 'pendente';
  final List<String> _statusOpcoes = ['pendente', 'em observação', 'concluída'];

  final int _limit = 5;
  DocumentSnapshot? _lastDocument;
  bool _isLoading = false;
  bool _hasMore = true;

  List<DocumentSnapshot> _demandas = [];
  final TextEditingController _idController = TextEditingController();
  
  // Variável para controle de notificações
  int _demandasEmObservacao = 0;

  @override
  void initState() {
    super.initState();
    _buscarDemandas(reset: true);
    _verificarDemandasEmObservacao();
  }

  Future<void> _verificarDemandasEmObservacao() async {
    try {
      final userEmail = _auth.currentUser?.email;
      if (userEmail == null) return;

      final snapshot = await _firestore
          .collection('demandas')
          .where('email', isEqualTo: userEmail)
          .where('status', isEqualTo: 'em observação')
          .get();

      setState(() {
        _demandasEmObservacao = snapshot.docs.length;
      });
      
      print('📊 Demandas em observação: ${_demandasEmObservacao}');
    } catch (e) {
      print('❌ Erro ao verificar demandas em observação: $e');
    }
  }

  Future<void> _buscarDemandas({bool reset = false}) async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    if (reset) {
      _lastDocument = null;
      _demandas.clear();
      _hasMore = true;
    }

    Query query = _firestore
        .collection('demandas')
        .where('email', isEqualTo: _auth.currentUser?.email)
        .where('status', isEqualTo: _statusSelecionado)
        .orderBy('timestamp', descending: true)
        .limit(_limit);

    if (_lastDocument != null) {
      query = query.startAfterDocument(_lastDocument!);
    }

    final snapshot = await query.get();

    if (snapshot.docs.isNotEmpty) {
      _lastDocument = snapshot.docs.last;
      _demandas.addAll(snapshot.docs);
    }

    if (snapshot.docs.length < _limit) _hasMore = false;

    // Atualizar contagem após buscar demandas
    if (reset) {
      _verificarDemandasEmObservacao();
    }

    setState(() => _isLoading = false);
  }

  Future<void> _buscarPorId() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);
    _demandas.clear();

    final id = _idController.text.trim();
    if (id.isNotEmpty) {
      final snapshot = await _firestore
          .collection('demandas')
          .where('id_cliente', isEqualTo: id)
          .get();

      if (snapshot.docs.isNotEmpty) {
        _demandas.addAll(snapshot.docs);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma demanda encontrada com este ID')),
        );
      }
    }

    setState(() => _isLoading = false);
  }

  void _copiar(String texto) {
    Clipboard.setData(ClipboardData(text: texto));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copiado para a área de transferência')),
    );
  }

  Future<void> _alterarStatus(String id, String status) async {
    await _firestore.collection('demandas').doc(id).update({
      'status': status,
    });
    _buscarDemandas(reset: true);
    _verificarDemandasEmObservacao();
  }

  Future<void> _editarInformacao({
    required String demandaId,
    String? textoAtual,
  }) async {
    final controller = TextEditingController(text: textoAtual ?? '');

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Informações da Demanda'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Digite as informações...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              await _firestore
                  .collection('demandas')
                  .doc(demandaId)
                  .update({
                'informacoes': controller.text.trim(),
              });
              Navigator.pop(context);
              _buscarDemandas(reset: true);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  Widget _linhaCopiavel(String label, String valor) {
    return InkWell(
      onLongPress: () => _copiar(valor),
      child: Row(
        children: [
          Expanded(child: Text('$label: $valor')),
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () => _copiar(valor),
          ),
        ],
      ),
    );
  }

  Widget _buildObservationBanner() {
    if (_demandasEmObservacao == 0) return const SizedBox.shrink();
    
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.amber, Colors.orange],
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: InkWell(
        onTap: () {
          setState(() => _statusSelecionado = 'em observação');
          _buscarDemandas(reset: true);
        },
        child: Row(
          children: [
            const Icon(
              Icons.warning_amber,
              color: Colors.white,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Demandas em observação',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _demandasEmObservacao == 1
                        ? 'Você tem 1 demanda que requer sua atenção'
                        : 'Você tem $_demandasEmObservacao demandas que requerem sua atenção',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              color: Colors.white,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verificar Demandas'),
        backgroundColor: Colors.blueAccent,
        actions: [
          IconButton(
            tooltip: 'Recarregar demandas',
            icon: const Icon(Icons.refresh),
            onPressed: () => _buscarDemandas(reset: true),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => DemandasScreen()),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Banner de notificação - SIMPLES E DIRETO
            _buildObservationBanner(),
            
            DropdownButtonFormField<String>(
              value: _statusSelecionado,
              onChanged: (v) {
                setState(() => _statusSelecionado = v!);
                _buscarDemandas(reset: true);
              },
              decoration: const InputDecoration(
                labelText: 'Status',
                border: OutlineInputBorder(),
              ),
              items: _statusOpcoes
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
            ),
            const SizedBox(height: 16),

            // Campo para busca por ID
            TextField(
              controller: _idController,
              decoration: const InputDecoration(
                labelText: 'Buscar por ID',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _buscarPorId,
              child: const Text('Buscar'),
            ),
            const SizedBox(height: 16),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _buscarDemandas(reset: true),
                child: ListView.builder(
                  itemCount: _demandas.length,
                  itemBuilder: (context, index) {
                    final doc = _demandas[index];
                    final d = doc.data() as Map<String, dynamic>;

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      elevation: 4,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  d['tipo'],
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16),
                                ),
                                Chip(
                                  label: Text(d['status']),
                                  backgroundColor:
                                      _getStatusColor(d['status']),
                                ),
                              ],
                            ),

                            _linhaCopiavel('Empresa', d['empresa']),
                            _linhaCopiavel(
                                'Cliente', d['nome_cliente']),
                            _linhaCopiavel('ID', d['id_cliente']),

                            if (d['informacoes'] != null &&
                                d['informacoes'].toString().isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(top: 6),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.blue.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  d['informacoes'],
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w500),
                                ),
                              ),

                            if (d['observacao'] != null &&
                                d['observacao'].toString().isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(top: 8),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: Colors.amber.shade700),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.warning,
                                        color: Colors.orange),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        d['observacao'],
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.copy),
                                      onPressed: () =>
                                          _copiar(d['observacao']),
                                    ),
                                  ],
                                ),
                              ),

                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  icon: Icon(
                                    (d['informacoes'] != null &&
                                            d['informacoes']
                                                .toString()
                                                .isNotEmpty)
                                        ? Icons.edit
                                        : Icons.add,
                                  ),
                                  label: Text(
                                    (d['informacoes'] != null &&
                                            d['informacoes']
                                                .toString()
                                                .isNotEmpty)
                                        ? 'Editar informação'
                                        : 'Adicionar informação',
                                  ),
                                  onPressed: () =>
                                      _editarInformacao(
                                    demandaId: doc.id,
                                    textoAtual: d['informacoes'],
                                  ),
                                ),

                                if (d['status'] == 'pendente')
                                  TextButton(
                                    onPressed: () => _alterarStatus(
                                        doc.id, 'em observação'),
                                    child:
                                        const Text('Em observação'),
                                  ),

                                if (d['status'] == 'em observação')
                                  TextButton(
                                    onPressed: () => _alterarStatus(
                                        doc.id, 'pendente'),
                                    child: const Text(
                                        'Voltar p/ pendente'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(),
              ),

            if (_hasMore && !_isLoading)
              ElevatedButton(
                onPressed: _buscarDemandas,
                child: const Text('Carregar mais'),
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