import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Utils/search_utils.dart';

/// Diálogo modal para inserção e ajuste de item com quantidade e descontos (% ou R$),
/// baseado no layout de descontos-itens.jpeg do Ganço Vendas Mobile.
class ItemDescontoDialog extends StatefulWidget {
  final Map<String, dynamic> produto;
  final Color primaryColor;
  final Map<String, dynamic>? itemExistente;

  const ItemDescontoDialog({
    Key? key,
    required this.produto,
    required this.primaryColor,
    this.itemExistente,
  }) : super(key: key);

  static Future<Map<String, dynamic>?> exibir(
    BuildContext context, {
    required Map<String, dynamic> produto,
    required Color primaryColor,
    Map<String, dynamic>? itemExistente,
  }) {
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => ItemDescontoDialog(
        produto: produto,
        primaryColor: primaryColor,
        itemExistente: itemExistente,
      ),
    );
  }

  @override
  State<ItemDescontoDialog> createState() => _ItemDescontoDialogState();
}

class _ItemDescontoDialogState extends State<ItemDescontoDialog> {
  final NumberFormat _money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$ ');
  late final TextEditingController _qtdController;
  late final TextEditingController _percDescontoController;
  late final TextEditingController _valDescontoController;
  late final TextEditingController _precoUnitarioController;

  double _quantidade = 1.0;
  double _estoqueFisico = 0.0;
  double _precoUnitario = 0.0;
  double _percDesconto = 0.0;
  double _valDesconto = 0.0;
  double _total = 0.0;

  @override
  void initState() {
    super.initState();
    final p = widget.produto;
    final item = widget.itemExistente;

    _precoUnitario = double.tryParse((item?['valor'] ?? p['valor'] ?? p['valorv'] ?? 0.0).toString()) ?? 0.0;
    _quantidade = double.tryParse((item?['quantidade'] ?? 1.0).toString()) ?? 1.0;
    _estoqueFisico = double.tryParse((p['estoque'] ??
                (item == null ? (p['quantidade'] ?? p['PRO_QUANTIDADE']) : null) ??
                0.0)
            .toString()) ??
        0.0;
    _valDesconto = double.tryParse((item?['desconto'] ?? 0.0).toString()) ?? 0.0;

    if (_precoUnitario > 0 && _valDesconto > 0 && _quantidade > 0) {
      _percDesconto = (_valDesconto / (_precoUnitario * _quantidade)) * 100;
    }

    _qtdController = TextEditingController(text: formatarQuantidade(_quantidade));
    _precoUnitarioController = TextEditingController(text: _precoUnitario.toStringAsFixed(2).replaceAll('.', ','));
    _percDescontoController = TextEditingController(text: _percDesconto.toStringAsFixed(2).replaceAll('.', ','));
    _valDescontoController = TextEditingController(text: _valDesconto.toStringAsFixed(2).replaceAll('.', ','));

    _recalcularTotal();
  }

  @override
  void dispose() {
    _qtdController.dispose();
    _precoUnitarioController.dispose();
    _percDescontoController.dispose();
    _valDescontoController.dispose();
    super.dispose();
  }

  double _parseDecimal(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return 0.0;
    if (clean.contains(',')) {
      final normalized = clean.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(normalized) ?? 0.0;
    }
    return double.tryParse(clean) ?? 0.0;
  }

  void _recalcularTotal() {
    final subtotal = _precoUnitario * _quantidade;
    _total = subtotal - _valDesconto;
    if (_total < 0) _total = 0.0;
    setState(() {});
  }

  void _definirQuantidade(double novaQtd, {bool atualizarCampo = true}) {
    final ajustada = double.parse((novaQtd < 0.001 ? 0.001 : novaQtd).toStringAsFixed(3));
    setState(() {
      _quantidade = ajustada;
      if (atualizarCampo) {
        final txt = formatarQuantidade(_quantidade);
        _qtdController.value = TextEditingValue(
          text: txt,
          selection: TextSelection.collapsed(offset: txt.length),
        );
      }
      if (_percDesconto > 0) {
        _valDesconto = (_precoUnitario * _quantidade) * (_percDesconto / 100);
        _valDescontoController.text = _valDesconto.toStringAsFixed(2).replaceAll('.', ',');
      }
      final subtotal = _precoUnitario * _quantidade;
      _total = subtotal - _valDesconto;
      if (_total < 0) _total = 0.0;
    });
  }

  void _alterarQuantidade(double delta) {
    final nova = double.parse((_quantidade + delta).toStringAsFixed(3));
    if (nova > 0) {
      _definirQuantidade(nova);
    } else if (delta < 0) {
      if (_quantidade > 0.5) {
        _definirQuantidade(0.5);
      } else if (_quantidade > 0.25) {
        _definirQuantidade(0.25);
      } else {
        _definirQuantidade(0.1);
      }
    }
  }

  void _onQuantidadeChanged(String valStr) {
    final parsed = _parseDecimal(valStr);
    setState(() {
      _quantidade = parsed > 0 ? double.parse(parsed.toStringAsFixed(3)) : 0.0;
      if (_percDesconto > 0) {
        _valDesconto = (_precoUnitario * _quantidade) * (_percDesconto / 100);
        _valDescontoController.text = _valDesconto.toStringAsFixed(2).replaceAll('.', ',');
      }
      final subtotal = _precoUnitario * _quantidade;
      _total = subtotal - _valDesconto;
      if (_total < 0) _total = 0.0;
    });
  }

  Widget _buildQuickFractionBtn(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: widget.primaryColor.withValues(alpha: 0.45)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: widget.primaryColor,
          ),
        ),
      ),
    );
  }

  void _onPercDescontoChanged(String valStr) {
    _percDesconto = _parseDecimal(valStr);
    final subtotal = _precoUnitario * _quantidade;
    _valDesconto = subtotal * (_percDesconto / 100);
    _valDescontoController.text = _valDesconto.toStringAsFixed(2).replaceAll('.', ',');
    _recalcularTotal();
  }

  void _onValDescontoChanged(String valStr) {
    _valDesconto = _parseDecimal(valStr);
    final subtotal = _precoUnitario * _quantidade;
    if (subtotal > 0) {
      _percDesconto = (_valDesconto / subtotal) * 100;
      _percDescontoController.text = _percDesconto.toStringAsFixed(2).replaceAll('.', ',');
    }
    _recalcularTotal();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.produto;
    final nome = (p['nome'] ?? p['PRO_NOME'] ?? '').toString().toUpperCase();
    final codigo = p['codigo'] ?? p['PRO_CODIGO'] ?? 0;
    final embalagem = (p['embalagem'] ?? p['pro_embalagem'] ?? 'UN').toString().toUpperCase();
    final estoque = _estoqueFisico;
    final grupo = (p['g1_nome'] ?? p['grupo_nome'] ?? p['categoria_nome'] ?? 'GERAL').toString().toUpperCase();
    final referencia = (p['referencia'] ?? p['pro_referencia'] ?? '').toString();

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      contentPadding: EdgeInsets.zero,
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header corporativo personalizado
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  color: widget.primaryColor.withValues(alpha: 0.10),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: widget.primaryColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.shopping_bag_outlined, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$nome ($embalagem)',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Código #$codigo ${grupo.isNotEmpty ? "• $grupo" : ""}',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (referencia.isNotEmpty) ...[
                      Text(
                        'REFERÊNCIA: $referencia',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Quantidade (com suporte a fracionamento) e Estoque
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'QUANTIDADE (ACEITA FRAÇÕES)',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Material(
                                        color: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                          side: BorderSide(color: Colors.grey.shade300),
                                        ),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () => _alterarQuantidade(-1),
                                          child: SizedBox(
                                            width: 40,
                                            height: 40,
                                            child: Icon(Icons.remove, color: widget.primaryColor, size: 20),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 88,
                                        child: TextFormField(
                                          controller: _qtdController,
                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(RegExp(r'^\d*[,.]?\d{0,3}')),
                                          ],
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                          onTap: () {
                                            _qtdController.selection = TextSelection(
                                              baseOffset: 0,
                                              extentOffset: _qtdController.text.length,
                                            );
                                          },
                                          onChanged: _onQuantidadeChanged,
                                          decoration: InputDecoration(
                                            isDense: true,
                                            filled: true,
                                            fillColor: Colors.white,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(8),
                                              borderSide: BorderSide(color: Colors.grey.shade300),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Material(
                                        color: widget.primaryColor,
                                        borderRadius: BorderRadius.circular(8),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () => _alterarQuantidade(1),
                                          child: const SizedBox(
                                            width: 40,
                                            height: 40,
                                            child: Icon(Icons.add, color: Colors.white, size: 20),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'ESTOQUE FÍSICO',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    formatarQuantidade(estoque),
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: estoque > 0 ? const Color(0xFF0F172A) : Colors.red,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _buildQuickFractionBtn('0,25', () => _definirQuantidade(0.25)),
                              _buildQuickFractionBtn('0,5', () => _definirQuantidade(0.5)),
                              _buildQuickFractionBtn('0,75', () => _definirQuantidade(0.75)),
                              _buildQuickFractionBtn('+0,5', () => _alterarQuantidade(0.5)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Valor Unitário
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Preço Unitário Tabela',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade700),
                        ),
                        Text(
                          _money.format(_precoUnitario),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Descontos: % e R$
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('% Desconto', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _percDescontoController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                onChanged: _onPercDescontoChanged,
                                decoration: InputDecoration(
                                  isDense: true,
                                  suffixText: '%',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Desconto (R\$)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _valDescontoController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                onChanged: _onValDescontoChanged,
                                decoration: InputDecoration(
                                  isDense: true,
                                  prefixText: 'R\$ ',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Total do Item
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: widget.primaryColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: widget.primaryColor.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'SUBTOTAL DO ITEM',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.3),
                          ),
                          Text(
                            _money.format(_total),
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                              color: widget.primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Botões de Ação
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () => Navigator.pop(context, null),
                            child: const Text('Cancelar', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: widget.primaryColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () {
                              final qtdDigitada = _parseDecimal(_qtdController.text);
                              final qtdFinal = qtdDigitada > 0 ? qtdDigitada : _quantidade;
                              if (qtdFinal <= 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text('Informe uma quantidade maior que zero.'),
                                    backgroundColor: Colors.red[800],
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                                return;
                              }
                              final qtdArredondada = double.parse(qtdFinal.toStringAsFixed(3));
                              Navigator.pop(context, {
                                'produto': codigo,
                                'codigo': codigo,
                                'nome': nome,
                                'embalagem': embalagem,
                                'quantidade': qtdArredondada,
                                'estoque': estoque,
                                'valor': _precoUnitario,
                                'desconto': _valDesconto,
                                'total': _total,
                              });
                            },
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Confirmar Item', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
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
