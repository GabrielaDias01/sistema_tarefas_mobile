import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../models/usuario.dart';
import '../services/database_service.dart';
import 'perfil_page.dart';
import 'tarefas_page.dart';
import 'historico_page.dart';

// Paleta visual do Feito para manter unidade com LoginPage e CadastroPage
const Color _corFundoHome = Color(0xFFC8BCE0);
const Color _corPrincipalRoxo = Color(0xFF6A22E5);
const Color _corDestaqueSuave = Color(0xFFB5A5D6);
const Color _corDestaqueAmarelo = Color(0xFFF5B700);
const Color _corTextoEscuro = Color(0xFF1A1629);
const Color _corTextoSecundario = Color(0xFF4A4458);

const String _urlRealtimeDatabase =
    'https://sistema-tarefas-75a67-default-rtdb.firebaseio.com';

// Tela inicial principal do aplicativo Feito após o login/cadastro.
// Centraliza saudação, cabeçalho da seção de tarefas e navegação principal.
class HomePage extends StatefulWidget {
  final Usuario usuario;

  const HomePage({super.key, required this.usuario});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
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
    _sincronizarNomeUsuario();
  }

  Future<bool> _temInternet() async {
    final resultado = await Connectivity().checkConnectivity();
    return resultado.any((tipo) => tipo != ConnectivityResult.none);
  }

  Future<void> _sincronizarNomeUsuario() async {
    final uid = _uid;
    if (uid == null || uid.isEmpty) return;
    if (!await _temInternet()) return;

    try {
      final snapshot = await _database.ref('usuarios/$uid/perfil').get();
      if (!snapshot.exists || snapshot.value is! Map) return;

      final mapa = Map<dynamic, dynamic>.from(snapshot.value as Map);
      final nomeRemoto = mapa['nome']?.toString().trim();
      if (nomeRemoto == null || nomeRemoto.isEmpty) return;
      if (nomeRemoto == _usuarioAtual.nome) return;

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
      // Mantém o nome do SQLite local caso falhe a rede
    }
  }

  Future<void> _abrirPerfil() async {
    final usuarioAtualizado = await Navigator.push<Usuario>(
      context,
      MaterialPageRoute(builder: (_) => PerfilPage(usuario: _usuarioAtual)),
    );

    if (usuarioAtualizado != null && mounted) {
      setState(() {
        _usuarioAtual = usuarioAtualizado;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Fundo lavanda suave alinhado ao restante do app
      backgroundColor: _corFundoHome,

      // Barra superior limpa e transparente
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: _corTextoEscuro,
        elevation: 0,
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Espaçamento superior para descer o conteúdo com respiro
              const SizedBox(height: 56),

              // Saudação personalizada com o nome do usuário e apenas o tracinho amarelo de "certo"
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      'Olá, ${_usuarioAtual.nome}!',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: _corTextoEscuro,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Apenas o tracinho de "certo" arredondado, sem círculo ao redor
                  const Icon(
                    Icons.check_rounded,
                    color: _corDestaqueAmarelo,
                    size: 30,
                  ),
                ],
              ),
              const SizedBox(height: 6),

              const Text(
                'Organize suas atividades.',
                style: TextStyle(fontSize: 16, color: _corTextoSecundario),
              ),

              const SizedBox(height: 24),

              // Divisor sutil para separar a saudação do cabeçalho da seção
              Divider(
                color: _corTextoSecundario.withValues(alpha: 0.25),
                thickness: 1,
              ),

              const SizedBox(height: 20),

              // Cabeçalho da seção 
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _corPrincipalRoxo.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.task_alt_rounded,
                      color: _corPrincipalRoxo,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Minhas tarefas',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _corTextoEscuro,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Acesse sua lista de tarefas e acompanhe o progresso',
                          style: TextStyle(
                            color: _corTextoSecundario,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Botão principal para abrir a lista de tarefas
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _corPrincipalRoxo,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TarefasPage(usuario: _usuarioAtual),
                      ),
                    );
                  },
                  icon: const Icon(Icons.list_alt_rounded),
                  label: const Text(
                    'VER MINHAS TAREFAS',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Botão secundário com fundo branco suave para o histórico de tarefas
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.85),
                    foregroundColor: _corPrincipalRoxo,
                    side: const BorderSide(
                      color: _corPrincipalRoxo,
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => HistoricoPage(usuario: _usuarioAtual),
                      ),
                    );
                  },
                  icon: const Icon(Icons.history_rounded),
                  label: const Text(
                    'HISTÓRICO DE TAREFAS',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),

      // Barra inferior de navegação entre Início e Perfil
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        backgroundColor: Colors.white,
        indicatorColor: _corDestaqueSuave,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded, color: _corPrincipalRoxo),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person_rounded, color: _corPrincipalRoxo),
            label: 'Perfil',
          ),
        ],
        onDestinationSelected: (index) {
          if (index == 1) {
            _abrirPerfil();
          }
        },
      ),
    );
  }
}