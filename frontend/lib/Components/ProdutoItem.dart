import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Components/Imagem_Produto_Widget.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Comanda.Controller.dart';
import 'package:pdv_portal/Controller/usuario_controller.dart';
import 'package:pdv_portal/Models/Itens_Grade_model.dart';
import 'package:pdv_portal/Models/grade_produto_model.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:provider/provider.dart';

import 'Grade_produto_widget.dart';

class ProdutoItem extends StatefulWidget {
  final Produtos? produto;
  final int? mesa;
  final int? categoria;

  const ProdutoItem(
      {Key? key, this.produto, this.mesa, required this.categoria})
      : super(key: key);

  @override
  _ProdutoItemState createState() => _ProdutoItemState();
}

class _ProdutoItemState extends State<ProdutoItem> {
  final NumberFormat _currencyFormat =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  @override
  Widget build(BuildContext context) {
    if (widget.produto == null) return const SizedBox();

    final comandaController = Provider.of<ComandaController>(context);
    final usuarioController =
        Provider.of<UsuarioController>(context, listen: false);

    // Verifica quantos deste item já estão no carrinho para mostrar um badge
    var quantidade = comandaController.getQuantidade(widget.produto!.codigo);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            spreadRadius: 1,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            // Se a busca encontrou uma grade específica pelo código de barras, insere diretamente!
            if (widget.produto!.graCodigoMatch != null &&
                widget.produto!.graCodigoMatch! > 0) {
              final gradeObj = GradeProduto(
                codigo: widget.produto!.graCodigoMatch!,
                pro: widget.produto!.codigo,
                valor: widget.produto!.graValorMatch ?? widget.produto!.valor,
                valorDinheiro: widget.produto!.valor_dinheiro,
                valorPrazo: widget.produto!.valorv_prazo,
                tamanho: widget.produto!.graTamSiglaMatch ?? 'Padrão',
                codbarra: widget.produto!.graCodbarraMatch ?? widget.produto!.codbarra,
              );

              comandaController.adicionaItem(
                Produtos(
                  codigo: widget.produto!.codigo,
                  nome: '${widget.produto!.nome} [${gradeObj.tamanho}]',
                  codbarra: gradeObj.codbarra.isNotEmpty
                      ? gradeObj.codbarra
                      : widget.produto!.codbarra,
                  valor: gradeObj.valor > 0
                      ? gradeObj.valor
                      : widget.produto!.valor,
                  categoria: widget.produto!.categoria,
                  grade: gradeObj.codigo,
                  grupo: widget.produto!.grupo,
                  g1_nome: widget.produto!.g1_nome,
                  valors: widget.produto!.valors,
                  valorv_prazo: widget.produto!.valorv_prazo,
                  valor_dinheiro: widget.produto!.valor_dinheiro,
                ),
                '',
                gradeProduto: gradeObj,
                quantidade: 1.0,
                usuario: usuarioController.usuarioLogado.codigo,
              );

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Grade [${gradeObj.tamanho}] de "${widget.produto!.nome}" adicionada ao carrinho.',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  backgroundColor: Colors.green[800],
                  duration: const Duration(seconds: 2),
                ),
              );
              return;
            }

            // Lógica unificada de clique no card
            if (widget.produto!.grade > 0) {
              // Se houver grade, abrir widget de grade
              _buildGradeProduto(widget.produto!);
            } else {
              // Senão, adicionar diretamente
              comandaController.adicionaItem(
                widget.produto!,
                '',
                usuario: usuarioController.usuarioLogado.codigo,
              );
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. ÁREA DA IMAGEM
              Expanded(
                flex: 40,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(16)),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // A Imagem
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(16)),
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: ImagemProdutoWidget(
                              codProduto: widget.produto!.codigo),
                        ),
                      ),

                      // Badge de Código do Produto
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.75),
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 4),
                            ],
                          ),
                          child: Text(
                            "#${widget.produto!.codigo}",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),

                      // Badge de "OPÇÕES" (Se tiver grade)
                      if (widget.produto!.grade > 0)
                        Positioned(
                          bottom: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              "OPÇÕES",
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),

                      // Badge de Quantidade (Mostra se já tem itens no carrinho)
                      if (quantidade > 0)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                                color: Constants.secondaryColor,
                                shape: BoxShape.circle,
                                boxShadow: const [
                                  BoxShadow(
                                      color: Colors.black26, blurRadius: 4)
                                ]),
                            child: Center(
                              child: Text(
                                quantidade.toStringAsFixed(0),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // 2. ÁREA DE TEXTO E INFORMAÇÕES
              Expanded(
                flex: 48,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Tag de Grupo/Categoria (Visual clean)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          "CÓD: ${widget.produto!.codigo}",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),

                      // Nome do Produto
                      Text(
                        widget.produto!.nome,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                          height: 1.15,
                        ),
                      ),

                      // Preço Dinâmico (Reage à tabela ativa)
                      Builder(builder: (context) {
                        final tabela = comandaController.tabelaPreco;
                        double precoExibido = widget.produto!.valor;
                        if (tabela == 'dinheiro' &&
                            widget.produto!.valor_dinheiro > 0) {
                          precoExibido = widget.produto!.valor_dinheiro;
                        } else if (tabela == 'prazo' &&
                            widget.produto!.valorv_prazo > 0) {
                          precoExibido = widget.produto!.valorv_prazo;
                        }

                        return Text(
                          _currencyFormat.format(precoExibido),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: Colors.green[700],
                          ),
                        );
                      }),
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

  Future<void> _buildGradeProduto(Produtos produtos) async {
    final ProdutosService produtosService = ProdutosService();
    var itensList = ValueNotifier<List<ItensGrade>>([]);
    final gradeList = await produtosService.fetchGradesProduto(produtos.codigo);
    itensList.value.add(ItensGrade(
      produto: produtos.codigo,
      nome: produtos.nome,
      quantidade: 1,
      grade: gradeList,
    ));

    showDialog(
      context: context,
      builder: (context) => WidgetGradeProduto(
        itensList: itensList,
        categoria: widget.categoria!,
        produto: widget.produto!,
      ),
    );
  }
}
