import 'package:flutter/material.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Services/DatasetService.dart';
import 'package:pdv_portal/Services/GrupoSubGrupoService.dart';

class GrupoSubGrupoPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const GrupoSubGrupoPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<GrupoSubGrupoPage> createState() => _GrupoSubGrupoPageState();
}

class _GrupoSubGrupoPageState extends State<GrupoSubGrupoPage> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _grupos = []; // GRUPO_1
  List<Map<String, dynamic>> _subgrupos = []; // GRUPOS

  int? _grupoSelecionadoCodigo;
  String _grupoSelecionadoNome = '';

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  final GrupoSubGrupoService _service = GrupoSubGrupoService();

  @override
  void initState() {
    super.initState();
    _carregarGrupos();
  }

  Future<void> _carregarGrupos() async {
    setState(() => _isLoading = true);
    try {
      List<Map<String, dynamic>> res = await _service.fetchGrupos();
      if (res.isEmpty) {
        try {
          res = await DatasetService.query(
              'SELECT * FROM GRUPOS_1 ORDER BY G1_CODIGO');
        } catch (_) {
          try {
            res = await DatasetService.query(
                'SELECT * FROM GRUPO_1 ORDER BY G1_CODIGO');
          } catch (_) {}
        }
      }

      setState(() {
        _grupos = res;
        if (_grupos.isNotEmpty) {
          final hasCode = _grupos.any((g) {
            final codG = int.tryParse((g['G1_CODIGO'] ??
                        g['g1_codigo'] ??
                        g['codigo'] ??
                        g['CODIGO'] ??
                        0)
                    .toString()) ??
                0;
            return codG == _grupoSelecionadoCodigo;
          });
          if (_grupoSelecionadoCodigo == null || !hasCode) {
            final first = _grupos.first;
            _grupoSelecionadoCodigo = int.tryParse((first['G1_CODIGO'] ??
                        first['g1_codigo'] ??
                        first['codigo'] ??
                        first['CODIGO'] ??
                        0)
                    .toString()) ??
                0;
            final nomeVal = (first['G1_NOME'] ??
                    first['g1_nome'] ??
                    first['nome'] ??
                    first['G1_DESCRICAO'] ??
                    first['g1_descricao'] ??
                    '')
                .toString();
            _grupoSelecionadoNome = nomeVal.isNotEmpty
                ? nomeVal
                : 'Grupo #$_grupoSelecionadoCodigo';
          }
        } else {
          _grupoSelecionadoCodigo = null;
          _grupoSelecionadoNome = '';
        }
      });
      if (_grupoSelecionadoCodigo != null) {
        await _carregarSubgrupos();
      } else {
        setState(() {
          _subgrupos = [];
        });
      }
    } catch (e) {
      _mostrarErro('Erro ao carregar grupos: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _carregarSubgrupos() async {
    if (_grupoSelecionadoCodigo == null) return;
    try {
      final todosSubgrupos = await _service.fetchSubgrupos();
      List<Map<String, dynamic>> filtrados = [];
      if (todosSubgrupos.isNotEmpty) {
        filtrados = todosSubgrupos.where((sg) {
          final g1Cod = int.tryParse(
                  (sg['g1'] ?? sg['gru_g1'] ?? sg['GRU_G1'] ?? 0).toString()) ??
              0;
          return g1Cod == _grupoSelecionadoCodigo;
        }).toList();
      }

      if (todosSubgrupos.isEmpty ||
          (filtrados.isEmpty && todosSubgrupos.isNotEmpty)) {
        try {
          final sql =
              'SELECT * FROM GRUPOS WHERE GRU_G1 = $_grupoSelecionadoCodigo ORDER BY GRU_CODIGO';
          filtrados = await DatasetService.query(sql);
        } catch (_) {}
      }

      setState(() {
        _subgrupos = filtrados;
      });
    } catch (e) {
      _mostrarErro('Erro ao carregar subgrupos: $e');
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

  // --- CADASTRO DE GRUPO (GRUPO_1) ---
  Future<void> _abrirCadastroGrupo({Map<String, dynamic>? grupoEdicao}) async {
    final isEdicao = grupoEdicao != null;
    final txtNome =
        TextEditingController(text: grupoEdicao?['G1_NOME']?.toString() ?? '');
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) {
        final primColor = _getPrimaryColor();
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEdicao ? 'Editar Grupo Principal' : 'Novo Grupo Principal',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: txtNome,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nome do Grupo *',
                hintText: 'Ex: CONFECCOES, BEBIDAS, CALCADOS',
                border: OutlineInputBorder(),
              ),
              validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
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

                final nome = txtNome.text.trim().toUpperCase();
                Navigator.pop(ctx);
                setState(() => _isLoading = true);

                try {
                  final cod = isEdicao
                      ? (grupoEdicao!['codigo'] ??
                          grupoEdicao!['G1_CODIGO'] ??
                          0)
                      : 0;
                  final res =
                      await _service.salvarGrupo({'codigo': cod, 'nome': nome});
                  if (res == null) {
                    // Fallback local se a API REST estivesse indisponível
                    if (isEdicao) {
                      final sql =
                          "UPDATE GRUPO_1 SET G1_NOME = '$nome' WHERE G1_CODIGO = $cod";
                      await DatasetService.execute(sql);
                    } else {
                      final pCod = await DatasetService.obterProximoCodigo(
                          'GRUPO_1', 'G1_CODIGO');
                      final sql =
                          "INSERT INTO GRUPO_1 (G1_CODIGO, G1_NOME) VALUES ($pCod, '$nome')";
                      await DatasetService.execute(sql);
                    }
                  }
                  _mostrarSucesso(isEdicao
                      ? 'Grupo principal atualizado.'
                      : 'Grupo principal cadastrado.');
                  _carregarGrupos();
                } catch (e) {
                  _mostrarErro('Erro ao salvar grupo: $e');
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

  Future<void> _excluirGrupo(Map<String, dynamic> grupo) async {
    final cod =
        int.tryParse((grupo['codigo'] ?? grupo['G1_CODIGO'] ?? 0).toString()) ??
            0;
    final nome = (grupo['nome'] ?? grupo['G1_NOME'] ?? '').toString();

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir Grupo Principal'),
        content: Text(
            'Deseja realmente excluir o grupo "$nome"? Isto excluirá todos os subgrupos associados e pode desvincular produtos.'),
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
      final deletou = await _service.deletarGrupo(cod);
      if (!deletou) {
        final sqlSub = 'DELETE FROM GRUPOS WHERE GRU_G1 = $cod';
        await DatasetService.execute(sqlSub);
        final sqlGrupo = 'DELETE FROM GRUPO_1 WHERE G1_CODIGO = $cod';
        await DatasetService.execute(sqlGrupo);
      }

      _mostrarSucesso('Grupo excluído com sucesso.');
      _grupoSelecionadoCodigo = null;
      _carregarGrupos();
    } catch (e) {
      _mostrarErro('Erro ao excluir grupo: $e');
      setState(() => _isLoading = false);
    }
  }

  // --- CADASTRO DE SUBGRUPO (GRUPOS) ---
  Future<void> _abrirCadastroSubgrupo(
      {Map<String, dynamic>? subgrupoEdicao}) async {
    if (_grupoSelecionadoCodigo == null) {
      _mostrarErro('Selecione um grupo principal primeiro.');
      return;
    }

    final isEdicao = subgrupoEdicao != null;
    final txtNome = TextEditingController(
        text: (subgrupoEdicao?['nome'] ?? subgrupoEdicao?['GRU_NOME'] ?? '')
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
            isEdicao ? 'Editar SubGrupo' : 'Novo SubGrupo',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: txtNome,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Nome do SubGrupo *',
                hintText: 'Ex: FEMININO, MASCULINO, REFRIGERANTES',
                border: const OutlineInputBorder(),
                helperText: 'Grupo pai: $_grupoSelecionadoNome',
              ),
              validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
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

                final nome = txtNome.text.trim().toUpperCase();
                Navigator.pop(ctx);
                setState(() => _isLoading = true);

                try {
                  final cod = isEdicao
                      ? (subgrupoEdicao!['codigo'] ??
                          subgrupoEdicao!['GRU_CODIGO'] ??
                          0)
                      : 0;
                  final res = await _service.salvarSubgrupo({
                    'codigo': cod,
                    'nome': nome,
                    'g1': _grupoSelecionadoCodigo,
                  });

                  if (res == null) {
                    if (isEdicao) {
                      final sql =
                          "UPDATE GRUPOS SET GRU_NOME = '$nome' WHERE GRU_CODIGO = $cod";
                      await DatasetService.execute(sql);
                    } else {
                      final pCod = await DatasetService.obterProximoCodigo(
                          'GRUPOS', 'GRU_CODIGO');
                      final sql =
                          "INSERT INTO GRUPOS (GRU_CODIGO, GRU_NOME, GRU_G1) VALUES ($pCod, '$nome', $_grupoSelecionadoCodigo)";
                      await DatasetService.execute(sql);
                    }
                  }
                  _mostrarSucesso(isEdicao
                      ? 'SubGrupo atualizado.'
                      : 'SubGrupo cadastrado.');
                  await _carregarSubgrupos();
                } catch (e) {
                  _mostrarErro('Erro ao salvar subgrupo: $e');
                } finally {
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

  Future<void> _excluirSubgrupo(Map<String, dynamic> subgrupo) async {
    final cod = int.tryParse(
            (subgrupo['codigo'] ?? subgrupo['GRU_CODIGO'] ?? 0).toString()) ??
        0;
    final nome = (subgrupo['nome'] ?? subgrupo['GRU_NOME'] ?? '').toString();

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir SubGrupo'),
        content: Text(
            'Deseja realmente excluir o subgrupo "$nome"? Esto pode desvincular produtos associados.'),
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
      final deletou = await _service.deletarSubgrupo(cod);
      if (!deletou) {
        final sqlSub = 'DELETE FROM GRUPOS WHERE GRU_CODIGO = $cod';
        await DatasetService.execute(sqlSub);
      }

      _mostrarSucesso('SubGrupo excluído com sucesso.');
      await _carregarSubgrupos();
    } catch (e) {
      _mostrarErro('Erro ao excluir subgrupo: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primColor = _getPrimaryColor();
    final isCompact = MediaQuery.sizeOf(context).width < 850;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Cadastro de Grupos e SubGrupos',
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
        child: _isLoading && _grupos.isEmpty
            ? Center(child: CircularProgressIndicator(color: primColor))
            : Padding(
                padding: const EdgeInsets.all(16),
                child: Flex(
                  direction: isCompact ? Axis.vertical : Axis.horizontal,
                  children: [
                    // Coluna 1: Grupos Principais
                    Expanded(
                      flex: isCompact ? 1 : 40,
                      child: Card(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        elevation: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Grupos Principais',
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black87),
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.add_circle,
                                        color: primColor, size: 28),
                                    tooltip: 'Novo Grupo',
                                    onPressed: () => _abrirCadastroGrupo(),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            Expanded(
                              child: _grupos.isEmpty
                                  ? const Center(
                                      child: Text('Nenhum grupo cadastrado.'))
                                  : ListView.separated(
                                      itemCount: _grupos.length,
                                      separatorBuilder: (_, __) =>
                                          const Divider(height: 1),
                                      itemBuilder: (context, index) {
                                        final g = _grupos[index];
                                        final int cod = int.tryParse(
                                                (g['G1_CODIGO'] ??
                                                        g['g1_codigo'] ??
                                                        g['CODIGO'] ??
                                                        g['codigo'] ??
                                                        0)
                                                    .toString()) ??
                                            0;
                                        final String rawNome = (g['G1_NOME'] ??
                                                g['g1_nome'] ??
                                                g['G1_DESCRICAO'] ??
                                                g['g1_descricao'] ??
                                                g['NOME'] ??
                                                g['nome'] ??
                                                '')
                                            .toString();
                                        final String nome =
                                            rawNome.trim().isNotEmpty
                                                ? rawNome.trim()
                                                : 'Grupo #$cod';
                                        final isSelected =
                                            _grupoSelecionadoCodigo == cod;

                                        return ListTile(
                                          selected: isSelected,
                                          selectedTileColor:
                                              primColor.withOpacity(0.08),
                                          title: Text(
                                            nome,
                                            style: TextStyle(
                                              fontSize: isCompact ? 14 : 16,
                                              fontWeight: isSelected
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              color: Colors.black,
                                            ),
                                          ),
                                          subtitle: Text('Código: #$cod',
                                              style: TextStyle(
                                                  fontSize: isCompact ? 11 : 12,
                                                  color: Colors.black54)),
                                          trailing: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                icon: const Icon(Icons.edit,
                                                    size: 18,
                                                    color: Colors.blue),
                                                onPressed: () =>
                                                    _abrirCadastroGrupo(
                                                        grupoEdicao: g),
                                              ),
                                              IconButton(
                                                icon: const Icon(Icons.delete,
                                                    size: 18,
                                                    color: Colors.red),
                                                onPressed: () =>
                                                    _excluirGrupo(g),
                                              ),
                                            ],
                                          ),
                                          onTap: () {
                                            setState(() {
                                              _grupoSelecionadoCodigo = cod;
                                              _grupoSelecionadoNome = nome;
                                            });
                                            _carregarSubgrupos();
                                          },
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16, height: 16),
                    // Coluna 2: SubGrupos Vinculados
                    Expanded(
                      flex: isCompact ? 1 : 60,
                      child: Card(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        elevation: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      _grupoSelecionadoCodigo != null
                                          ? 'SubGrupos de: $_grupoSelecionadoNome'
                                          : 'SubGrupos',
                                      style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black87),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (_grupoSelecionadoCodigo != null)
                                    IconButton(
                                      icon: Icon(Icons.add_circle,
                                          color: primColor, size: 28),
                                      tooltip: 'Novo SubGrupo',
                                      onPressed: () => _abrirCadastroSubgrupo(),
                                    ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            Expanded(
                              child: _grupoSelecionadoCodigo == null
                                  ? const Center(
                                      child: Text(
                                        'Selecione um Grupo Principal à esquerda para ver seus SubGrupos.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: Colors.grey),
                                      ),
                                    )
                                  : _subgrupos.isEmpty
                                      ? const Center(
                                          child: Text(
                                              'Nenhum subgrupo cadastrado neste grupo.'))
                                      : ListView.separated(
                                          itemCount: _subgrupos.length,
                                          separatorBuilder: (_, __) =>
                                              const Divider(height: 1),
                                          itemBuilder: (context, index) {
                                            final sg = _subgrupos[index];
                                            final int cod = int.tryParse(
                                                    (sg['GRU_CODIGO'] ??
                                                            sg['gru_codigo'] ??
                                                            sg['CODIGO'] ??
                                                            sg['codigo'] ??
                                                            0)
                                                        .toString()) ??
                                                0;
                                            final String rawNome =
                                                (sg['GRU_NOME'] ??
                                                        sg['gru_nome'] ??
                                                        sg['GRU_DESCRICAO'] ??
                                                        sg['gru_descricao'] ??
                                                        sg['NOME'] ??
                                                        sg['nome'] ??
                                                        '')
                                                    .toString();
                                            final String nome =
                                                rawNome.trim().isNotEmpty
                                                    ? rawNome.trim()
                                                    : 'Subgrupo #$cod';

                                            return ListTile(
                                              title: Text(nome,
                                                  style: TextStyle(
                                                      fontSize:
                                                          isCompact ? 14 : 16,
                                                      fontWeight:
                                                          FontWeight.w500)),
                                              subtitle: Text('Código: #$cod',
                                                  style: TextStyle(
                                                      fontSize:
                                                          isCompact ? 11 : 12,
                                                      color: Colors.black54)),
                                              trailing: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  IconButton(
                                                    icon: const Icon(Icons.edit,
                                                        size: 18,
                                                        color: Colors.blue),
                                                    onPressed: () =>
                                                        _abrirCadastroSubgrupo(
                                                            subgrupoEdicao: sg),
                                                  ),
                                                  IconButton(
                                                    icon: const Icon(
                                                        Icons.delete,
                                                        size: 18,
                                                        color: Colors.red),
                                                    onPressed: () =>
                                                        _excluirSubgrupo(sg),
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                        ),
                            ),
                          ],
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
