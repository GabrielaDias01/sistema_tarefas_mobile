import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/usuario.dart';
import '../services/database_service.dart';
import 'home_page.dart';
import 'cadastro_page.dart';

// Paleta visual do Feito com maior contraste para destacar a escrita branca da logo
const Color _corFundoLogin = Color(0xFFC8BCE0);
const Color _corBlocoLogo = Color(0xFFB5A5D6);
const Color _corPrincipalRoxo = Color(0xFF6A22E5);
const Color _corTextoEscuro = Color(0xFF1A1629);

// Tela inicial de login do aplicativo Feito.
// Autentica no Firebase Auth, salva cache no SQLite local e redireciona para a HomePage.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Controladores para capturar e gerenciar o texto digitado nos campos
  final emailController = TextEditingController();
  final senhaController = TextEditingController();

  // Controla o estado de carregamento para bloquear cliques repetidos e exibir spinner
  bool carregando = false;

  @override
  void dispose() {
    // Libera os controllers da memória quando a tela for descartada
    emailController.dispose();
    senhaController.dispose();
    super.dispose();
  }

  // Exibe uma mensagem rápida na parte inferior da tela (SnackBar)
  void _mostrarMensagem(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  // Substitui a tela de login pela HomePage após autenticação bem-sucedida
  void _irParaHome(Usuario usuario) {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => HomePage(usuario: usuario)),
    );
  }

  // Valida os campos, autentica no Firebase Auth e mantém cache no SQLite
  Future<void> entrar() async {
    final email = emailController.text.trim();
    final senha = senhaController.text;

    if (email.isEmpty || senha.isEmpty) {
      _mostrarMensagem('Preencha e-mail e senha.');
      return;
    }

    setState(() => carregando = true);

    try {
      final credencial =
          await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: senha,
      );

      final userFirebase = credencial.user;
      final nomeSalvo = (userFirebase?.displayName != null &&
              userFirebase!.displayName!.trim().isNotEmpty)
          ? userFirebase.displayName!.trim()
          : email.split('@').first;

      final usuario =
          await DatabaseService.instance.salvarOuAtualizarUsuarioLocal(
        nome: nomeSalvo,
        email: userFirebase?.email ?? email,
        senha: senha,
        uid: userFirebase?.uid,
      );

      _irParaHome(usuario);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') {
        final usuarioLocal = await DatabaseService.instance.autenticarUsuario(
          email: email,
          senha: senha,
        );
        if (usuarioLocal != null) {
          _irParaHome(usuarioLocal);
          return;
        }
        _mostrarMensagem('Sem internet e conta não encontrada neste aparelho.');
        return;
      }

      String msg = 'E-mail ou senha inválidos.';
      if (e.code == 'user-not-found' ||
          e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        msg = 'E-mail ou senha inválidos, ou conta não cadastrada.';
      } else if (e.code == 'invalid-email') {
        msg = 'Digite um e-mail válido.';
      }
      _mostrarMensagem(msg);
    } catch (_) {
      _mostrarMensagem('Erro ao fazer login.');
    } finally {
      if (mounted) {
        setState(() => carregando = false);
      }
    }
  }

  // Modal alternativo para criação rápida de conta (caso utilizado no fluxo)
  Future<void> abrirCadastro() async {
    final nomeCtrl = TextEditingController();
    final emailCtrl = TextEditingController(text: emailController.text.trim());
    final senhaCtrl = TextEditingController();

    final usuarioCriado = await showDialog<Usuario>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Criar conta'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nomeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-mail',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: senhaCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Senha',
                    prefixIcon: Icon(Icons.lock_outline),
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () async {
                final nome = nomeCtrl.text.trim();
                final email = emailCtrl.text.trim();
                final senha = senhaCtrl.text;

                if (nome.isEmpty || email.isEmpty || senha.isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Preencha nome, e-mail e senha.'),
                    ),
                  );
                  return;
                }

                if (senha.length < 6) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('A senha deve ter pelo menos 6 caracteres.'),
                    ),
                  );
                  return;
                }

                try {
                  final credencial = await FirebaseAuth.instance
                      .createUserWithEmailAndPassword(
                    email: email,
                    password: senha,
                  );

                  await credencial.user?.updateDisplayName(nome);

                  final novoUsuario = await DatabaseService.instance
                      .salvarOuAtualizarUsuarioLocal(
                    nome: nome,
                    email: email,
                    senha: senha,
                    uid: credencial.user?.uid,
                  );

                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext, novoUsuario);
                } on FirebaseAuthException catch (e) {
                  if (!dialogContext.mounted) return;
                  String msg = 'Não foi possível criar a conta.';
                  if (e.code == 'email-already-in-use') {
                    msg = 'Este e-mail já está cadastrado.';
                  } else if (e.code == 'weak-password') {
                    msg = 'A senha é muito fraca (use pelo menos 6 caracteres).';
                  }
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text(msg)),
                  );
                }
              },
              child: const Text('Cadastrar'),
            ),
          ],
        );
      },
    );

    nomeCtrl.dispose();
    emailCtrl.dispose();
    senhaCtrl.dispose();

    if (usuarioCriado != null) {
      emailController.text = usuarioCriado.email;
      senhaController.clear();
      _mostrarMensagem('Conta criada com sucesso!');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Fundo lavanda mais marcado para destacar melhor a logo
      backgroundColor: _corFundoLogin,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            // Organiza logo, subtítulo e formulário de login verticalmente
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Logo do aplicativo Feito diretamente sobre o fundo da tela, sem bloco atrás
                Image.asset(
                  'assets/images/Logo.png', // Confira se o arquivo na pasta é Logo.png ou Logo2.png
                  width: 260,
                  height: 260,
                  fit: BoxFit.contain,
                ),

                const SizedBox(height: 14),

                // Subtítulo curto para orientar o usuário
                const Text(
                  'Organize suas tarefas de forma simples',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _corTextoEscuro,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 36),

                // Campo de e-mail com preenchimento branco e borda roxa ao focar
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'E-mail',
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      color: _corPrincipalRoxo,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: _corPrincipalRoxo,
                        width: 2,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Campo de senha oculta com preenchimento branco e borda roxa ao focar
                TextField(
                  controller: senhaController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Senha',
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: const Icon(
                      Icons.lock_outline,
                      color: _corPrincipalRoxo,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: _corPrincipalRoxo,
                        width: 2,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Botão principal de login com indicador de carregamento
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _corPrincipalRoxo,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: carregando ? null : entrar,
                    child: carregando
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'ENTRAR',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),

                const SizedBox(height: 16),

                // Navegação para a tela completa de cadastro
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: _corPrincipalRoxo,
                  ),
                  onPressed: carregando
                      ? null
                      : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CadastroPage(),
                            ),
                          );
                        },
                  child: const Text('Criar uma conta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}