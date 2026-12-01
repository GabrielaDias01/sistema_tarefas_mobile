import 'dart:io';
import 'package:flutter/material.dart';
import '../models/tarefa.dart';

class TarefaCard extends StatelessWidget {
  final Tarefa tarefa;
  final VoidCallback onEditar;
  final VoidCallback onExcluir;
  final VoidCallback onConcluir;

  const TarefaCard({
    super.key,
    required this.tarefa,
    required this.onEditar,
    required this.onExcluir,
    required this.onConcluir,
  });

  String formatarData(DateTime data) {
    return '${data.day.toString().padLeft(2, '0')}/'
        '${data.month.toString().padLeft(2, '0')}/'
        '${data.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            if (tarefa.imagem != null &&
                tarefa.imagem!.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  File(tarefa.imagem!),
                  width: double.infinity,
                  height: 180,
                  fit: BoxFit.cover,
                ),
              ),

            if (tarefa.imagem != null &&
                tarefa.imagem!.isNotEmpty)
              const SizedBox(height: 12),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: tarefa.concluida,
                  onChanged: (_) => onConcluir(),
                ),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        tarefa.titulo,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          decoration: tarefa.concluida
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        tarefa.descricao,
                        style: const TextStyle(
                          color: Colors.grey,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 15,
                          ),
                          const SizedBox(width: 5),
                          Text(formatarData(tarefa.data)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const Divider(),

            Row(
              mainAxisAlignment:
                  MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onEditar,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar'),
                ),

                TextButton.icon(
                  onPressed: onExcluir,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Excluir'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}