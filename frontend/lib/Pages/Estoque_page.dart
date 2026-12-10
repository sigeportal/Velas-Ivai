import 'package:pdv_portal/Components/ProdutoFormDialog.dart';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/estoque_item_model.dart';
import 'package:pdv_portal/Models/estoque_movimento_model.dart';
import 'package:pdv_portal/Services/EstoqueService.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/Pages/RelatorioComparativoEstoque_page.dart';
import 'package:pdv_portal/Components/AuthPermissionDialog.dart';
import 'package:pdv_portal/Utils/search_utils.dart';

class EstoquePage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const EstoquePage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<EstoquePage> createState() => _EstoquePageState();
}

class _EstoquePageState extends State<EstoquePage> {
  final TextEditingController _buscaController = TextEditingController();
  final NumberFormat _money =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final ProdutosService _produtosService = ProdutosService();

  static const int _pageSize = 15;
  final ScrollController _scrollController = ScrollController();

  bool _carregando = false;
  bool _carregandoMais = false;
  bool _temMais = true;
  int _currentPage = 1;
  List<EstoqueItem> _itens = <EstoqueItem>[];
  String _filtroEstoque = 'todos';
  Timer? _buscaDebounce;
  CancelToken? _cancelToken;
  int _searchToken = 0;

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
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _buscaDebounce?.cancel();
    _cancelToken?.cancel();
    _buscaController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 250) {
      if (!_carregando && !_carregandoMais && _temMais) {
        _carregar(isLoadMore: true);
      }
    }
  }

  Future<void> _carregar({bool isLoadMore = false}) async {
    if (isLoadMore) {
      if (_carregando || _carregandoMais || !_temMais) return;
      if (mounted) setState(() => _carregandoMais = true);
      _currentPage++;
    } else {
      _searchToken++;
      _cancelToken?.cancel();
      _cancelToken = CancelToken();
      _currentPage = 1;
      _temMais = true;
      if (mounted) {
        setState(() {
          _carregando = true;
          _carregandoMais = false;
        });
      }
    }

    final currentToken = _searchToken;
    final requestCancelToken = _cancelToken;
    try {
      final busca = _buscaController.text.trim();

      final prods = await _produtosService.fetchProdutos(
        busca: busca,
        page: _currentPage,
        limit: _pageSize,
        filtroEstoque: _filtroEstoque,
        cancelToken: requestCancelToken,
      );

      final novos = prods.map((p) {
        return EstoqueItem(
          codigo: p.codigo,
          nome: p.nome,
          quantidade: p.quantidade,
          valor: p.valor,
          estado: p.estado,
          estoqueMinimo: p.quantidadem > 0 ? p.quantidadem : 5.0,
        );
      }).toList();

      if (!mounted || currentToken != _searchToken) return;
      setState(() {
        if (isLoadMore) {
          final existentes = _itens.map((e) => e.codigo).toSet();
          for (final item in novos) {
            if (!existentes.contains(item.codigo)) {
              _itens.add(item);
            }
          }
        } else {
          _itens = novos;
        }
        _temMais = novos.length >= _pageSize;
      });

      if (!isLoadMore && _scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) return;
      if (!mounted || currentToken != _searchToken) return;
      if (isLoadMore && _currentPage > 1) _currentPage--;
      _erro(e.message ?? e.toString());
    } catch (e) {
      if (!mounted || currentToken != _searchToken) return;
      if (isLoadMore && _currentPage > 1) _currentPage--;
      _erro(e.toString());
    } finally {
      if (mounted && currentToken == _searchToken) {
        setState(() {
          _carregando = false;
          _carregandoMais = false;
        });
      }
    }
  }

  void _onBuscaChanged(String texto) {
    setState(() {});
    _buscaDebounce?.cancel();
    _buscaDebounce = Timer(const Duration(milliseconds: 500), () {
      _carregar();
    });
  }

  void _limparBusca() {
    _buscaController.clear();
    setState(() {});
    _carregar();
  }

  Future<void> _abrirCadastroProduto() async {
    final primaryColor = _getPrimaryColor();
    final salvo = await showDialog<bool>(
      context: context,
      builder: (_) => ProdutoFormDialog(
        primaryColor: primaryColor,
      ),
    );
    if (salvo == true) {
      _sucesso('Produto cadastrado com sucesso.');
      _carregar();
    }
  }

  Future<void> _abrirEdicaoProduto(EstoqueItem item) async {
    final primaryColor = _getPrimaryColor();
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            const Center(child: CircularProgressIndicator(color: Colors.white)),
      );

      dynamic produtoCarregado;
      try {
        produtoCarregado = await _produtosService.fetchProduto(item.codigo);
      } catch (_) {
        produtoCarregado = item;
      }

      if (!mounted) return;
      Navigator.pop(context); // Fecha o loading

      final salvo = await showDialog<bool>(
        context: context,
        builder: (_) => ProdutoFormDialog(
          produto: produtoCarregado,
          primaryColor: primaryColor,
        ),
      );

      if (salvo == true) {
        _sucesso('Produto atualizado com sucesso.');
        _carregar();
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      _erro('Erro ao abrir edição de produto: $e');
    }
  }

  Future<void> _abrirEdicaoRapidaProduto(EstoqueItem item) async {
    await _abrirEdicaoProduto(item);
  }

  Future<void> _abrirAjuste(EstoqueItem item) async {
    final autorizado = await AuthPermissionDialog.checkPermission(
      context,
      'PERM_AJUSTE_ESTOQUE',
      title: 'Autorização para Ajustar Estoque',
      description:
          'Faça login com perfil de supervisor para ajustar o saldo de estoque do produto.',
    );
    if (!autorizado) return;

    final quantidadeController = TextEditingController();
    final documentoController = TextEditingController(text: 'AJUSTE-PDV');
    String tipo = 'E';
    final primaryColor = _getPrimaryColor();

    final salvo = await showDialog<bool>(
      context: context,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ajustar Estoque',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: Colors.grey[800])),
                Text(item.nome,
                    style: TextStyle(
                        fontSize: 14,
                        color: primaryColor,
                        fontWeight: FontWeight.bold)),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: RadioListTile<String>(
                            contentPadding: EdgeInsets.zero,
                            activeColor: Colors.green[700],
                            title: const Text('Entrada',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87)),
                            value: 'E',
                            groupValue: tipo,
                            onChanged: (v) {
                              if (v == null) return;
                              setDialogState(() => tipo = v);
                            },
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<String>(
                            contentPadding: EdgeInsets.zero,
                            activeColor: Colors.red[700],
                            title: const Text('Saída',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87)),
                            value: 'S',
                            groupValue: tipo,
                            onChanged: (v) {
                              if (v == null) return;
                              setDialogState(() => tipo = v);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: quantidadeController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: 'Quantidade *',
                      filled: true,
                      fillColor: Colors.grey[50],
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: documentoController,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                    decoration: InputDecoration(
                      labelText: 'Documento / Referência',
                      filled: true,
                      fillColor: Colors.grey[50],
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ),
            actionsPadding:
                const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('Cancelar',
                    style: TextStyle(
                        color: Colors.grey[700],
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                onPressed: () async {
                  final qtd = double.tryParse(
                      quantidadeController.text.trim().replaceAll(',', '.'));
                  if (qtd == null || qtd <= 0) {
                    _erro('Informe uma quantidade válida.');
                    return;
                  }

                  try {
                    await EstoqueService.ajustar(
                      codigoProduto: item.codigo,
                      quantidade: qtd,
                      tipo: tipo,
                      documento: documentoController.text.trim().isEmpty
                          ? 'AJUSTE-PDV'
                          : documentoController.text.trim(),
                    );
                    if (!mounted) return;
                    Navigator.pop(context, true);
                  } catch (e) {
                    _erro(e.toString());
                  }
                },
                child: const Text('Confirmar Ajuste',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ],
          ),
        );
      },
    );

    quantidadeController.dispose();
    documentoController.dispose();

    if (salvo == true) {
      _sucesso('Ajuste realizado com sucesso.');
      _carregar();
    }
  }

  Future<void> _abrirHistorico(EstoqueItem item) async {
    final primaryColor = _getPrimaryColor();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        height: MediaQuery.of(context).size.height * 0.80,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            Container(
                width: 50,
                height: 6,
                decoration: BoxDecoration(
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            Row(
              children: [
                Icon(Icons.history, color: primaryColor, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Histórico - ${item.nome}',
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const Divider(height: 32, thickness: 1.5),
            Expanded(
              child: FutureBuilder<List<EstoqueMovimento>>(
                future: EstoqueService.historico(item.codigo),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(
                        child: CircularProgressIndicator(color: primaryColor));
                  }
                  if (snapshot.hasError) {
                    return Center(
                        child: Text(snapshot.error.toString(),
                            style: const TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold)));
                  }

                  final movimentos = snapshot.data ?? <EstoqueMovimento>[];
                  if (movimentos.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.receipt_long,
                              size: 80, color: Colors.grey[300]),
                          const SizedBox(height: 16),
                          Text('Sem movimentações para este produto.',
                              style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500)),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    itemCount: movimentos.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, index) {
                      final m = movimentos[index];
                      final entrada = m.tipo.toUpperCase() == 'E';
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            vertical: 8, horizontal: 8),
                        leading: Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: entrada
                                ? Colors.green.shade100
                                : Colors.red.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Icon(
                              entrada
                                  ? Icons.arrow_downward
                                  : Icons.arrow_upward,
                              color:
                                  entrada ? Colors.green[800] : Colors.red[800],
                              size: 28,
                            ),
                          ),
                        ),
                        title: Text('${m.data} - ${m.origem}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.black87)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6.0),
                          child: Text(
                              'Doc: ${m.documento}\nQtd: ${m.quantidade}  ➔  Estoque Após: ${m.quantidadeApos}',
                              style: TextStyle(
                                  color: Colors.grey[800],
                                  fontWeight: FontWeight.w500)),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _erro(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.red[800],
        behavior: SnackBarBehavior.floating,
        content: Row(children: [
          const Icon(Icons.error_outline, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
              child: Text(msg.replaceFirst('Exception: ', ''),
                  style: const TextStyle(fontWeight: FontWeight.bold)))
        ]),
      ),
    );
  }

  void _sucesso(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.green[800],
        behavior: SnackBarBehavior.floating,
        content: Row(children: [
          const Icon(Icons.check_circle_outline, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
              child: Text(msg,
                  style: const TextStyle(fontWeight: FontWeight.bold)))
        ]),
      ),
    );
  }

  Widget _buildCustomHeader(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.menu, color: Colors.black87, size: 28),
            tooltip: 'Menu Principal',
            onPressed: () {
              FocusScope.of(context).unfocus();
              if (widget.onOpenDrawer != null) {
                widget.onOpenDrawer!();
              } else {
                try {
                  Scaffold.of(context).openDrawer();
                } catch (_) {}
              }
            },
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              children: [
                Icon(Icons.inventory_2_outlined,
                    color: Colors.black87, size: 26),
                const SizedBox(width: 10),
                const Text(
                  "Gestão de Estoque",
                  style: TextStyle(
                      color: Colors.black87,
                      fontWeight: FontWeight.w900,
                      fontSize: 20),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.compare_arrows_rounded,
                color: Colors.indigo, size: 28),
            tooltip: 'Comparativo Fiscal de Estoque',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const RelatorioComparativoEstoquePage(),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.grey[800], size: 28),
            tooltip: 'Atualizar Lista',
            onPressed: _carregar,
          ),
        ],
      ),
    );
  }

  Widget _buildLista(Color primaryColor) {
    if (_carregando) {
      return Center(child: CircularProgressIndicator(color: primaryColor));
    }

    final itensExibidos = _itens;

    if (itensExibidos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2_outlined, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text('Nenhum produto encontrado.',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[600])),
          ],
        ),
      );
    }

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      radius: const Radius.circular(8),
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: 80),
        itemCount: itensExibidos.length + (_temMais ? 1 : 0),
        itemBuilder: (_, index) {
          if (index == itensExibidos.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: _carregandoMais
                    ? CircularProgressIndicator(color: primaryColor)
                    : TextButton.icon(
                        onPressed: () => _carregar(isLoadMore: true),
                        icon: Icon(Icons.expand_more_rounded, color: primaryColor),
                        label: Text(
                          'Carregar mais produtos',
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
              ),
            );
          }

          final item = itensExibidos[index];
          final qtdAtual = item.quantidade;
          final semEstoque = qtdAtual <= 0;

        return LayoutBuilder(
          builder: (context, constraints) {
            final isMobile = constraints.maxWidth < 650;

            if (isMobile) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade300, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Badge de Estoque
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: semEstoque ? Colors.red.shade50 : Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: semEstoque ? Colors.red.shade300 : Colors.green.shade400,
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                formatarQuantidade(qtdAtual),
                                style: TextStyle(
                                  color: semEstoque ? Colors.red.shade800 : Colors.green.shade800,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                'UN',
                                style: TextStyle(
                                  color: semEstoque ? Colors.red.shade700 : Colors.green.shade700,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Informações do Produto (Nome com largura total, código e preço)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.nome,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Colors.black87,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'Cód: ${item.codigo}',
                                      style: TextStyle(
                                        color: Colors.grey.shade700,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _money.format(item.valor),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Color(0xFF1E88E5),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: Color(0xFFEEEEEE)),
                    const SizedBox(height: 8),
                    // Botões de Ação alinhados à direita
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _buildCompactActionBtn(
                          tooltip: 'Histórico de Movimentações',
                          icon: Icons.history,
                          color: Colors.grey.shade800,
                          bgColor: Colors.grey.shade100,
                          borderColor: Colors.grey.shade300,
                          onTap: () => _abrirHistorico(item),
                        ),
                        const SizedBox(width: 8),
                        _buildCompactActionBtn(
                          tooltip: 'Editar Produto Completo',
                          icon: Icons.edit,
                          color: Colors.amber.shade900,
                          bgColor: Colors.amber.shade50,
                          borderColor: Colors.amber.shade300,
                          onTap: () => _abrirEdicaoProduto(item),
                        ),
                        const SizedBox(width: 8),
                        _buildCompactActionBtn(
                          tooltip: 'Cadastro / Edição Rápida (Raio)',
                          icon: Icons.flash_on_rounded,
                          color: Colors.purple.shade700,
                          bgColor: Colors.purple.shade50,
                          borderColor: Colors.purple.shade200,
                          onTap: () => _abrirEdicaoRapidaProduto(item),
                        ),
                        const SizedBox(width: 8),
                        _buildCompactActionBtn(
                          tooltip: 'Ajustar Estoque',
                          icon: Icons.edit_note,
                          color: Colors.blue.shade900,
                          bgColor: Colors.blue.shade50,
                          borderColor: Colors.blue.shade300,
                          onTap: () => _abrirAjuste(item),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }

            // Layout Desktop / Tablet Amplo
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                title: Text(item.nome,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.black87)),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    'Cód: ${item.codigo}  •  Venda: ${_money.format(item.valor)}',
                    style: TextStyle(
                        color: Colors.grey[800], fontWeight: FontWeight.w500),
                  ),
                ),
                leading: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color:
                            semEstoque ? Colors.red.shade50 : Colors.green.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: semEstoque
                                ? Colors.red.shade400
                                : Colors.green.shade400,
                            width: 1.5),
                      ),
                      child: Text(
                        formatarQuantidade(qtdAtual),
                        style: TextStyle(
                          color: semEstoque
                              ? Colors.red.shade800
                              : Colors.green.shade800,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildCompactActionBtn(
                      tooltip: 'Histórico de Movimentações',
                      icon: Icons.history,
                      color: Colors.grey.shade800,
                      bgColor: Colors.grey.shade100,
                      borderColor: Colors.grey.shade300,
                      onTap: () => _abrirHistorico(item),
                    ),
                    const SizedBox(width: 6),
                    _buildCompactActionBtn(
                      tooltip: 'Editar Produto Completo',
                      icon: Icons.edit,
                      color: Colors.amber.shade900,
                      bgColor: Colors.amber.shade50,
                      borderColor: Colors.amber.shade300,
                      onTap: () => _abrirEdicaoProduto(item),
                    ),
                    const SizedBox(width: 6),
                    _buildCompactActionBtn(
                      tooltip: 'Cadastro / Edição Rápida (Raio)',
                      icon: Icons.flash_on_rounded,
                      color: Colors.purple.shade700,
                      bgColor: Colors.purple.shade50,
                      borderColor: Colors.purple.shade200,
                      onTap: () => _abrirEdicaoRapidaProduto(item),
                    ),
                    const SizedBox(width: 6),
                    _buildCompactActionBtn(
                      tooltip: 'Ajustar Estoque',
                      icon: Icons.edit_note,
                      color: Colors.blue.shade900,
                      bgColor: Colors.blue.shade50,
                      borderColor: Colors.blue.shade300,
                      onTap: () => _abrirAjuste(item),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
      ),
    );
  }

  Widget _buildCompactActionBtn({
    required String tooltip,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor, width: 1.2),
        ),
        child: Tooltip(
          message: tooltip,
          child: Icon(icon, color: color, size: 20),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryColor,
        onPressed: _abrirCadastroProduto,
        icon: const Icon(Icons.add_box, color: Colors.white),
        label: const Text('Novo Produto',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              _buildCustomHeader(primaryColor),
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade400, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: TextField(
                  controller: _buscaController,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.black87),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search,
                        color: Colors.black87, size: 28),
                    hintText: 'Buscar por nome, palavras-chave, código ou referência...',
                    hintStyle: TextStyle(
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.normal),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none),
                    suffixIcon: _buscaController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close,
                                color: Colors.grey, size: 20),
                            onPressed: _limparBusca,
                          )
                        : IconButton(
                            icon: const Icon(Icons.arrow_forward,
                                color: Colors.black87, size: 20),
                            onPressed: _carregar,
                          ),
                  ),
                  onChanged: _onBuscaChanged,
                  onSubmitted: (_) => _carregar(),
                ),
              ),
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Todos',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      selected: _filtroEstoque == 'todos',
                      selectedColor: primaryColor,
                      labelStyle: TextStyle(
                          color: _filtroEstoque == 'todos'
                              ? Colors.white
                              : Colors.black87),
                      onSelected: (_) {
                        setState(() => _filtroEstoque = 'todos');
                        _carregar();
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Quase Acabando',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      selected: _filtroEstoque == 'quase_acabando',
                      selectedColor: Colors.orange[800],
                      labelStyle: TextStyle(
                          color: _filtroEstoque == 'quase_acabando'
                              ? Colors.white
                              : Colors.black87),
                      onSelected: (_) {
                        setState(() => _filtroEstoque = 'quase_acabando');
                        _carregar();
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Sem Estoque',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      selected: _filtroEstoque == 'sem_estoque',
                      selectedColor: Colors.red[700],
                      labelStyle: TextStyle(
                          color: _filtroEstoque == 'sem_estoque'
                              ? Colors.white
                              : Colors.black87),
                      onSelected: (_) {
                        setState(() => _filtroEstoque = 'sem_estoque');
                        _carregar();
                      },
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildLista(primaryColor)),
            ],
          ),
        ),
      ),
    );
  }
}
