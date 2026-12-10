import 'package:flutter/material.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Services/DatasetService.dart';
import 'package:pdv_portal/Services/TamanhoService.dart';

class TamanhosPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const TamanhosPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<TamanhosPage> createState() => _TamanhosPageState();
}

class _TamanhosPageState extends State<TamanhosPage> {
  final TamanhoService _service = TamanhoService();
  final TextEditingController _buscaController = TextEditingController();
  bool _isLoading = false;
  List<Map<String, dynamic>> _tamanhos = [];

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _isLoading = true);
    try {
      final busca = _buscaController.text.trim().toUpperCase();
      List<Map<String, dynamic>> list = await _service.fetchTamanhos();

      if (list.isEmpty) {
        try {
          String sql =
              'SELECT TAM_CODIGO, TAM_TAMANHO, TAM_SIGLA FROM TAMANHOS ORDER BY TAM_TAMANHO';
          list = await DatasetService.query(sql);
        } catch (_) {}
      }

      if (busca.isNotEmpty) {
        list = list.where((t) {
          final desc = (t['tamanho'] ??
                  t['sigla'] ??
                  t['TAM_TAMANHO'] ??
                  t['TAM_SIGLA'] ??
                  '')
              .toString()
              .toUpperCase();
          return desc.contains(busca);
        }).toList();
      }

      setState(() {
        _tamanhos = list;
      });
    } catch (e) {
      _mostrarErro('Erro ao carregar tamanhos: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _mostrarErro(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red[800]),
    );
  }

  void _mostrarSucesso(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.green[800]),
    );
  }

  Future<void> _abrirCadastro({Map<String, dynamic>? tamanhoEdicao}) async {
    final isEdicao = tamanhoEdicao != null;
    final txtDescricao = TextEditingController(
        text: (tamanhoEdicao?['tamanho'] ?? tamanhoEdicao?['TAM_TAMANHO'] ?? '')
            .toString());
    final txtSigla = TextEditingController(
        text: (tamanhoEdicao?['sigla'] ?? tamanhoEdicao?['TAM_SIGLA'] ?? '')
            .toString());
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) {
        final primColor = _getPrimaryColor();
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEdicao ? 'Editar Tamanho' : 'Novo Tamanho',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: txtDescricao,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Descrição *',
                    hintText: 'Ex: PEQUENO, MEDIO, GRANDE',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: txtSigla,
                  maxLength: 2,
                  decoration: const InputDecoration(
                    labelText: 'Sigla *',
                    hintText: 'Ex: P, M, G, GG',
                    border: OutlineInputBorder(),
                    counterText: '',
                  ),
                  validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child:
                  const Text('Cancelar', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primColor),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;

                final desc = txtDescricao.text.trim().toUpperCase();
                final sigla = txtSigla.text.trim().toUpperCase();
                final cod = isEdicao
                    ? (tamanhoEdicao!['codigo'] ??
                        tamanhoEdicao!['TAM_CODIGO'] ??
                        0)
                    : 0;

                Navigator.pop(ctx);
                setState(() => _isLoading = true);

                try {
                  final res = await _service.salvarTamanho({
                    'codigo': cod,
                    'tamanho': desc,
                    'sigla': sigla,
                  });

                  if (res == null) {
                    if (isEdicao) {
                      final sql =
                          "UPDATE TAMANHOS SET TAM_TAMANHO = '$desc', TAM_SIGLA = '$sigla' WHERE TAM_CODIGO = $cod";
                      await DatasetService.execute(sql);
                    } else {
                      final pCod = await DatasetService.obterProximoCodigo(
                          'TAMANHOS', 'TAM_CODIGO');
                      final sql =
                          "INSERT INTO TAMANHOS (TAM_CODIGO, TAM_TAMANHO, TAM_SIGLA) VALUES ($pCod, '$desc', '$sigla')";
                      await DatasetService.execute(sql);
                    }
                  }
                  _mostrarSucesso(isEdicao
                      ? 'Tamanho atualizado com sucesso.'
                      : 'Tamanho cadastrado com sucesso.');
                  _carregar();
                } catch (e) {
                  _mostrarErro('Erro ao salvar tamanho: $e');
                  setState(() => _isLoading = false);
                }
              },
              child:
                  const Text('Salvar', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _excluir(Map<String, dynamic> tamanho) async {
    final cod = int.tryParse(
            (tamanho['codigo'] ?? tamanho['TAM_CODIGO'] ?? 0).toString()) ??
        0;
    final desc =
        (tamanho['tamanho'] ?? tamanho['TAM_TAMANHO'] ?? '').toString();

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir Tamanho'),
        content: Text(
            'Deseja realmente excluir o tamanho "$desc"? Esto pode afetar produtos e grades vinculadas.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red[700]),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    setState(() => _isLoading = true);
    try {
      final deletou = await _service.deletarTamanho(cod);
      if (!deletou) {
        final sql = 'DELETE FROM TAMANHOS WHERE TAM_CODIGO = $cod';
        await DatasetService.execute(sql);
      }
      _mostrarSucesso('Tamanho excluído com sucesso.');
      _carregar();
    } catch (e) {
      _mostrarErro('Erro ao excluir tamanho: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primColor = _getPrimaryColor();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Cadastro de Tamanhos',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: primColor,
        foregroundColor: Colors.white,
        centerTitle: true,
        leading: widget.onOpenDrawer != null
            ? IconButton(
                icon: const Icon(Icons.menu),
                onPressed: widget.onOpenDrawer,
              )
            : null,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Barra de Busca e Botão Novo
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _buscaController,
                          decoration: InputDecoration(
                            hintText: 'Pesquisar por sigla ou descrição...',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _buscaController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      _buscaController.clear();
                                      _carregar();
                                    },
                                  )
                                : null,
                            border: const OutlineInputBorder(
                                borderSide: BorderSide.none),
                            filled: true,
                            fillColor: Colors.grey[100],
                          ),
                          onChanged: (_) => _carregar(),
                        ),
                      ),
                      const SizedBox(width: 16),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primColor,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 18),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => _abrirCadastro(),
                        icon: const Icon(Icons.add, color: Colors.white),
                        label: const Text('Novo Tamanho',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Grid de Itens
              Expanded(
                child: _isLoading
                    ? Center(child: CircularProgressIndicator(color: primColor))
                    : _tamanhos.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.scale_outlined,
                                    size: 64, color: Colors.grey[400]),
                                const SizedBox(height: 16),
                                Text(
                                  'Nenhum tamanho cadastrado.',
                                  style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: _tamanhos.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final t = _tamanhos[index];
                              final int cod = int.tryParse((t['codigo'] ??
                                          t['TAM_CODIGO'] ??
                                          t['tamCodigo'] ??
                                          t['TAM_Codigo'] ??
                                          0)
                                      .toString()) ??
                                  0;
                              final String desc = (t['tamanho'] ??
                                      t['TAM_TAMANHO'] ??
                                      t['tamTamanho'] ??
                                      '')
                                  .toString();
                              final String sigla = (t['sigla'] ??
                                      t['TAM_SIGLA'] ??
                                      t['tam_sigla'] ??
                                      t['tamSigla'] ??
                                      '')
                                  .toString();

                              return Card(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                                elevation: 1.5,
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 8),
                                  leading: CircleAvatar(
                                    backgroundColor: primColor.withOpacity(0.1),
                                    foregroundColor: primColor,
                                    child: Text(sigla,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                  ),
                                  title: Text(
                                    desc,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Colors.black87),
                                  ),
                                  subtitle: Text('Código: #$cod',
                                      style: const TextStyle(
                                          fontSize: 12, color: Colors.black45)),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.edit,
                                            color: Colors.blue),
                                        onPressed: () =>
                                            _abrirCadastro(tamanhoEdicao: t),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete,
                                            color: Colors.red),
                                        onPressed: () => _excluir(t),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
