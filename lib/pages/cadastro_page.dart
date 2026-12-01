import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/database_service.dart';
import 'login_page.dart';

// Paleta visual do Feito para manter consistência com a tela de login
const Color _corFundoCadastro = Color(0xFFC8BCE0);
const Color _corPrincipalRoxo = Color(0xFF6A22E5);
const Color _corDestaqueSuave = Color(0xFFB5A5D6);
const Color _corTextoEscuro = Color(0xFF1A1629);

// Tela de cadastro de novo usuário do aplicativo Feito.
// Valida os campos, cria a conta no Firebase Auth, salva cache no SQLite e vai para a LoginPage.
class CadastroPage extends StatefulWidget {
  const CadastroPage({super.key});

  @override
  State<CadastroPage> createState() => _CadastroPageState();
}

class _CadastroPageState extends State<CadastroPage> {
  // Controladores dos campos do formulário de cadastro
  final nomeController = TextEditingController();
  final emailController = TextEditingController();
  final senhaController = TextEditingController();
  final confirmarSenhaController = TextEditingController();

  // Impede envios duplicados e exibe indicador de progresso durante o cadastro
  bool carregando = false;

  @override
  void dispose() {
    // Libera os controllers da memória ao sair da tela
    nomeController.dispose();
    emailController.dispose();
    senhaController.dispose();
    confirmarSenhaController.dispose();
    super.dispose();
  }

  // Exibe feedback rápido para o usuário na base da tela
  void _mostrarMensagem(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto)),
    );
  }

  // Valida os dados digitados, cria o usuário no Firebase Auth e salva no SQLite local
  Future<void> cadastrar() async {
    final nome = nomeController.text.trim();
    final email = emailController.text.trim();
    final senha = senhaController.text;
    final confirmarSenha = confirmarSenhaController.text;

    if (nome.isEmpty ||
        email.isEmpty ||
        senha.isEmpty ||
        confirmarSenha.isEmpty) {
      _mostrarMensagem('Preencha nome, e-mail, senha e confirmação de senha.');
      return;
    }

    if (!email.contains('@') || !email.contains('.')) {
      _mostrarMensagem('Digite um e-mail válido.');
      return;
    }

    if (senha.length < 6) {
      _mostrarMensagem('A senha deve ter pelo menos 6 caracteres.');
      return;
    }

    if (senha != confirmarSenha) {
      _mostrarMensagem('As senhas não conferem.');
      return;
    }

    setState(() => carregando = true);

    try {
      final credencial =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: senha,
      );

      await credencial.user?.updateDisplayName(nome);

      await DatabaseService.instance.salvarOuAtualizarUsuarioLocal(
        nome: nome,
        email: email,
        senha: senha,
        uid: credencial.user?.uid,
      );

      _mostrarMensagem('Conta criada com sucesso!');

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const LoginPage(),
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      String msg = 'Não foi possível criar a conta.';
      if (e.code == 'email-already-in-use') {
        msg = 'Este e-mail já está cadastrado.';
      } else if (e.code == 'weak-password') {
        msg = 'A senha é muito fraca (use pelo menos 6 caracteres).';
      } else if (e.code == 'invalid-email') {
        msg = 'Digite um e-mail válido.';
      }
      _mostrarMensagem(msg);
    } catch (_) {
      _mostrarMensagem('Erro de conexão ao cadastrar. Verifique sua internet.');
    } finally {
      if (mounted) {
        setState(() => carregando = false);
      }
    }
  }

  // Padroniza a aparência dos campos de texto na tela de cadastro
  InputDecoration _estiloCampo({
    required String label,
    required IconData icone,
  }) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      prefixIcon: Icon(icone, color: _corPrincipalRoxo),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Fundo lavanda alinhado à LoginPage
      backgroundColor: _corFundoCadastro,
      appBar: AppBar(
        title: const Text(
          'Criar conta',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: _corTextoEscuro,
        elevation: 0,
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            // Organiza cabeçalho, campos e ações de cadastro
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: const BoxDecoration(
                    color: _corDestaqueSuave,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_add_alt_1_rounded,
                    size: 48,
                    color: _corPrincipalRoxo,
                  ),
                ),

                const SizedBox(height: 16),

                const Text(
                  'Cadastre-se',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: _corTextoEscuro,
                  ),
                ),

                const SizedBox(height: 6),

                const Text(
                  'Crie sua conta com nome, e-mail e senha',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _corTextoEscuro,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 28),

                // Campo de nome completo
                TextField(
                  controller: nomeController,
                  textCapitalization: TextCapitalization.words,
                  decoration: _estiloCampo(
                    label: 'Nome',
                    icone: Icons.person_outline,
                  ),
                ),

                const SizedBox(height: 14),

                // Campo de e-mail
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _estiloCampo(
                    label: 'E-mail',
                    icone: Icons.email_outlined,
                  ),
                ),

                const SizedBox(height: 14),

                // Campo de senha
                TextField(
                  controller: senhaController,
                  obscureText: true,
                  decoration: _estiloCampo(
                    label: 'Senha',
                    icone: Icons.lock_outline,
                  ),
                ),

                const SizedBox(height: 14),

                // Campo de confirmação de senha
                TextField(
                  controller: confirmarSenhaController,
                  obscureText: true,
                  decoration: _estiloCampo(
                    label: 'Confirmar senha',
                    icone: Icons.lock_reset_outlined,
                  ),
                ),

                const SizedBox(height: 24),

                // Botão principal de cadastro com estado de carregamento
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
                    onPressed: carregando ? null : cadastrar,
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
                            'CADASTRAR',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),

                const SizedBox(height: 12),

                // Retorna para a tela de login caso já possua conta
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: _corPrincipalRoxo,
                  ),
                  onPressed: carregando ? null : () => Navigator.pop(context),
                  child: const Text('Já tenho uma conta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}