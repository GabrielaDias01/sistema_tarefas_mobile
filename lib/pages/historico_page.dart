import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../models/usuario.dart';

const Color _corFundoHistorico = Color(0xFFC8BCE0);
const Color _corPrincipalRoxo = Color(0xFF6A22E5);
const Color _corDestaqueSuave = Color(0xFFB5A5D6);
const Color _corTextoEscuro = Color(0xFF1A1629);
const Color _corTextoSecundario = Color(0xFF4A4458);

const String _urlRealtimeDatabase =
    'https://sistema-tarefas-75a67-default-rtdb.firebaseio.com';

enum PeriodoHistorico {
  seteDias('Últimos 7 dias', 7),
  trintaDias('Últimos 30 dias', 30),
  tudo('Tudo', null);

  final String rotulo;
  final int? dias;
  const PeriodoHistorico(this.rotulo, this.dias);
}

class HistoricoPage extends StatefulWidget {
  final Usuario usuario;

  const HistoricoPage({super.key, required this.usuario});

  @override
  State<HistoricoPage> createState() => _HistoricoPageState();
}

class _HistoricoPageState extends State<HistoricoPage> {
  PeriodoHistorico _periodoSelecionado = PeriodoHistorico.seteDias;
  bool _carregando = false;
  String? _mensagemErro;
  List _historicoTarefas = [];

  late final FirebaseDatabase _database = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: _urlRealtimeDatabase,
  );

  @override
  void initState() {
    super.initState();
    _carregarHistorico();
  }

  String _formatarData(int timestampMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final dia = dt.day.toString().padLeft(2, '0');
    final mes = dt.month.toString().padLeft(2, '0');
    final ano = dt.year.toString();
    final hora = dt.hour.toString().padLeft(2, '0');
    final minuto = dt.minute.toString().padLeft(2, '0');
    return '$dia/$mes/$ano às $hora:$minuto';
  }

  int? _extrairTimestampMs(Map<dynamic, dynamic> map) {
    final timestampRaw = map['timestampMs'];
    if (timestampRaw is int) return timestampRaw;
    if (timestampRaw != null) {
      final parsedInt = int.tryParse(timestampRaw.toString());
      if (parsedInt != null) return parsedInt;
    }

    for (final chave in ['atualizada_em', 'data']) {
      final rawData = map[chave]?.toString();
      if (rawData != null && rawData.isNotEmpty) {
        final dt = DateTime.tryParse(rawData);
        if (dt != null) return dt.millisecondsSinceEpoch;
      }
    }

    return null;
  }

  Future<void> _carregarHistorico() async {
    final String usuarioIdStr = widget.usuario.uid ??
        FirebaseAuth.instance.currentUser?.uid ??
        widget.usuario.id.toString();

    setState(() {
      _carregando = true;
      _mensagemErro = null;
    });

    try {
      final ref = _database.ref('historico_tarefas').child(usuarioIdStr);
      final snapshot = await ref.get();

      final List itens = [];

      if (snapshot.exists && snapshot.value != null) {
        final agoraMs = DateTime.now().millisecondsSinceEpoch;
        final limiteMs = _periodoSelecionado.dias != null
            ? agoraMs - Duration(days: _periodoSelecionado.dias!).inMilliseconds
            : null;

        final rawValue = snapshot.value;
        if (rawValue is Map) {
          rawValue.forEach((key, value) {
            if (value is Map) {
              final map = Map<dynamic, dynamic>.from(value);
              final int? timestampMs = _extrairTimestampMs(map);

              final dentroDoPeriodo = limiteMs == null ||
                  (timestampMs != null && timestampMs >= limiteMs);

              if (dentroDoPeriodo) {
                final dataSalva = map['data']?.toString();
                final dataFormatada = timestampMs != null
                    ? _formatarData(timestampMs)
                    : ((dataSalva != null && dataSalva.isNotEmpty)
                        ? dataSalva
                        : '');

                itens.add({
                  'id': key.toString(),
                  'titulo': map['titulo']?.toString() ?? 'Tarefa',
                  'data': dataFormatada,
                  'timestampMs': timestampMs ?? 0,
                });
              }
            }
          });
        }

        itens.sort(
          (a, b) =>
              (b['timestampMs'] as int).compareTo(a['timestampMs'] as int),
        );
      }

      if (!mounted) return;
      setState(() {
        _historicoTarefas = itens;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _mensagemErro = 'Não foi possível carregar o histórico: $e';
        _carregando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _corFundoHistorico,
      appBar: AppBar(
        title: const Text(
          'Histórico de Tarefas',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: _corTextoEscuro,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Atualizar histórico',
            onPressed: _carregando ? null : _carregarHistorico,
            icon: const Icon(Icons.refresh_rounded, color: _corPrincipalRoxo),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Row(
                children: PeriodoHistorico.values.map((periodo) {
                  final selecionado = _periodoSelecionado == periodo;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        periodo.rotulo,
                        style: TextStyle(
                          color: selecionado ? Colors.white : _corTextoEscuro,
                          fontWeight: selecionado
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                      ),
                      selected: selecionado,
                      selectedColor: _corPrincipalRoxo,
                      backgroundColor: Colors.white.withValues(alpha: 0.85),
                      checkmarkColor: Colors.white,
                      side: BorderSide(
                        color: selecionado
                            ? _corPrincipalRoxo
                            : _corPrincipalRoxo.withValues(alpha: 0.25),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      onSelected: _carregando
                          ? null
                          : (valor) {
                              if (valor) {
                                setState(() {
                                  _periodoSelecionado = periodo;
                                });
                                _carregarHistorico();
                              }
                            },
                    ),
                  );
                }).toList(),
              ),
            ),
            Divider(
              height: 1,
              color: _corTextoSecundario.withValues(alpha: 0.22),
            ),
            Expanded(child: _construirCorpo()),
          ],
        ),
      ),
    );
  }

  Widget _construirCorpo() {
    if (_carregando) {
      return const Center(
        child: CircularProgressIndicator(color: _corPrincipalRoxo),
      );
    }

    if (_mensagemErro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 40,
                  color: Colors.red.shade700,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _mensagemErro!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _corTextoEscuro, fontSize: 15),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _corPrincipalRoxo,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _carregarHistorico,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text(
                  'Tentar novamente',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_historicoTarefas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: _corDestaqueSuave,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.history_rounded,
                  size: 48,
                  color: _corPrincipalRoxo,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Nenhuma tarefa encontrada em "${_periodoSelecionado.rotulo}"',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: _corTextoEscuro,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Assim que a sincronização com o Firebase estiver ativa, suas tarefas antigas em nuvem aparecerão aqui.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: _corTextoSecundario),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _historicoTarefas.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = _historicoTarefas[index];
        return Card(
          color: Colors.white,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: ListTile(
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _corPrincipalRoxo.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.cloud_done_rounded,
                color: _corPrincipalRoxo,
              ),
            ),
            title: Text(
              item['titulo']?.toString() ?? 'Tarefa',
              style: const TextStyle(
                color: _corTextoEscuro,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              item['data']?.toString() ?? '',
              style: const TextStyle(color: _corTextoSecundario),
            ),
          ),
        );
      },
    );
  }
}