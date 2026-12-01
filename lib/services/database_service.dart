import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/tarefa.dart';
import '../models/usuario.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._init();

  static Database? _database;

  DatabaseService._init();

  // Abre o banco
  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDB('sistema_tarefas.db');

    return _database!;
  }

  // Inicializa o arquivo do banco
  Future<Database> _initDB(String fileName) async {
    final caminho = await getDatabasesPath();
    final caminhoCompleto = join(caminho, fileName);

    return await openDatabase(
      caminhoCompleto,
      version: 3,
      onCreate: _criarBanco,
      onUpgrade: _atualizarBanco,
    );
  }

  Future<void> _criarTabelaUsuarios(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS usuarios (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uid TEXT,
        nome TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        senha TEXT NOT NULL
      )
    ''');
  }

  Future<void> _criarTabelaTarefas(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS tarefas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sync_id TEXT NOT NULL UNIQUE,
        user_id TEXT,
        titulo TEXT NOT NULL,
        descricao TEXT,
        data TEXT NOT NULL,
        concluida INTEGER NOT NULL DEFAULT 0,
        imagem TEXT,
        imagem_url TEXT,
        atualizada_em TEXT NOT NULL,
        excluida INTEGER NOT NULL DEFAULT 0,
        status_sync TEXT NOT NULL DEFAULT 'pendente'
      )
    ''');
  }

  // Cria as tabelas na primeira instalação
  Future<void> _criarBanco(Database db, int version) async {
    await _criarTabelaUsuarios(db);
    await _criarTabelaTarefas(db);
  }

  // Atualiza bancos antigos para a versão 3
  Future<void> _atualizarBanco(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _criarTabelaUsuarios(db);
    }
    if (oldVersion < 3) {
      try {
        await db.execute('ALTER TABLE usuarios ADD COLUMN uid TEXT');
      } catch (_) {
        // Ignora se a coluna já existir
      }
    }
  }

  // ==================== USUÁRIOS ====================

  /*Busca por email*/
  Future<Usuario?> buscarUsuarioPorEmail(String email) async {
    final db = await database;
    final emailNormalizado = email.trim().toLowerCase();

    final resultado = await db.query(
      'usuarios',
      where: 'LOWER(email) = ?',
      whereArgs: [emailNormalizado],
      limit: 1,
    );

    if (resultado.isEmpty) {
      return null;
    }

    return Usuario.fromMap(resultado.first);
  }

  /*Salva ou atualiza no SQLite local um usuário autenticado/cadastrado no Firebase*/
  Future<Usuario> salvarOuAtualizarUsuarioLocal({
    required String nome,
    required String email,
    String senha = '',
    String? uid,
  }) async {
    final db = await database;
    final emailNormalizado = email.trim().toLowerCase();
    final nomeLimpo = nome.trim().isEmpty ? 'Usuário' : nome.trim();

    final existente = await buscarUsuarioPorEmail(emailNormalizado);

    if (existente != null && existente.id != null) {
      final uidFinal = uid ?? existente.uid;
      final senhaFinal = senha.isNotEmpty ? senha : existente.senha;

      await db.update(
        'usuarios',
        {
          'uid': uidFinal,
          'nome': nomeLimpo,
          'senha': senhaFinal,
        },
        where: 'id = ?',
        whereArgs: [existente.id],
      );

      return Usuario(
        id: existente.id,
        uid: uidFinal,
        nome: nomeLimpo,
        email: emailNormalizado,
        senha: senhaFinal,
      );
    }

    final id = await db.insert('usuarios', {
      'uid': uid,
      'nome': nomeLimpo,
      'email': emailNormalizado,
      'senha': senha,
    });

    return Usuario(
      id: id,
      uid: uid,
      nome: nomeLimpo,
      email: emailNormalizado,
      senha: senha,
    );
  }

  /*Cadastro*/
  Future<Usuario?> cadastrarUsuario({
    required String nome,
    required String email,
    required String senha,
    String? uid,
  }) async {
    final emailNormalizado = email.trim().toLowerCase();
    final nomeLimpo = nome.trim();

    final existente = await buscarUsuarioPorEmail(emailNormalizado);
    if (existente != null) {
      return null;
    }

    final db = await database;
    final id = await db.insert('usuarios', {
      'uid': uid,
      'nome': nomeLimpo.isEmpty ? 'Usuário' : nomeLimpo,
      'email': emailNormalizado,
      'senha': senha,
    });

    return Usuario(
      id: id,
      uid: uid,
      nome: nomeLimpo.isEmpty ? 'Usuário' : nomeLimpo,
      email: emailNormalizado,
      senha: senha,
    );
  }

  /*autenticação offline (fallback no SQLite)*/
  Future<Usuario?> autenticarUsuario({
    required String email,
    required String senha,
  }) async {
    final usuario = await buscarUsuarioPorEmail(email);
    if (usuario == null) {
      return null;
    }

    if (usuario.senha != senha) {
      return null;
    }

    return usuario;
  }

  /*Atualizar nome*/
  Future<int> atualizarNomeUsuario({
    required int id,
    required String nome,
  }) async {
    final nomeLimpo = nome.trim();
    if (nomeLimpo.isEmpty) {
      return 0;
    }

    final db = await database;
    return await db.update(
      'usuarios',
      {'nome': nomeLimpo},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ==================== TAREFAS ====================

  // CREATE: cadastra uma tarefa
  Future<int> inserirTarefa(Tarefa tarefa) async {
    final db = await database;

    tarefa.atualizadaEm = DateTime.now();
    tarefa.statusSync = 'pendente';

    return await db.insert(
      'tarefas',
      tarefa.toMap(),
    );
  }

  // READ: consulta as tarefas
  Future<List<Tarefa>> listarTarefas({String? userId}) async {
    final db = await database;

    final List resultado;

    if (userId != null) {
      resultado = await db.query(
        'tarefas',
        where: 'user_id = ? AND excluida = ?',
        whereArgs: [userId, 0],
        orderBy: 'data ASC',
      );
    } else {
      resultado = await db.query(
        'tarefas',
        where: 'user_id IS NULL AND excluida = ?',
        whereArgs: [0],
        orderBy: 'data ASC',
      );
    }

    return resultado.map((map) => Tarefa.fromMap(map)).toList();
  }

  // READ: consulta uma tarefa pelo ID local
  Future<Tarefa?> buscarTarefa(int id) async {
    final db = await database;

    final resultado = await db.query(
      'tarefas',
      where: 'id = ? AND excluida = ?',
      whereArgs: [id, 0],
      limit: 1,
    );

    if (resultado.isEmpty) {
      return null;
    }

    return Tarefa.fromMap(resultado.first);
  }

  // READ: consulta uma tarefa pelo sync_id (incluindo excluídas)
  Future<Tarefa?> buscarTarefaPorSyncId(String syncId) async {
    final db = await database;

    final resultado = await db.query(
      'tarefas',
      where: 'sync_id = ?',
      whereArgs: [syncId],
      limit: 1,
    );

    if (resultado.isEmpty) {
      return null;
    }

    return Tarefa.fromMap(resultado.first);
  }

  // UPDATE: atualiza uma tarefa
  Future<int> atualizarTarefa(Tarefa tarefa) async {
    if (tarefa.id == null) {
      throw ArgumentError('A tarefa precisa ter um ID para ser atualizada.');
    }

    final db = await database;

    tarefa.atualizadaEm = DateTime.now();
    tarefa.statusSync = 'pendente';

    return await db.update(
      'tarefas',
      tarefa.toMap(),
      where: 'id = ?',
      whereArgs: [tarefa.id],
    );
  }

  // DELETE: marca a tarefa como excluída
  Future<int> excluirTarefa(int id) async {
    final db = await database;

    return await db.update(
      'tarefas',
      {
        'excluida': 1,
        'atualizada_em': DateTime.now().toIso8601String(),
        'status_sync': 'pendente',
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ==================== SINCRONIZAÇÃO ====================

  Future<List<Tarefa>> listarTarefasPendentesSync({String? userId}) async {
    final db = await database;

    final List resultado;
    if (userId != null) {
      resultado = await db.query(
        'tarefas',
        where: 'user_id = ? AND status_sync = ?',
        whereArgs: [userId, 'pendente'],
      );
    } else {
      resultado = await db.query(
        'tarefas',
        where: 'user_id IS NULL AND status_sync = ?',
        whereArgs: ['pendente'],
      );
    }

    return resultado.map((map) => Tarefa.fromMap(map)).toList();
  }

  Future<void> marcarTarefaComoSincronizada(String syncId) async {
    final db = await database;
    await db.update(
      'tarefas',
      {'status_sync': 'sincronizado'},
      where: 'sync_id = ?',
      whereArgs: [syncId],
    );
  }

  Future<void> upsertTarefaSincronizada(Tarefa tarefaRemota) async {
    final db = await database;
    final local = await buscarTarefaPorSyncId(tarefaRemota.syncId);

    tarefaRemota.statusSync = 'sincronizado';

    if (local == null) {
      await db.insert(
        'tarefas',
        tarefaRemota.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return;
    }

    // Se a versão local tiver alteração pendente e for mais recente que a remota, mantém a local
    if (local.statusSync == 'pendente' &&
        local.atualizadaEm.isAfter(tarefaRemota.atualizadaEm)) {
      return;
    }

    // Se a versão remota for mais recente ou igual, atualiza o registro local
    if (!tarefaRemota.atualizadaEm.isBefore(local.atualizadaEm)) {
      final mapa = tarefaRemota.toMap();
      mapa['id'] = local.id;
      await db.update(
        'tarefas',
        mapa,
        where: 'id = ?',
        whereArgs: [local.id],
      );
    }
  }
}