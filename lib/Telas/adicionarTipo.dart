import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TiposPopup extends StatefulWidget {
  const TiposPopup({Key? key}) : super(key: key);

  @override
  State<TiposPopup> createState() => _TiposPopupState();
}

class _TiposPopupState extends State<TiposPopup> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _controller = TextEditingController();

  void _adicionarTipo() async {
    if (_controller.text.trim().isEmpty) return;

    await _firestore.collection('Tipo').add({
      'nome': _controller.text.trim(),
    });

    _controller.clear();
  }

  void _editarTipo(String id, String nomeAtual) async {
    final controller = TextEditingController(text: nomeAtual);

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Editar tipo'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Nome',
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
              await _firestore.collection('Tipo').doc(id).update({
                'nome': controller.text.trim(),
              });
              Navigator.pop(context);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  void _excluirTipo(String id) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Excluir tipo'),
        content: const Text('Deseja realmente excluir este tipo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      await _firestore.collection('Tipo').doc(id).delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Gerenciar Tipos'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            /// ADICIONAR
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      labelText: 'Novo tipo',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _adicionarTipo,
                  child: const Icon(Icons.add),
                ),
              ],
            ),

            const SizedBox(height: 12),

            /// LISTA
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestore.collection('Tipo').orderBy('nome').snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.data!.docs.isEmpty) {
                    return const Center(child: Text('Nenhum tipo cadastrado'));
                  }

                  return ListView.builder(
                    itemCount: snapshot.data!.docs.length,
                    itemBuilder: (_, i) {
                      final doc = snapshot.data!.docs[i];
                      final nome = doc['nome'];

                      return ListTile(
                        title: Text(nome),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () =>
                                  _editarTipo(doc.id, nome),
                            ),
                            IconButton(
                              icon:
                                  const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _excluirTipo(doc.id),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
