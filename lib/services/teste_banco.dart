
import '../models/tarefa.dart';
import 'database_service.dart';

Future<void> testarBanco() async {
  final banco = DatabaseService.instance;

  // CREATE: cria uma tarefa
  final tarefa = Tarefa(
    titulo: 'Estudar Flutter',
    descricao: 'Estudar banco de dados SQLite',
    data: DateTime.now(),
  );

  final id = await banco.inserirTarefa(tarefa);

  print('Tarefa cadastrada. ID: $id');

  // READ: consulta as tarefas
  final tarefas = await banco.listarTarefas();

  for (final item in tarefas) {
    print('Título: ${item.titulo}');
    print('Descrição: ${item.descricao}');
  }

  // UPDATE: altera a tarefa
  final tarefaSalva = await banco.buscarTarefa(id);

  if (tarefaSalva != null) {
    tarefaSalva.titulo = 'Estudar Flutter e SQLite';

    await banco.atualizarTarefa(tarefaSalva);

    print('Tarefa atualizada!');
  }

  // DELETE: marca como excluída
  await banco.excluirTarefa(id);

  print('Tarefa excluída!');
}
