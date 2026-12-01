
import 'package:uuid/uuid.dart';

class Tarefa {
  int? id;
  String syncId;
  String? userId;
  String titulo;
  String descricao;
  DateTime data;
  bool concluida;
  String? imagem;
  String? imagemUrl;
  DateTime atualizadaEm;
  bool excluida;
  String statusSync;

  Tarefa({
    this.id,
    String? syncId,
    this.userId,
    required this.titulo,
    required this.descricao,
    required this.data,
    this.concluida = false,
    this.imagem,
    this.imagemUrl,
    DateTime? atualizadaEm,
    this.excluida = false,
    this.statusSync = 'pendente',
  })  : syncId = syncId ?? const Uuid().v4(),
        atualizadaEm = atualizadaEm ?? DateTime.now();

  // Converte os dados do SQLite para um objeto Tarefa
  factory Tarefa.fromMap(Map<String, dynamic> map) {
    return Tarefa(
      id: map['id'] as int?,
      syncId: map['sync_id'] as String,
      userId: map['user_id'] as String?,
      titulo: map['titulo'] as String,
      descricao: map['descricao'] as String? ?? '',
      data: DateTime.parse(map['data'] as String),
      concluida: (map['concluida'] as int) == 1,
      imagem: map['imagem'] as String?,
      imagemUrl: map['imagem_url'] as String?,
      atualizadaEm: DateTime.parse(map['atualizada_em'] as String),
      excluida: (map['excluida'] as int) == 1,
      statusSync: map['status_sync'] as String? ?? 'pendente',
    );
  }

  // Converte o objeto Tarefa para um mapa que o SQLite entende
  Map<String, dynamic> toMap() {
    return {
      'sync_id': syncId,
      'user_id': userId,
      'titulo': titulo,
      'descricao': descricao,
      'data': data.toIso8601String(),
      'concluida': concluida ? 1 : 0,
      'imagem': imagem,
      'imagem_url': imagemUrl,
      'atualizada_em': atualizadaEm.toIso8601String(),
      'excluida': excluida ? 1 : 0,
      'status_sync': statusSync,
    };
  }
}
