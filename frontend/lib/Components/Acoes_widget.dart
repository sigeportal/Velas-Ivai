import 'package:flutter/material.dart';
import 'package:pdv_portal/Components/AuthPermissionDialog.dart';
import 'package:pdv_portal/Components/adicionais_widget.dart';
import 'package:pdv_portal/Controller/Comanda.Controller.dart';
import 'package:pdv_portal/Controller/complementos_controller.dart';
import 'package:pdv_portal/Models/itens_model.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:provider/provider.dart';
import '../Constants.dart';

class AcoesWidget extends StatefulWidget {
  final Itens item;
  const AcoesWidget({
    Key? key,
    required this.item,
  }) : super(key: key);

  @override
  State<AcoesWidget> createState() => _AcoesWidgetState();
}

class _AcoesWidgetState extends State<AcoesWidget> {
  String _observacao = '';

  Future<Widget?> _telaObservacao(
      ComandaController comandaController, Itens item) async {
    return await showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Observação para o Item',
            style: TextStyle(fontWeight: FontWeight.bold)),
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextFormField(
              initialValue: item.obs ?? '',
              onChanged: (String obs) {
                _observacao = obs;
              },
              autofocus: true,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Ex: Sem cebola, bem passado...',
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.0),
                    borderSide: BorderSide.none),
              ),
            ),
          ),
          Container(
            height: 45,
            width: double.infinity,
            margin: const EdgeInsets.only(left: 16, right: 16, top: 8),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Constants.primaryColor,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  elevation: 0),
              onPressed: () {
                comandaController.adicionaObservacao(item.codigo, _observacao);
                Navigator.pop(context);
              },
              child: const Text(
                'Salvar Observação',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontSize: 16,
                ),
              ),
            ),
          )
        ],
      ),
    );
  }

  Future<void> _telaDescontoItem(
      ComandaController comandaController, Itens item) async {
    final autorizou = await AuthPermissionDialog.checkPermission(
      context,
      'PERM_DESCONTO',
    );
    if (!autorizou) return;

    final index = comandaController.itens.indexOf(item);
    if (index < 0) return;

    String tipoDesconto = 'VALOR'; // 'VALOR' ou 'PORCENTAGEM'
    final txtValor = TextEditingController(
        text: (item.desconto != null && item.desconto! > 0)
            ? item.desconto!.toStringAsFixed(2).replaceAll('.', ',')
            : '');

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: const [
                Icon(Icons.discount_outlined, color: Colors.green),
                SizedBox(width: 8),
                Text('Desconto no Item',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Item: ${item.nome ?? "Produto"}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                        value: 'VALOR',
                        label: Text('R\$ (Valor)'),
                        icon: Icon(Icons.attach_money)),
                    ButtonSegment(
                        value: 'PORCENTAGEM',
                        label: Text('% (Porcento)'),
                        icon: Icon(Icons.percent)),
                  ],
                  selected: {tipoDesconto},
                  onSelectionChanged: (val) {
                    setModalState(() {
                      tipoDesconto = val.first;
                    });
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: txtValor,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: tipoDesconto == 'VALOR'
                        ? 'Desconto em R\$ *'
                        : 'Desconto em % *',
                    hintText: tipoDesconto == 'VALOR' ? 'Ex: 5,00' : 'Ex: 10',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  comandaController.definirDescontoItem(index, 0.0);
                  Navigator.pop(ctx);
                },
                child:
                    const Text('Remover Desconto', style: TextStyle(color: Colors.red)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green[700]),
                onPressed: () {
                  final text = txtValor.text.trim().replaceAll(',', '.');
                  final numVal = double.tryParse(text) ?? 0.0;
                  if (tipoDesconto == 'VALOR') {
                    comandaController.definirDescontoItem(index, numVal);
                  } else {
                    comandaController.definirDescontoItemPorcentagem(
                        index, numVal);
                  }
                  Navigator.pop(ctx);
                },
                child:
                    const Text('Aplicar Desconto', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAcoes(Itens item, ComandaController comandaController) {
    bool hasQuantity = (item.quantidade ?? 0) > 0;
    bool hasDesconto = (item.desconto ?? 0) > 0;

    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
        tooltip: 'Adicionar Desconto no Item',
        onPressed: hasQuantity
            ? () {
                _telaDescontoItem(comandaController, item);
              }
            : null,
        icon: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.discount_outlined,
              size: 24,
              color: hasDesconto
                  ? Colors.green.shade700
                  : (hasQuantity ? Colors.green.shade600 : Colors.grey.shade400),
            ),
            if (hasDesconto)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(width: 4),
      IconButton(
        tooltip: 'Adicionar Observação',
        onPressed: hasQuantity
            ? () {
                _telaObservacao(comandaController, item);
              }
            : null,
        icon: Icon(
          Icons.speaker_notes,
          size: 24,
          color: hasQuantity ? Colors.blue.shade600 : Colors.grey.shade400,
        ),
      ),
      const SizedBox(width: 4),
      IconButton(
        tooltip: 'Complementos e Adicionais',
        onPressed: hasQuantity
            ? () async {
                try {
                  final produtoService = ProdutosService();
                  final produto =
                      await produtoService.fetchProduto(item.produto!);
                  final complementoController = ComplementosController();
                  final complementos = await complementoController
                      .buscaComplementos(grupo: produto.categoria);

                  if (!mounted) return;

                  showDialog(
                    context: context,
                    builder: (context) => AdicionaisWidget(
                      item: item,
                      complementos: complementos,
                    ),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Falha ao buscar adicionais: $e'),
                        backgroundColor: Colors.red),
                  );
                }
              }
            : null,
        icon: Icon(
          Icons.add_circle,
          size: 26,
          color: hasQuantity ? Colors.amber.shade700 : Colors.grey.shade400,
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final comandaController = Provider.of<ComandaController>(context);
    return _buildAcoes(widget.item, comandaController);
  }
}
