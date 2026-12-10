import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Comanda.Controller.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Controller/usuario_controller.dart';
import 'package:pdv_portal/Models/Itens_Grade_model.dart';
import 'package:pdv_portal/Models/grade_produto_model.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/repositories/functions_repository.dart';
import 'package:provider/provider.dart';

class WidgetGradeProduto extends StatefulWidget {
  final Produtos produto;
  final int categoria;
  final ValueNotifier<List<ItensGrade>> itensList;

  const WidgetGradeProduto({
    Key? key,
    required this.produto,
    required this.categoria,
    required this.itensList,
  }) : super(key: key);

  @override
  State<WidgetGradeProduto> createState() => _WidgetGradeProdutoState();
}

class _WidgetGradeProdutoState extends State<WidgetGradeProduto> {
  final produtosService = ProdutosService();
  final NumberFormat _moneyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final FocusNode _focusNode = FocusNode();

  String _idAgrupamento = '';
  List<GradeProduto> _grades = [];
  int _selectedIndex = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _inicializarDialog();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  Future<void> _inicializarDialog() async {
    try {
      final repository = FunctionsRepository();
      try {
        final idResp = await repository.fetchIncrementaGenerator('GEN_ID_AGRUPAMENTO');
        _idAgrupamento = idResp.toString();
      } catch (_) {
        _idAgrupamento = DateTime.now().millisecondsSinceEpoch.toString();
      }

      final listaGrades = await produtosService.fetchGradesProduto(widget.produto.codigo);

      if (!mounted) return;

      setState(() {
        _grades = listaGrades;
        _isLoading = false;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_focusNode.canRequestFocus) {
          _focusNode.requestFocus();
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _grades = [];
        _isLoading = false;
      });
    }
  }

  void _confirmarSelecaoGrade(GradeProduto grade) {
    final comandaController = Provider.of<ComandaController>(context, listen: false);
    final usuarioController = Provider.of<UsuarioController>(context, listen: false);

    comandaController.adicionaItem(
      Produtos(
        codigo: widget.produto.codigo,
        nome: '${widget.produto.nome} [${grade.tamanho}]',
        codbarra: widget.produto.codbarra.isNotEmpty
            ? widget.produto.codbarra
            : '78960000${widget.produto.codigo}',
        valor: grade.valor,
        categoria: widget.categoria,
        grade: grade.codigo,
        grupo: widget.produto.grupo,
        g1_nome: widget.produto.g1_nome,
        // Repassa preços originais para que o ComandaController calcule corretamente
        valors: widget.produto.valors,
        valorv_prazo: widget.produto.valorv_prazo,
        valor_dinheiro: widget.produto.valor_dinheiro,
      ),
      _idAgrupamento,
      gradeProduto: grade,
      quantidade: 1.0,
      usuario: usuarioController.usuarioLogado.codigo,
    );

    Navigator.pop(context);
  }

  void _handleKeyEvent(RawKeyEvent event) {
    if (event is! RawKeyDownEvent) return;

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (_selectedIndex < _grades.length - 1) {
        setState(() {
          _selectedIndex++;
        });
      }
    } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      if (_selectedIndex > 0) {
        setState(() {
          _selectedIndex--;
        });
      }
    } else if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (_grades.isNotEmpty && _selectedIndex >= 0 && _selectedIndex < _grades.length) {
        _confirmarSelecaoGrade(_grades[_selectedIndex]);
      }
    } else if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    return RawKeyboardListener(
      focusNode: _focusNode,
      onKey: _handleKeyEvent,
      child: Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.grey.shade300, width: 1.5),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Container(
          width: 580,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Cabeçalho Moderno da Aplicação
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.style_rounded, color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Seleção de Grade / Tamanho',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.produto.nome.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Conteúdo: Lista de Opções de Grade no Padrão do Sistema
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Selecione a opção desejada para adicionar ao carrinho:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),

                    _isLoading
                        ? const SizedBox(
                            height: 160,
                            child: Center(
                              child: CircularProgressIndicator(),
                            ),
                          )
                        : _grades.isEmpty
                            ? Container(
                                padding: const EdgeInsets.all(28),
                                alignment: Alignment.center,
                                child: const Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.inventory_2_outlined, size: 44, color: Colors.grey),
                                    SizedBox(height: 10),
                                    Text(
                                      'Nenhuma variação de grade cadastrada para esta mercadoria.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                  ],
                                ),
                              )
                            : ConstrainedBox(
                                constraints: const BoxConstraints(maxHeight: 320),
                                child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: _grades.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final grade = _grades[index];
                                final isSelected = index == _selectedIndex;
                                final codBarras = widget.produto.codbarra.isNotEmpty
                                    ? widget.produto.codbarra
                                    : '78960000${widget.produto.codigo}';

                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      _selectedIndex = index;
                                    });
                                    _confirmarSelecaoGrade(grade);
                                  },
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? primaryColor.withOpacity(0.1)
                                          : Colors.grey.shade50,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isSelected
                                            ? primaryColor
                                            : Colors.grey.shade300,
                                        width: isSelected ? 2.2 : 1.2,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        // Badge do Tamanho
                                        Container(
                                          width: 46,
                                          height: 46,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? primaryColor
                                                : Colors.grey.shade800,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            grade.tamanho,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 18,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 14),

                                        // Detalhes do SKU / Código
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${widget.produto.nome} [${grade.tamanho}]',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                  color: Colors.black87,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'Cód. Pro: ${widget.produto.codigo}  |  Grade: ${grade.codigo}  |  EAN: $codBarras',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey.shade600,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                        // Preco
                                        Builder(builder: (context) {
                                          final comandaCtrl = Provider.of<ComandaController>(context);
                                          final tabela = comandaCtrl.tabelaPreco;
                                          double precoExibido = grade.valor;
                                          if (tabela == 'dinheiro' && widget.produto.valor > 0) {
                                            double fator = (widget.produto.valors > 0 ? widget.produto.valors : widget.produto.valor) / widget.produto.valor;
                                            precoExibido = grade.valor * fator;
                                          } else if (tabela == 'prazo' && widget.produto.valor > 0) {
                                            double fator = (widget.produto.valorv_prazo > 0 ? widget.produto.valorv_prazo : widget.produto.valor) / widget.produto.valor;
                                            precoExibido = grade.valor * fator;
                                          }
                                          return Text(
                                            _moneyFormat.format(precoExibido),
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.green.shade800,
                                            ),
                                          );
                                        }),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                    const SizedBox(height: 20),

                    // Rodapé com botões de ação e atalhos
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close, size: 18),
                            label: const Text('ESC - Cancelar',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(color: Colors.grey.shade400),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _grades.isEmpty
                                ? null
                                : () => _confirmarSelecaoGrade(_grades[_selectedIndex]),
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('ENTER - Confirmar',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
