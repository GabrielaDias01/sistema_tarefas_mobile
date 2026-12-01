import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../models/tarefa.dart';
import '../models/usuario.dart';
import '../services/database_service.dart';
import '../widgets/tarefa_card.dart';
import 'tarefa_form_page.dart';

const Color _corFundoTarefas = Color(0xFFC8BCE0);
const Color _corPrincipalRoxo = Color(0xFF6A22E5);
const Color _corDestaqueSuave = Color(0xFFB5A5D6);
const Color _corTextoEscuro = Color(0xFF1A1629);
const Color _corTextoSecundario = Color(0xFF4A4458);

const String _urlRealtimeDatabase =
    'https://sistema-tarefas-75a67-default-rtdb.firebaseio.com';

class TarefasPage extends StatefulWidget {
  final Usuario? usuario;

  const TarefasPage({super.key, this.usuario});

  @override
  State<TarefasPage> createState() => _TarefasPageState();
}

class _TarefasPageState extends State<TarefasPage> {
  final List<Tarefa> tarefas = [];
  bool carregando = true;
  bool _sincronizando = false;

  String? get _userId =>
      widget.usuario?.uid ??
      FirebaseAuth.instance.currentUser?.uid ??
      widget.usuario?.id?.toString();

  FirebaseDatabase get _database => FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: _urlRealtimeDatabase,
      );

  @override
  void initState() {
    super.initState();
    carregarTarefas();
  }

  Future<bool> _temInternet() async {
    final resultado = await Connectivity().checkConnectivity();
    return resultado.any((tipo) => tipo != ConnectivityResult.none);
  }

  Map<String, dynamic> _tarefaParaFirebaseMap(Tarefa tarefa) {
    return {
      'sync_id': tarefa.syncId,
      'user_id': tarefa.userId,
      'titulo': tarefa.titulo,
      'descricao': tarefa.descricao,
      'data': tarefa.data.toIso8601String(),
      'concluida': tarefa.concluida,
      'imagem': tarefa.imagem,
      'imagem_url': tarefa.imagemUrl,
      'atualizada_em': tarefa.atualizadaEm.toIso8601String(),
      'timestampMs': tarefa.atualizadaEm.millisecondsSinceEpoch,
      'excluida': tarefa.excluida,
    };
  }

  Tarefa? _tarefaDeFirebaseMap(dynamic rawKey, dynamic rawValue) {
    if (rawValue is! Map) return null;
    final map = Map<dynamic, dynamic>.from(rawValue);

    final syncId =
        (map['sync_id']?.toString().isNotEmpty == true)
            ? map['sync_id'].toString()
            : rawKey.toString();

    final titulo = map['titulo']?.toString() ?? 'Tarefa';
    final descricao = map['descricao']?.toString() ?? '';

    DateTime dataParsed;
    final rawData = map['data']?.toString();
    if (rawData != null && rawData.isNotEmpty) {
      dataParsed = DateTime.tryParse(rawData) ?? DateTime.now();
    } else {
      dataParsed = DateTime.now();
    }

    DateTime atualizadaParsed;
    final rawAtualizada = map['atualizada_em']?.toString();
    final rawTs = map['timestampMs'];
    if (rawAtualizada != null && rawAtualizada.isNotEmpty && DateTime.tryParse(rawAtualizada) != null) {
      atualizadaParsed = DateTime.parse(rawAtualizada);
    } else if (rawTs != null && int.tryParse(rawTs.toString()) != null) {
      atualizadaParsed =
          DateTime.fromMillisecondsSinceEpoch(int.parse(rawTs.toString()));
    } else {
      atualizadaParsed = DateTime.now();
    }

    final concluidaRaw = map['concluida'];
    final concluida = concluidaRaw is bool
        ? concluidaRaw
        : (concluidaRaw == 1 || concluidaRaw.toString() == 'true');

    final excluidaRaw = map['excluida'];
    final excluida = excluidaRaw is bool
        ? excluidaRaw
        : (excluidaRaw == 1 || excluidaRaw.toString() == 'true');

    return Tarefa(
      syncId: syncId,
      userId: map['user_id']?.toString() ?? _userId,
      titulo: titulo,
      descricao: descricao,
      data: dataParsed,
      concluida: concluida,
      imagem: map['imagem']?.toString(),
      imagemUrl: map['imagem_url']?.toString(),
      atualizadaEm: atualizadaParsed,
      excluida: excluida,
      statusSync: 'sincronizado',
    );
  }

  Future<void> _enviarTarefaParaFirebase(Tarefa tarefa) async {
    final uid = tarefa.userId ?? _userId;
    if (uid == null || uid.isEmpty || tarefa.syncId.isEmpty) return;

    tarefa.userId = uid;

    if (!await _temInternet()) return;

    try {
      final ref = _database.ref('tarefas/$uid/${tarefa.syncId}');
      await ref.set(_tarefaParaFirebaseMap(tarefa));
      await DatabaseService.instance.marcarTarefaComoSincronizada(tarefa.syncId);
    } catch (_) {
      // Mantém status_sync = 'pendente' no SQLite para tentar depois
    }
  }

  Future<void> _sincronizarComFirebase() async {
    final uid = _userId;
    if (uid == null || uid.isEmpty) return;
    if (!await _temInternet()) return;

    try {
      // 1. Envia alterações locais pendentes para o Firebase
      final pendentes =
          await DatabaseService.instance.listarTarefasPendentesSync(userId: uid);
      for (final pendente in pendentes) {
        pendente.userId = uid;
        final ref = _database.ref('tarefas/$uid/${pendente.syncId}');
        await ref.set(_tarefaParaFirebaseMap(pendente));
        await DatabaseService.instance
            .marcarTarefaComoSincronizada(pendente.syncId);
      }

      // 2. Baixa todas as tarefas do usuário na nuvem e mescla no SQLite
      final snapshot = await _database.ref('tarefas/$uid').get();
      if (snapshot.exists && snapshot.value is Map) {
        final mapaNuvem = Map<dynamic, dynamic>.from(snapshot.value as Map);
        for (final entry in mapaNuvem.entries) {
          final tarefaRemota = _tarefaDeFirebaseMap(entry.key, entry.value);
          if (tarefaRemota != null) {
            tarefaRemota.userId = uid;
            await DatabaseService.instance
                .upsertTarefaSincronizada(tarefaRemota);
          }
        }
      }
    } catch (_) {
      // Falha silenciosa para não bloquear a visualização offline do SQLite
    }
  }

  Future<void> _registrarHistoricoFirebase(Tarefa tarefa) async {
    final uid = tarefa.userId ?? _userId;
    if (uid == null || uid.isEmpty || tarefa.syncId.isEmpty) return;

    if (!await _temInternet()) return;

    try {
      final agora = DateTime.now();
      final ref = _database.ref('historico_tarefas/$uid/${tarefa.syncId}');

      await ref.set({
        'titulo': tarefa.titulo,
        'descricao': tarefa.descricao,
        'data': tarefa.data.toIso8601String(),
        'concluida': tarefa.concluida,
        'atualizada_em': agora.toIso8601String(),
        'timestampMs': agora.millisecondsSinceEpoch,
      });
    } catch (_) {
      // Ignora erro de rede ao registrar histórico
    }
  }

  Future<void> carregarTarefas({bool exibirCarregando = true}) async {
    if (exibirCarregando && mounted) {
      setState(() => carregando = true);
    }

    try {
      // Carrega o que já tem localmente primeiro para resposta rápida
      final listaLocal = await DatabaseService.instance.listarTarefas(
        userId: _userId,
      );
      if (mounted) {
        setState(() {
          tarefas
            ..clear()
            ..addAll(listaLocal);
        });
      }

      if (mounted) {
        setState(() => _sincronizando = true);
      }

      await _sincronizarComFirebase();

      final listaAtualizada = await DatabaseService.instance.listarTarefas(
        userId: _userId,
      );

      if (!mounted) return;
      setState(() {
        tarefas
          ..clear()
          ..addAll(listaAtualizada);
      });
    } finally {
      if (mounted) {
        setState(() {
          carregando = false;
          _sincronizando = false;
        });
      }
    }
  }

  Future<void> adicionarTarefa() async {
    final novaTarefa = await Navigator.push<Tarefa>(
      context,
      MaterialPageRoute(
        builder: (_) => const TarefaFormPage(),
      ),
    );

    if (novaTarefa != null) {
      novaTarefa.userId = _userId;
      await DatabaseService.instance.inserirTarefa(novaTarefa);
      await _enviarTarefaParaFirebase(novaTarefa);

      if (novaTarefa.concluida) {
        await _registrarHistoricoFirebase(novaTarefa);
      }

      await carregarTarefas(exibirCarregando: false);
    }
  }

  Future<void> editarTarefa(Tarefa tarefa) async {
    final tarefaEditada = await Navigator.push<Tarefa>(
      context,
      MaterialPageRoute(
        builder: (_) => TarefaFormPage(
          tarefa: tarefa,
        ),
      ),
    );

    if (tarefaEditada != null) {
      tarefaEditada.id = tarefa.id;
      tarefaEditada.syncId = tarefa.syncId;
      tarefaEditada.userId = tarefa.userId ?? _userId;

      await DatabaseService.instance.atualizarTarefa(tarefaEditada);
      await _enviarTarefaParaFirebase(tarefaEditada);

      if (tarefaEditada.concluida) {
        await _registrarHistoricoFirebase(tarefaEditada);
      }

      await carregarTarefas(exibirCarregando: false);
    }
  }

  void excluirTarefa(Tarefa tarefa) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Excluir tarefa',
            style: TextStyle(
              color: _corTextoEscuro,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: const Text(
            'Deseja realmente excluir esta tarefa?',
            style: TextStyle(color: _corTextoSecundario),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: _corTextoSecundario,
              ),
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);

                if (tarefa.id != null) {
                  await DatabaseService.instance.excluirTarefa(tarefa.id!);
                  final tarefaExcluida =
                      await DatabaseService.instance.buscarTarefaPorSyncId(
                    tarefa.syncId,
                  );
                  if (tarefaExcluida != null) {
                    await _enviarTarefaParaFirebase(tarefaExcluida);
                  }
                  await carregarTarefas(exibirCarregando: false);
                }
              },
              style: TextButton.styleFrom(
                foregroundColor: Colors.red.shade700,
              ),
              child: const Text(
                'Excluir',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> concluirTarefa(Tarefa tarefa) async {
    tarefa.concluida = !tarefa.concluida;

    if (tarefa.id != null) {
      await DatabaseService.instance.atualizarTarefa(tarefa);
      await _enviarTarefaParaFirebase(tarefa);

      if (tarefa.concluida) {
        await _registrarHistoricoFirebase(tarefa);
      }

      await carregarTarefas(exibirCarregando: false);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _corFundoTarefas,
      appBar: AppBar(
        title: const Text(
          'Minhas tarefas',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: _corTextoEscuro,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Sincronizar tarefas',
            onPressed: _sincronizando ? null : () => carregarTarefas(),
            icon: _sincronizando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _corPrincipalRoxo,
                    ),
                  )
                : const Icon(Icons.sync_rounded, color: _corPrincipalRoxo),
          ),
        ],
      ),
      body: carregando
          ? const Center(
              child: CircularProgressIndicator(
                color: _corPrincipalRoxo,
              ),
            )
          : tarefas.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: const BoxDecoration(
                            color: _corDestaqueSuave,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.task_alt_rounded,
                            size: 52,
                            color: _corPrincipalRoxo,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Nenhuma tarefa cadastrada.',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _corTextoEscuro,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Toque em "Nova tarefa" abaixo para começar.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: _corTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
                  itemCount: tarefas.length,
                  itemBuilder: (context, index) {
                    final tarefa = tarefas[index];

                    return TarefaCard(
                      tarefa: tarefa,
                      onEditar: () {
                        editarTarefa(tarefa);
                      },
                      onExcluir: () {
                        excluirTarefa(tarefa);
                      },
                      onConcluir: () {
                        concluirTarefa(tarefa);
                      },
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _corPrincipalRoxo,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        onPressed: adicionarTarefa,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Nova tarefa',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}