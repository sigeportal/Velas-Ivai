import 'dart:async';
import 'package:dio/dio.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ConsultaProdutosPage extends StatefulWidget {
  final VoidCallback?
      onOpenDrawer; // Permite abrir o menu lateral se necessário

  const ConsultaProdutosPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  _ConsultaProdutosPageState createState() => _ConsultaProdutosPageState();
}

class _ConsultaProdutosPageState extends State<ConsultaProdutosPage> {
  final produtoService = ProdutosService();
  final TextEditingController _buscaController = TextEditingController();
  final FocusNode _buscaFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final NumberFormat f = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  Timer? _buscaDebounce;
  CancelToken? _cancelToken;
  int _searchToken =
      0; // Ajuda a cancelar buscas antigas se o user digitar rápido

  List<Produtos> _produtos = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _currentPage = 1;

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  static const int _pageSize = 15;

  @override
  void initState() {
    super.initState();
    _carregarProdutos();

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        if (!_isLoading && !_isLoadingMore && _hasMore) {
          _carregarProdutos(isLoadMore: true);
        }
      }
    });
  }

  @override
  void dispose() {
    _buscaController.dispose();
    _buscaFocusNode.dispose();
    _scrollController.dispose();
    _buscaDebounce?.cancel();
    _cancelToken?.cancel();
    super.dispose();
  }

  // CARREGAMENTO E BUSCA PAGINADA (Página Inicial, Pesquisa e Infinite Scroll)
  Future<void> _carregarProdutos({bool isLoadMore = false}) async {
    if (isLoadMore) {
      if (_isLoading || _isLoadingMore || !_hasMore) return;
      if (mounted) setState(() => _isLoadingMore = true);
      _currentPage++;
    } else {
      _searchToken++;
      _cancelToken?.cancel();
      _cancelToken = CancelToken();
      _currentPage = 1;
      _hasMore = true;
      if (mounted) setState(() => _isLoading = true);
    }

    final currentToken = _searchToken;
    final requestCancelToken = _cancelToken;
    final termo = _buscaController.text.trim();

    try {
      final novos = await produtoService.fetchProdutos(
        page: _currentPage,
        limit: _pageSize,
        busca: termo.isNotEmpty ? termo : null,
        cancelToken: requestCancelToken,
      );

      if (currentToken == _searchToken && mounted) {
        setState(() {
          if (isLoadMore) {
            final existentes = _produtos.map((e) => e.codigo).toSet();
            for (final prod in novos) {
              if (!existentes.contains(prod.codigo)) {
                _produtos.add(prod);
              }
            }
          } else {
            _produtos = novos;
          }
          _hasMore = novos.length >= _pageSize;
          _isLoading = false;
          _isLoadingMore = false;
        });

        if (!isLoadMore && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      }
    } on DioException catch (error) {
      if (error.type == DioExceptionType.cancel) return;
      if (currentToken == _searchToken && mounted) {
        if (isLoadMore && _currentPage > 1) _currentPage--;
        setState(() {
          if (!isLoadMore) _produtos = [];
          _isLoading = false;
          _isLoadingMore = false;
        });
        _mostrarErroConexao();
      }
    } catch (error) {
      if (currentToken == _searchToken && mounted) {
        if (isLoadMore && _currentPage > 1) _currentPage--;
        setState(() {
          if (!isLoadMore) _produtos = [];
          _isLoading = false;
          _isLoadingMore = false;
        });
        _mostrarErroConexao();
      }
    }
  }

  void _mostrarErroConexao() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: const [
            Icon(Icons.error_outline, color: Colors.white),
            SizedBox(width: 10),
            Expanded(
                child: Text(
                    'Erro ao buscar produtos!\nVerifique a ligação com o Servidor.',
                    style: TextStyle(fontWeight: FontWeight.bold))),
          ],
        ),
        backgroundColor: Colors.red[800],
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _onBuscaChanged(String texto) {
    _buscaDebounce?.cancel();
    _buscaDebounce = Timer(const Duration(milliseconds: 500), () {
      _carregarProdutos(isLoadMore: false);
    });
  }

  void _onScannerSubmit(String texto) {
    _buscaDebounce?.cancel();
    _carregarProdutos(isLoadMore: false);
  }

  void _limparBusca() {
    _buscaController.clear();
    _carregarProdutos(isLoadMore: false);
    _buscaFocusNode.requestFocus();
  }

  // CABEÇALHO CUSTOMIZADO
  Widget _buildCustomHeader(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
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
                Icon(Icons.price_check, color: primaryColor, size: 28),
                const SizedBox(width: 10),
                const Text(
                  "Consulta de Preços",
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
            icon: Icon(Icons.refresh, color: Colors.grey[800], size: 28),
            tooltip: 'Atualizar Base',
            onPressed: () {
              _buscaController.clear();
              _carregarProdutos(isLoadMore: false);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildListaProdutos(Color primaryColor) {
    if (_isLoading) {
      return Center(
          child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: primaryColor),
          const SizedBox(height: 16),
          const Text('A pesquisar na base de dados...',
              style:
                  TextStyle(fontWeight: FontWeight.bold, color: Colors.black54))
        ],
      ));
    }

    if (_produtos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off_rounded, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text('Nenhum produto encontrado.',
                style: TextStyle(
                    fontSize: 18,
                    color: Colors.grey[500],
                    fontWeight: FontWeight.bold)),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: _produtos.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _produtos.length) {
          return const Padding(
            padding: EdgeInsets.all(16.0),
            child:
                Center(child: CircularProgressIndicator(color: Colors.black87)),
          );
        }

        final produto = _produtos[index];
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
                  offset: const Offset(0, 2))
            ],
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            title: Text(
              produto.nome,
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.black87),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6.0),
              child: Row(
                children: [
                  Icon(Icons.qr_code_2, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    produto.codbarra.isNotEmpty
                        ? produto.codbarra
                        : 'Cód: ${produto.codigo}',
                    style: TextStyle(
                        color: Colors.grey[800],
                        fontSize: 14,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: primaryColor.withOpacity(0.3), width: 1.5),
              ),
              child: Text(
                f.format(produto.valor),
                style: TextStyle(
                  color: primaryColor.computeLuminance() > 0.5
                      ? Colors.black87
                      : primaryColor,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // Fundo suave moderno
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              _buildCustomHeader(primaryColor),

              // BARRA DE PESQUISA MODERNA
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade400, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: TextFormField(
                  controller: _buscaController,
                  focusNode: _buscaFocusNode,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(
                      fontSize: 18,
                      color: Colors.black87,
                      fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    prefixIcon: Icon(Icons.qr_code_scanner,
                        color: Colors.black87, size: 28),
                    hintText: 'Nome, código ou cód. barras (Enter leitor)',
                    hintStyle: TextStyle(
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.normal),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(vertical: 20),
                    suffixIcon: _buscaController.text.isNotEmpty
                        ? IconButton(
                            onPressed: _limparBusca,
                            icon: const Icon(Icons.close,
                                color: Colors.black87, size: 28),
                          )
                        : null,
                  ),
                  onChanged: _onBuscaChanged,
                  onFieldSubmitted: _onScannerSubmit,
                ),
              ),

              Expanded(child: _buildListaProdutos(primaryColor)),
            ],
          ),
        ),
      ),
    );
  }
}
