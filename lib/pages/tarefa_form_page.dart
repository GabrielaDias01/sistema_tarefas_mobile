import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/tarefa.dart';

// Paleta visual do Feito para manter unidade com as demais telas do app
const Color _corFundoForm = Color(0xFFC8BCE0);
const Color _corPrincipalRoxo = Color(0xFF6A22E5);
const Color _corDestaqueSuave = Color(0xFFB5A5D6);
const Color _corTextoEscuro = Color(0xFF1A1629);
const Color _corTextoSecundario = Color(0xFF4A4458);

// Tela de criação e edição de tarefas do aplicativo Feito.
// Permite anexar imagem (câmera, galeria ou arquivo), definir data, status e salvar.
class TarefaFormPage extends StatefulWidget {
  final Tarefa? tarefa;

  const TarefaFormPage({super.key, this.tarefa});

  @override
  State<TarefaFormPage> createState() => _TarefaFormPageState();
}

class _TarefaFormPageState extends State<TarefaFormPage> {
  // Controladores dos campos de texto do formulário
  final tituloController = TextEditingController();
  final descricaoController = TextEditingController();

  // Instância usada para capturar imagem pela câmera ou galeria
  final ImagePicker imagePicker = ImagePicker();

  // Data agendada/associada à tarefa
  DateTime dataSelecionada = DateTime.now();

  // Indica se a tarefa já nasce ou está marcada como concluída
  bool concluida = false;

  // Caminho local da imagem anexada à tarefa
  String? caminhoImagem;

  // Verdadeiro quando estamos editando uma tarefa existente
  bool get editando => widget.tarefa != null;

  @override
  void initState() {
    super.initState();

    // Preenche os campos com os dados atuais caso seja edição
    if (widget.tarefa != null) {
      tituloController.text = widget.tarefa!.titulo;
      descricaoController.text = widget.tarefa!.descricao;
      dataSelecionada = widget.tarefa!.data;
      concluida = widget.tarefa!.concluida;
      caminhoImagem = widget.tarefa!.imagem;
    }
  }

  @override
  void dispose() {
    tituloController.dispose();
    descricaoController.dispose();
    super.dispose();
  }

  // Abre a câmera para tirar uma foto e vincula à tarefa
  Future<void> tirarFoto() async {
    final XFile? foto = await imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
    );

    if (foto != null) {
      setState(() {
        caminhoImagem = foto.path;
      });
    }
  }

  // Abre a galeria do dispositivo para selecionar uma imagem
  Future<void> escolherGaleria() async {
    final XFile? foto = await imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );

    if (foto != null) {
      setState(() {
        caminhoImagem = foto.path;
      });
    }
  }

  // Abre o seletor de arquivos para escolher uma imagem do sistema
  Future<void> escolherArquivo() async {
    final arquivos = await FilePicker.pickFiles(type: FileType.image);

    if (arquivos.isNotEmpty) {
      final arquivo = arquivos.first;

      if (arquivo.path != null) {
        setState(() {
          caminhoImagem = arquivo.path;
        });
      }
    }
  }

  // Abre o calendário estilizado com a paleta roxa do Feito
  Future<void> selecionarData() async {
    final data = await showDatePicker(
      context: context,
      initialDate: dataSelecionada,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _corPrincipalRoxo,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: _corTextoEscuro,
            ),
          ),
          child: child!,
        );
      },
    );

    if (data != null) {
      setState(() {
        dataSelecionada = data;
      });
    }
  }

  // Valida o título e retorna a Tarefa montada para a tela anterior
  void salvar() {
    if (tituloController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Digite o título da tarefa.')),
      );
      return;
    }

    final tarefa = Tarefa(
      id: widget.tarefa?.id,
      titulo: tituloController.text.trim(),
      descricao: descricaoController.text.trim(),
      data: dataSelecionada,
      concluida: concluida,
      imagem: caminhoImagem,
    );

    Navigator.pop(context, tarefa);
  }

  // Exibe modal na parte inferior com opções para anexar ou remover imagem
  void abrirOpcoesImagem() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_rounded,
                    color: _corPrincipalRoxo,
                  ),
                  title: const Text(
                    'Tirar foto',
                    style: TextStyle(color: _corTextoEscuro),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    tirarFoto();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_rounded,
                    color: _corPrincipalRoxo,
                  ),
                  title: const Text(
                    'Escolher da galeria',
                    style: TextStyle(color: _corTextoEscuro),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    escolherGaleria();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.folder_rounded,
                    color: _corPrincipalRoxo,
                  ),
                  title: const Text(
                    'Escolher arquivo',
                    style: TextStyle(color: _corTextoEscuro),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    escolherArquivo();
                  },
                ),
                if (caminhoImagem != null)
                  ListTile(
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.red.shade700,
                    ),
                    title: Text(
                      'Remover imagem',
                      style: TextStyle(color: Colors.red.shade700),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      setState(() {
                        caminhoImagem = null;
                      });
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Formata a data no padrão brasileiro DD/MM/AAAA
  String formatarData(DateTime data) {
    return '${data.day.toString().padLeft(2, '0')}/'
        '${data.month.toString().padLeft(2, '0')}/'
        '${data.year}';
  }

  // Helper para padronizar os campos de texto brancos com borda de 12px
  InputDecoration _estiloCampo({
    required String label,
    required IconData icone,
    bool alinharTopo = false,
  }) {
    return InputDecoration(
      labelText: label,
      alignLabelWithHint: alinharTopo,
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
      // Fundo lavanda suave alinhado às demais telas do Feito
      backgroundColor: _corFundoForm,

      appBar: AppBar(
        title: Text(
          editando ? 'Editar tarefa' : 'Nova tarefa',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: _corTextoEscuro,
        elevation: 0,
        centerTitle: true,
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Rótulo da seção de imagem
              const Text(
                'Imagem da tarefa',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _corTextoEscuro,
                ),
              ),

              const SizedBox(height: 10),

              // Área clicável para adicionar ou trocar a imagem da tarefa
              GestureDetector(
                onTap: abrirOpcoesImagem,
                child: Container(
                  width: double.infinity,
                  height: 210,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _corPrincipalRoxo.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                  ),
                  child: caminhoImagem != null
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.file(
                                File(caminhoImagem!),
                                fit: BoxFit.cover,
                              ),
                            ),
                            // Selo discreto indicando que tocar altera a imagem
                            Positioned(
                              right: 10,
                              bottom: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _corTextoEscuro.withValues(alpha: 0.78),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.edit_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Alterar',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: const BoxDecoration(
                                color: _corDestaqueSuave,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.add_a_photo_outlined,
                                size: 34,
                                color: _corPrincipalRoxo,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Adicionar imagem',
                              style: TextStyle(
                                color: _corTextoEscuro,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Câmera, galeria ou arquivo',
                              style: TextStyle(
                                color: _corTextoSecundario,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                ),
              ),

              const SizedBox(height: 22),

              // Campo de título da tarefa
              TextField(
                controller: tituloController,
                decoration: _estiloCampo(
                  label: 'Título',
                  icone: Icons.title_rounded,
                ),
              ),

              const SizedBox(height: 14),

              // Campo de descrição detalhada da tarefa
              TextField(
                controller: descricaoController,
                maxLines: 4,
                decoration: _estiloCampo(
                  label: 'Descrição',
                  icone: Icons.description_outlined,
                  alinharTopo: true,
                ),
              ),

              const SizedBox(height: 14),

              // Seletor de data com visual de campo branco arredondado
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: selecionarData,
                child: InputDecorator(
                  decoration: _estiloCampo(
                    label: 'Data',
                    icone: Icons.calendar_today_rounded,
                  ),
                  child: Text(
                    formatarData(dataSelecionada),
                    style: const TextStyle(
                      color: _corTextoEscuro,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Alternador de status de conclusão da tarefa
              CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                activeColor: _corPrincipalRoxo,
                checkColor: Colors.white,
                title: const Text(
                  'Tarefa concluída',
                  style: TextStyle(
                    color: _corTextoEscuro,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                value: concluida,
                onChanged: (valor) {
                  setState(() {
                    concluida = valor ?? false;
                  });
                },
              ),

              const SizedBox(height: 18),

              // Botão principal para salvar a tarefa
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
                  onPressed: salvar,
                  icon: const Icon(Icons.save_rounded),
                  label: Text(
                    editando ? 'SALVAR ALTERAÇÕES' : 'SALVAR TAREFA',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}