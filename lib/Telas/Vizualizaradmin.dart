import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'authenticacao.dart';
import 'adicionarTipo.dart';

class AdminDashboardScreen extends StatefulWidget {
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? _statusSelecionado = 'pendente';
  String? _atendenteSelecionado;
  String? _tipoSelecionado;
  String? _idBusca;
  final TextEditingController _idController = TextEditingController();

  final List<String> _statusOpcoes = ['pendente', 'em observação', 'concluída'];
  List<String> _usuarios = [];
  List<String> _tipos = [];

  final Map<String, bool> _salvandoObservacao = {};

  // Variáveis para paginação
  final ScrollController _scrollController = ScrollController();
  final int _pageSize = 15; // Quantidade de itens por página
  int _currentPage = 0;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMoreData = true;
  DocumentSnapshot? _lastDocument;
  
  // Cache de documentos
  List<DocumentSnapshot> _allDocuments = [];
  List<DocumentSnapshot> _filteredDocuments = [];
  List<DocumentSnapshot> _visibleDocuments = [];

  @override
  void initState() {
    super.initState();
    _carregarUsuarios();
    _carregarTipos();
    _loadInitialData();
    
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregarUsuarios() async {
    try {
      final snap = await _firestore.collection('usuarios').get();
      setState(() {
        _usuarios = snap.docs.map((d) => d['nome'].toString()).toList();
      });
    } catch (e) {
      print('❌ Erro ao carregar usuários: $e');
    }
  }

  Future<void> _carregarTipos() async {
    try {
      final snap = await _firestore.collection('Tipo').get();
      setState(() {
        _tipos = snap.docs.map((d) => d['nome'].toString()).toList();
      });
    } catch (e) {
      print('❌ Erro ao carregar tipos: $e');
    }
  }

  Future<void> _loadInitialData({bool reset = true}) async {
    if (_isLoading) return;
    
    setState(() {
      _isLoading = true;
      if (reset) {
        _allDocuments.clear();
        _filteredDocuments.clear();
        _visibleDocuments.clear();
        _currentPage = 0;
        _lastDocument = null;
        _hasMoreData = true;
      }
    });

    try {
      Query query = _firestore
          .collection('demandas')
          .orderBy('timestamp', descending: true)
          .limit(_pageSize * 3); // Carrega mais inicialmente

      // Aplicar filtro de status se existir (apenas no Firestore)
      if (_statusSelecionado != null && _statusSelecionado!.isNotEmpty) {
        query = query.where('status', isEqualTo: _statusSelecionado);
      }

      // Se temos um último documento, começar a partir dele
      if (_lastDocument != null && !reset) {
        query = query.startAfterDocument(_lastDocument!);
      }

      final querySnapshot = await query.get();
      
      if (querySnapshot.docs.isNotEmpty) {
        setState(() {
          _allDocuments.addAll(querySnapshot.docs);
          _lastDocument = querySnapshot.docs.last;
          
          // Aplicar filtros locais
          _applyLocalFilters();
          
          // Atualizar documentos visíveis
          _updateVisibleDocuments();
          
          _hasMoreData = querySnapshot.docs.length >= _pageSize;
        });
      } else {
        setState(() {
          _hasMoreData = false;
        });
      }
    } catch (e) {
      print('❌ Erro ao carregar dados: $e');
    } finally {
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  void _applyLocalFilters() {
    List<DocumentSnapshot> filtrados = List.from(_allDocuments);
    
    if (_atendenteSelecionado != null && _atendenteSelecionado!.isNotEmpty) {
      filtrados = filtrados.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return data['atendente'] == _atendenteSelecionado;
      }).toList();
    }
    
    if (_tipoSelecionado != null && _tipoSelecionado!.isNotEmpty) {
      filtrados = filtrados.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return data['tipo'] == _tipoSelecionado;
      }).toList();
    }
    
    if (_idBusca != null && _idBusca!.isNotEmpty) {
      filtrados = filtrados.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return data['id_cliente'] == _idBusca;
      }).toList();
    }
    
    _filteredDocuments = filtrados;
  }

  void _updateVisibleDocuments() {
    final startIndex = _currentPage * _pageSize;
    final endIndex = startIndex + _pageSize;
    
    if (startIndex < _filteredDocuments.length) {
      _visibleDocuments = _filteredDocuments.sublist(
        startIndex,
        endIndex < _filteredDocuments.length ? endIndex : _filteredDocuments.length
      );
    } else {
      _visibleDocuments = [];
    }
  }

  void _loadMoreData() {
    if (_isLoadingMore || !_hasMoreData) return;
    
    // Se ainda temos dados filtrados para mostrar
    if ((_currentPage + 1) * _pageSize < _filteredDocuments.length) {
      setState(() {
        _currentPage++;
        _updateVisibleDocuments();
      });
      return;
    }
    
    // Se precisamos buscar mais dados do Firestore
    if (_allDocuments.length >= (_currentPage + 1) * _pageSize) {
      // Já temos dados no cache, apenas mostrar mais
      setState(() {
        _currentPage++;
        _updateVisibleDocuments();
      });
    } else {
      // Precisamos buscar mais dados do Firestore
      _loadMoreFromFirestore();
    }
  }

  Future<void> _loadMoreFromFirestore() async {
    if (_isLoadingMore || !_hasMoreData) return;
    
    setState(() {
      _isLoadingMore = true;
    });
    
    try {
      Query query = _firestore
          .collection('demandas')
          .orderBy('timestamp', descending: true)
          .startAfterDocument(_lastDocument!)
          .limit(_pageSize);

      if (_statusSelecionado != null && _statusSelecionado!.isNotEmpty) {
        query = query.where('status', isEqualTo: _statusSelecionado);
      }

      final querySnapshot = await query.get();
      
      if (querySnapshot.docs.isNotEmpty) {
        setState(() {
          _allDocuments.addAll(querySnapshot.docs);
          _lastDocument = querySnapshot.docs.last;
          
          _applyLocalFilters();
          _currentPage++;
          _updateVisibleDocuments();
          
          _hasMoreData = querySnapshot.docs.length >= _pageSize;
        });
      } else {
        setState(() {
          _hasMoreData = false;
        });
      }
    } catch (e) {
      print('❌ Erro ao carregar mais dados: $e');
    } finally {
      setState(() {
        _isLoadingMore = false;
      });
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= 
        _scrollController.position.maxScrollExtent - 200) {
      _loadMoreData();
    }
  }

  Future<void> _refreshData() async {
    await _loadInitialData(reset: true);
  }

  Future<void> _applyFilters() async {
    setState(() {
      _currentPage = 0;
      _allDocuments.clear();
      _filteredDocuments.clear();
      _visibleDocuments.clear();
      _lastDocument = null;
      _hasMoreData = true;
    });
    
    await _loadInitialData(reset: true);
  }

  Future<void> _alterarStatus(
      String id, String status, String observacao) async {
    try {
      await _firestore.collection('demandas').doc(id).update({
        'status': status,
        'observacao': observacao,
      });
      
      // Atualizar cache local
      final index = _allDocuments.indexWhere((doc) => doc.id == id);
      if (index != -1) {
        final data = _allDocuments[index].data() as Map<String, dynamic>;
        data['status'] = status;
        data['observacao'] = observacao;
        
        // Reaplicar filtros se necessário
        if (_statusSelecionado != status) {
          _applyLocalFilters();
          _updateVisibleDocuments();
        }
      }
    } catch (e) {
      print('❌ Erro ao alterar status: $e');
    }
  }

  Future<void> _salvarObservacao(String id, String observacao) async {
    setState(() {
      _salvandoObservacao[id] = true;
    });

    try {
      await _firestore.collection('demandas').doc(id).update({
        'observacao': observacao,
      });
      
      final index = _allDocuments.indexWhere((doc) => doc.id == id);
      if (index != -1) {
        final data = _allDocuments[index].data() as Map<String, dynamic>;
        data['observacao'] = observacao;
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Observação salva com sucesso!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao salvar observação: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _salvandoObservacao.remove(id);
      });
    }
  }

  void abrirPopupTipos(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const TiposPopup(),
    );
  }

  Future<void> _excluirDemanda(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Excluir demanda'),
        content: const Text('Tem certeza que deseja excluir esta demanda?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar')
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _firestore.collection('demandas').doc(id).delete();
        
        setState(() {
          _allDocuments.removeWhere((doc) => doc.id == id);
          _applyLocalFilters();
          _updateVisibleDocuments();
        });
      } catch (e) {
        print('❌ Erro ao excluir demanda: $e');
      }
    }
  }

  void _copiar(String texto) {
    Clipboard.setData(ClipboardData(text: texto));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copiado')),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'pendente': return Colors.orange;
      case 'em observação': return Colors.amber;
      case 'concluída': return Colors.green;
      default: return Colors.grey;
    }
  }

  Widget _resumoCard(
      String titulo, int total, Color cor, String statusFiltro) {
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _statusSelecionado = statusFiltro;
          });
          _applyFilters();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6)],
          ),
          child: Column(
            children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(
                '$total',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: cor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text('Painel Administrativo'),
        backgroundColor: Colors.blueAccent,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => abrirPopupTipos(context),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await _auth.signOut();
              Navigator.pushReplacement(
                context, 
                MaterialPageRoute(builder: (_) => AuthScreen())
              );
            },
          )
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore.collection('demandas').snapshots(),
        builder: (context, resumoSnap) {
          if (!resumoSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = resumoSnap.data!.docs;
          final pend = docs.where((d) => d['status'] == 'pendente').length;
          final obs = docs.where((d) => d['status'] == 'em observação').length;
          final conc = docs.where((d) => d['status'] == 'concluída').length;

          return Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    _resumoCard('Pendentes', pend, Colors.orange, 'pendente'),
                    _resumoCard('Em observação', obs, Colors.amber, 'em observação'),
                    _resumoCard('Concluídas', conc, Colors.green, 'concluída'),
                  ],
                ),
                const SizedBox(height: 14),
                _buildFiltros(),
                const SizedBox(height: 10),
                Expanded(
                  child: _isLoading && _visibleDocuments.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : _filteredDocuments.isEmpty
                          ? _buildEmptyState()
                          : RefreshIndicator(
                              onRefresh: _refreshData,
                              child: ListView.builder(
                                controller: _scrollController,
                                itemCount: _visibleDocuments.length + 
                                          (_hasMoreData || _isLoadingMore ? 1 : 0),
                                itemBuilder: (context, index) {
                                  if (index >= _visibleDocuments.length) {
                                    return _buildLoadingIndicator();
                                  }
                                  
                                  return _buildDemandaItem(_visibleDocuments[index]);
                                },
                              ),
                            ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return RefreshIndicator(
      onRefresh: _refreshData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.search_off,
                  size: 80,
                  color: Colors.grey,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Nenhuma demanda encontrada',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _buildFilterMessage(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 20),
                if (_atendenteSelecionado != null || 
                    _tipoSelecionado != null || 
                    _idBusca != null)
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _atendenteSelecionado = null;
                        _tipoSelecionado = null;
                        _idBusca = null;
                        _idController.clear();
                      });
                      _applyFilters();
                    },
                    child: const Text('Limpar filtros'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _buildFilterMessage() {
    List<String> filters = [];
    
    if (_statusSelecionado != null && _statusSelecionado!.isNotEmpty) {
      filters.add('Status: $_statusSelecionado');
    }
    if (_atendenteSelecionado != null && _atendenteSelecionado!.isNotEmpty) {
      filters.add('Atendente: $_atendenteSelecionado');
    }
    if (_tipoSelecionado != null && _tipoSelecionado!.isNotEmpty) {
      filters.add('Tipo: $_tipoSelecionado');
    }
    if (_idBusca != null && _idBusca!.isNotEmpty) {
      filters.add('ID: $_idBusca');
    }
    
    if (filters.isEmpty) return 'Não há demandas cadastradas.';
    
    return 'Não foram encontradas demandas com os filtros:\n${filters.join(', ')}';
  }

  Widget _buildLoadingIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: const Center(
        child: CircularProgressIndicator(),
      ),
    );
  }

  Widget _buildDemandaItem(DocumentSnapshot d) {
    final data = d.data() as Map<String, dynamic>;
    final obsController = TextEditingController(
      text: data['observacao'] ?? ''
    );
    final isSalvando = _salvandoObservacao[d.id] == true;

    return Card(
      elevation: 3,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  data['tipo'] ?? 'Sem tipo',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _excluirDemanda(d.id),
                    ),
                    Chip(
                      label: Text(data['status'] ?? ''),
                      backgroundColor: _statusColor(data['status'] ?? ''),
                    ),
                  ],
                )
              ],
            ),
            const Divider(),
            if (data['atendente'] != null && data['atendente'].toString().isNotEmpty)
              _linhaCopiavel('Atendente', data['atendente'].toString()),
            if (data['empresa'] != null)
              _linhaCopiavel('Empresa', data['empresa'].toString()),
            if (data['nome_cliente'] != null)
              _linhaCopiavel('Cliente', data['nome_cliente'].toString()),
            if (data['id_cliente'] != null)
              _linhaCopiavel('ID Cliente', data['id_cliente'].toString()),
            if (data['informacoes'] != null && data['informacoes'].toString().isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  data['informacoes'].toString(),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              'Observação:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: obsController,
                    decoration: const InputDecoration(
                      hintText: 'Digite uma observação...',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    maxLines: 3,
                    minLines: 1,
                  ),
                ),
                const SizedBox(width: 8),
                isSalvando
                    ? const Padding(
                        padding: EdgeInsets.all(8.0),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : ElevatedButton.icon(
                        onPressed: () {
                          if (obsController.text.trim().isNotEmpty) {
                            _salvarObservacao(d.id, obsController.text.trim());
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Digite uma observação antes de salvar'),
                                backgroundColor: Colors.orange,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.save, size: 18),
                        label: const Text('Salvar'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                        ),
                      ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButton<String>(
              value: data['status'] ?? 'pendente',
              isExpanded: true,
              items: _statusOpcoes
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (novo) {
                if (novo != null) {
                  _alterarStatus(d.id, novo, obsController.text.trim());
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _linhaCopiavel(String label, String valor) {
    return InkWell(
      onTap: () => _copiar(valor),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '$label: $valor',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.copy, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildFiltros() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6)],
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          DropdownButton<String>(
            hint: const Text('Status'),
            value: _statusSelecionado,
            items: _statusOpcoes
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
            onChanged: (v) {
              setState(() => _statusSelecionado = v);
              _applyFilters();
            },
          ),
          DropdownButton<String>(
            hint: const Text('Atendente'),
            value: _atendenteSelecionado,
            items: _usuarios
                .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                .toList(),
            onChanged: (v) {
              setState(() => _atendenteSelecionado = v);
              _applyFilters();
            },
          ),
          DropdownButton<String>(
            hint: const Text('Tipo'),
            value: _tipoSelecionado,
            items: _tipos
                .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                .toList(),
            onChanged: (v) {
              setState(() => _tipoSelecionado = v);
              _applyFilters();
            },
          ),
          SizedBox(
            width: 220,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _idController,
                    decoration: const InputDecoration(
                      labelText: 'Buscar por ID Cliente',
                      border: OutlineInputBorder(),
                      hintText: 'Digite o ID...',
                    ),
                    onSubmitted: (value) {
                      setState(() {
                        _idBusca = value.trim().isEmpty ? null : value.trim();
                      });
                      _applyFilters();
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () {
                    setState(() {
                      _idBusca = _idController.text.trim().isEmpty 
                          ? null 
                          : _idController.text.trim();
                    });
                    _applyFilters();
                  },
                ),
                if (_idBusca != null && _idBusca!.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      setState(() {
                        _idBusca = null;
                        _idController.clear();
                      });
                      _applyFilters();
                    },
                  ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () {
              setState(() {
                _statusSelecionado = 'pendente';
                _atendenteSelecionado = null;
                _tipoSelecionado = null;
                _idBusca = null;
                _idController.clear();
              });
              _applyFilters();
            },
            icon: const Icon(Icons.clear_all),
            label: const Text('Limpar filtros'),
          ),
        ],
      ),
    );
  }
}