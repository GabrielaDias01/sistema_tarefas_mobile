import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../models/usuario.dart';
import '../services/database_service.dart';
import 'login_page.dart';

// Paleta visual do Feito para manter unidade com as demais telas do app
const Color _corFundoPerfil = Color(0xFFC8BCE0);
const Color _corPrincipalRoxo = Color(0xFF6A22E5);
const Color _corDestaqueSuave = Color(0xFFB5A5D6);
const Color _corTextoEscuro = Color(0xFF1A1629);
const Color _corTextoSecundario = Color(0xFF4A4458);

const String _urlRealtimeDatabase =
    'https://sistema-tarefas-75a67-default-rtdb.firebaseio.com';

// Tela de perfil do usuário no aplicativo Feito.

class PerfilPage extends StatefulWidget {
  final Usuario usuario;

  const PerfilPage({super.key, required this.usuario});

  @override
  State<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends State<PerfilPage> {
  // Controlador reutilizado no modal de edição do nome
  final TextEditingController _nomeController = TextEditingController();

  // Mantém a cópia atualizada do usuário após editar o nome
  late Usuario _usuarioAtual;

  String? get _uid =>
      _usuarioAtual.uid ?? FirebaseAuth.instance.currentUser?.uid;

  FirebaseDatabase get _database => FirebaseDatabase.instanceFor(
        app: Firebase.app(),
        databaseURL: _urlRealtimeDatabase,
      );

  @override
  void initState() {
    super.initState();
    _usuarioAtual = widget.usuario;
    _sincronizarPerfilComFirebase();
  }

  @override
  void dispose() {
    _nomeController.dispose();
    super.dispose();
  }

  Future<bool> _temInternet() async {
    final resultado = await Connectivity().checkConnectivity();
    return resultado.any((tipo) => tipo != ConnectivityResult.none);
  }

  Future<void> _enviarNomeParaFirebase(String novoNome) async {
    final uid = _uid;
    if (uid == null || uid.isEmpty) return;
    if (!await _temInternet()) return;

    try {
      final agora = DateTime.now();
      await _database.ref('usuarios/$uid/perfil').set({
        'uid': uid,
        'nome': novoNome,
        'email': _usuarioAtual.email,
        'atualizada_em': agora.toIso8601String(),
        'timestampMs': agora.millisecondsSinceEpoch,
      });
    } catch (_) {
      // Mantém o nome salvo localmente no SQLite se falhar a rede
    }
  }

  Future<void> _sincronizarPerfilComFirebase() async {
    final uid = _uid;
    if (uid == null || uid.isEmpty) return;
    if (!await _temInternet()) return;

    try {
      final snapshot = await _database.ref('usuarios/$uid/perfil').get();
      if (!snapshot.exists || snapshot.value is! Map) return;

      final mapa = Map<dynamic, dynamic>.from(snapshot.value as Map);
      final nomeRemoto = mapa['nome']?.toString().trim();
      if (nomeRemoto == null || nomeRemoto.isEmpty) return;

      DateTime? atualizadoRemoto;
      final rawAtualizada = mapa['atualizada_em']?.toString();
      final rawTs = mapa['timestampMs'];

      if (rawAtualizada != null &&
          rawAtualizada.isNotEmpty &&
          DateTime.tryParse(rawAtualizada) != null) {
        atualizadoRemoto = DateTime.parse(rawAtualizada);
      } else if (rawTs != null && int.tryParse(rawTs.toString()) != null) {
        atualizadoRemoto =
            DateTime.fromMillisecondsSinceEpoch(int.parse(rawTs.toString()));
      }

      // Se a nuvem tiver um nome mais recente ou diferente quando não há timestamp anterior
      final deveAtualizar = nomeRemoto != _usuarioAtual.nome &&
          (atualizadoRemoto == null ||
              atualizadoRemoto.isAfter(
                DateTime.fromMillisecondsSinceEpoch(0),
              ));

      if (!deveAtualizar) return;

      final usuarioSalvo =
          await DatabaseService.instance.salvarOuAtualizarUsuarioLocal(
        nome: nomeRemoto,
        email: _usuarioAtual.email,
        senha: _usuarioAtual.senha,
        uid: uid,
      );

      if (!mounted) return;
      setState(() {
        _usuarioAtual = usuarioSalvo;
      });
    } catch (_) {
      // Ignora erro de rede ao puxar o perfil
    }
  }

  // Abre modal para alterar o nome do usuário e persiste no SQLite + Firebase
  Future<void> _editarNome() async {
    if (_usuarioAtual.id == null) return;

    _nomeController.text = _usuarioAtual.nome;

    final novoNome = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Editar nome',
            style: TextStyle(
              color: _corTextoEscuro,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: TextField(
            controller: _nomeController,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Seu nome',
              filled: true,
              fillColor: Colors.grey.shade50,
              prefixIcon: const Icon(
                Icons.person_outline_rounded,
                color: _corPrincipalRoxo,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade400),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _corPrincipalRoxo, width: 2),
              ),
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: _corTextoSecundario,
              ),
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _corPrincipalRoxo,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                Navigator.pop(dialogContext, _nomeController.text.trim());
              },
              child: const Text(
                'Salvar',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    if (novoNome == null || novoNome.isEmpty) return;

    await DatabaseService.instance.atualizarNomeUsuario(
      id: _usuarioAtual.id!,
      nome: novoNome,
    );
    await _enviarNomeParaFirebase(novoNome);

    if (!mounted) return;
    setState(() {
      _usuarioAtual = Usuario(
        id: _usuarioAtual.id,
        uid: _uid,
        nome: novoNome,
        email: _usuarioAtual.email,
        senha: _usuarioAtual.senha,
      );
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Nome atualizado com sucesso!')),
    );
  }

  // Limpa a pilha de navegação e retorna para a tela de login
  void _sair() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.of(context).pop(_usuarioAtual);
      },
      child: Scaffold(
        // Fundo lavanda alinhado ao restante do aplicativo Feito
        backgroundColor: _corFundoPerfil,

        appBar: AppBar(
          title: const Text(
            'Meu perfil',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.transparent,
          foregroundColor: _corTextoEscuro,
          elevation: 0,
          centerTitle: true,
        ),

        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 12),

                // Avatar circular em lavanda/roxo no padrão visual do app
                CircleAvatar(
                  radius: 50,
                  backgroundColor: _corDestaqueSuave,
                  child: const Icon(
                    Icons.person_rounded,
                    size: 56,
                    color: _corPrincipalRoxo,
                  ),
                ),

                const SizedBox(height: 18),

                // Nome do usuário autenticado
                Text(
                  _usuarioAtual.nome,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: _corTextoEscuro,
                  ),
                ),

                const SizedBox(height: 6),

                // E-mail da conta
                Text(
                  _usuarioAtual.email,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    color: _corTextoSecundario,
                  ),
                ),

                const SizedBox(height: 30),

                // Cartão branco arredondado para editar nome
                Card(
                  color: Colors.white,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _corPrincipalRoxo.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.edit_rounded,
                        color: _corPrincipalRoxo,
                      ),
                    ),
                    title: const Text(
                      'Editar nome',
                      style: TextStyle(
                        color: _corTextoEscuro,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: _corTextoSecundario,
                    ),
                    onTap: _editarNome,
                  ),
                ),

                const Spacer(),

                // Botão para sair e voltar ao login
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.85),
                      foregroundColor: _corPrincipalRoxo,
                      side: const BorderSide(color: _corPrincipalRoxo, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _sair,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text(
                      'Sair',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}