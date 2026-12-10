import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/grade_produto_model.dart';

class GradeItem {
  final int id;
  final String sku;
  final String tamanho;
  final String corAtributo;
  final double preco;
  final double estoque;

  GradeItem({
    required this.id,
    required this.sku,
    required this.tamanho,
    this.corAtributo = 'Padrão',
    required this.preco,
    required this.estoque,
  });

  factory GradeItem.fromMap(Map<String, dynamic> map) {
    return GradeItem(
      id: map['id'] ?? map['codigo'] ?? 0,
      sku: map['sku'] ?? map['codbarra'] ?? 'SKU-${map['id'] ?? map['codigo']}',
      tamanho: map['tamanho'] ?? map['size'] ?? 'M',
      corAtributo:
          map['corAtributo'] ?? map['cor'] ?? map['atributo'] ?? 'Padrão',
      preco: (map['preco'] ?? map['valor'] ?? 0.0).toDouble(),
      estoque: (map['estoque'] ?? map['quantidade'] ?? 0.0).toDouble(),
    );
  }

  factory GradeItem.fromGradeProduto(GradeProduto grade,
      {String sku = '', String cor = 'Padrão', double estoque = 0.0}) {
    return GradeItem(
      id: grade.codigo,
      sku: sku.isNotEmpty ? sku : 'SKU-GRD-${grade.codigo}',
      tamanho: grade.tamanho,
      corAtributo: cor,
      preco: grade.valor,
      estoque: estoque,
    );
  }
}

class GradeSelectorDialog extends StatefulWidget {
  final String produtoNome;
  final List<GradeItem> opcoes;
  final GradeItem? opcaoInicial;

  const GradeSelectorDialog({
    Key? key,
    required this.produtoNome,
    required this.opcoes,
    this.opcaoInicial,
  }) : super(key: key);

  static Future<GradeItem?> selectGrade(
    BuildContext context, {
    required String produtoNome,
    required List<GradeItem> opcoes,
    GradeItem? opcaoInicial,
  }) async {
    return await showDialog<GradeItem>(
      context: context,
      barrierDismissible: true,
      builder: (context) => GradeSelectorDialog(
        produtoNome: produtoNome,
        opcoes: opcoes,
        opcaoInicial: opcaoInicial,
      ),
    );
  }

  @override
  State<GradeSelectorDialog> createState() => _GradeSelectorDialogState();
}

class _GradeSelectorDialogState extends State<GradeSelectorDialog> {
  final NumberFormat _money =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  late GradeItem? _selecionado;

  @override
  void initState() {
    super.initState();
    _selecionado = widget.opcaoInicial ??
        (widget.opcoes.isNotEmpty ? widget.opcoes.first : null);
  }

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade300, width: 1.5),
      ),
      contentPadding: EdgeInsets.zero,
      content: SizedBox(
        width: 550,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabeçalho
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(14)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.grid_view_rounded,
                      color: Colors.white, size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Seleção de Grade / Variação',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.produtoNome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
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

            // Grid de opções
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Escolha o tamanho e atributo desejado:',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (widget.opcoes.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      alignment: Alignment.center,
                      child: const Text(
                        'Nenhuma variação de grade cadastrada para este produto.',
                        style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: GridView.builder(
                        shrinkWrap: true,
                        itemCount: widget.opcoes.length,
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 240,
                          mainAxisExtent: 110,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                        itemBuilder: (context, index) {
                          final item = widget.opcoes[index];
                          final isSelected = _selecionado?.id == item.id;
                          final temEstoque = item.estoque > 0;

                          return InkWell(
                            onTap: () {
                              setState(() {
                                _selecionado = item;
                              });
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? primaryColor.withOpacity(0.12)
                                    : Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? primaryColor
                                      : Colors.grey.shade300,
                                  width: isSelected ? 2.5 : 1.2,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? primaryColor
                                              : Colors.grey.shade800,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          item.tamanho,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: temEstoque
                                              ? Colors.green.shade100
                                              : Colors.red.shade100,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'Est: ${item.estoque.toStringAsFixed(0)}',
                                          style: TextStyle(
                                            color: temEstoque
                                                ? Colors.green.shade900
                                                : Colors.red.shade900,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    'Atributo: ${item.corAtributo}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'SKU: ${item.sku}',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                      Text(
                                        _money.format(item.preco),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.green.shade800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(null),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: BorderSide(color: Colors.grey.shade400),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            'Cancelar',
                            style: TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _selecionado == null
                              ? null
                              : () =>
                                  Navigator.of(context).pop(_selecionado),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            'Confirmar Variação',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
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
    );
  }
}
