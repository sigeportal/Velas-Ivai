import 'package:pdv_portal/Components/IconeCarrinho.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';

import 'package:pdv_portal/Components/ProdutoItem.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Pages/Carrinho_page.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';

class ProdutosPage extends StatefulWidget {
  final int? idCategoria;
  final String? categoria;

  ProdutosPage({
    Key? key,
    required this.idCategoria,
    required this.categoria,
  }) : super(key: key);

  @override
  _ProdutosPageState createState() => _ProdutosPageState();
}

class _ProdutosPageState extends State<ProdutosPage> {
  final produtoService = ProdutosService();
  final ScrollController _scrollController = ScrollController();

  List<Produtos> _produtos = [];
  bool _isLoading = true;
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

  Color _getTextColorForBackground(Color bg) {
    return bg.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;
  }

  @override
  void initState() {
    super.initState();
    _carregarProdutos();

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        if (!_isLoadingMore && _hasMore) {
          _carregarProdutos(isLoadMore: true);
        }
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregarProdutos({bool isLoadMore = false}) async {
    if (!isLoadMore) {
      _currentPage = 1;
      _hasMore = true;
      if (mounted) setState(() => _isLoading = true);
    } else {
      if (_isLoadingMore || !_hasMore) return;
      if (mounted) setState(() => _isLoadingMore = true);
      _currentPage++;
    }

    try {
      // Agora consumimos a API paginada passando o ID do Grupo (Categoria)
      final novos = await produtoService.fetchProdutos(
        grupo: widget.idCategoria,
        page: _currentPage,
        limit: 10,
      );

      if (mounted) {
        setState(() {
          if (isLoadMore) {
            _produtos.addAll(novos);
          } else {
            _produtos = novos;
          }
          _hasMore = novos.length >= 10;
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (!isLoadMore) _produtos = [];
          _isLoading = false;
          _isLoadingMore = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erro ao carregar produtos: $e'),
              backgroundColor: Colors.red[800]),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();
    final textColorOnPrimary = _getTextColorForBackground(primaryColor);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: primaryColor,
        elevation: 2,
        iconTheme: IconThemeData(color: textColorOnPrimary),
        title: Text(
          widget.categoria?.trim() ?? 'Produtos',
          style:
              TextStyle(fontWeight: FontWeight.w900, color: textColorOnPrimary),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: primaryColor))
          : _produtos.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.fastfood_outlined,
                          size: 80, color: Colors.grey[300]),
                      const SizedBox(height: 16),
                      Text('Nenhum produto nesta categoria.',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[600])),
                    ],
                  ),
                )
              : Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  radius: const Radius.circular(8),
                  child: GridView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16.0),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      childAspectRatio: 0.75,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: _produtos.length + (_hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _produtos.length) {
                        return Center(
                            child:
                                CircularProgressIndicator(color: primaryColor));
                      }
                      return ProdutoItem(
                        produto: _produtos[index],
                        categoria: widget.idCategoria ?? 0,
                      );
                    },
                  ),
                ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.black87,
        elevation: 6,
        onPressed: () {
          Navigator.of(context).push(
            CupertinoPageRoute(builder: (_) => CarrinhoPage()),
          );
        },
        child: IconeCarrinho(
          onClick: () => Navigator.of(context).push(
            CupertinoPageRoute(builder: (_) => CarrinhoPage()),
          ),
        ),
      ),
    );
  }
}
