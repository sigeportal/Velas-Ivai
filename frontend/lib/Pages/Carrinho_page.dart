import 'package:pdv_portal/Components/Acoes_widget.dart';
import 'package:pdv_portal/Components/AuthPermissionDialog.dart';
import 'package:pdv_portal/Components/Item_Lista_widget.dart';
import 'package:pdv_portal/Models/itens_model.dart';
import 'package:flutter/material.dart';

import 'package:pdv_portal/Controller/Comanda.Controller.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Pages/Tela_carregamento_page.dart';
import 'package:provider/provider.dart';

class CarrinhoPage extends StatefulWidget {
  CarrinhoPage({
    Key? key,
  }) : super(key: key);

  @override
  _CarrinhoPageState createState() => _CarrinhoPageState();
}

class _CarrinhoPageState extends State<CarrinhoPage> {
  var f = NumberFormat('##0.00', 'pt_BR');

  @override
  Widget build(BuildContext context) {
    final comandaController = Provider.of<ComandaController>(context);

    _confirmarSalvamento() {
      showDialog(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text('Confirmar Comanda?', textAlign: TextAlign.center),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: Text('Cancelar',
                      style: TextStyle(
                        color: Colors.redAccent,
                      )),
                ),
                SizedBox(
                  width: 30,
                ),
                TextButton(
                  onPressed: () async {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => TelaCarregamento(
                          messageAwait: 'Aguarde enviando comanda...',
                          messageSuccess: 'Comanda enviada com sucesso!',
                          messageError: 'Erro ao enviar comanda!',
                          finalization: false,
                        ),
                      ),
                    );
                  },
                  child: Text(
                    'Confirmar',
                    style: TextStyle(color: Colors.green),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    _buildComplementos(Itens item) {
      return item.complementos!.isNotEmpty
          ? Column(
              mainAxisSize: MainAxisSize.max,
              children: item.complementos!
                  .map(
                    (e) => ListTile(
                      visualDensity: VisualDensity(vertical: 0.1),
                      dense: true,
                      title: Text(
                        ' +  ${e.nome}',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: Text(
                        '${e.quantidade.toString()} * ${f.format(e.valor)} = ${f.format(e.quantidade! * e.valor)}',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  )
                  .toList(),
            )
          : SizedBox();
    }

    _confirmarExclusao(Itens item) async {
      return showDialog(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(
            'Deseja excluir este item?',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: Text(
                'Cancelar',
                style: TextStyle(color: Colors.red),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: Text(
                'Confirmar',
                style: TextStyle(color: Colors.green),
              ),
            ),
          ],
        ),
      ).then((confirmar) {
        if (confirmar == true) {
          Provider.of<ComandaController>(context, listen: false)
              .removeItemCarrinho(item);
          setState(() {});
        }
      });
    }

    _buildObservacao(Itens item) {
      return item.obs != null && item.obs!.isNotEmpty
          ? ListTile(
              title: Text(
                'Observação:',
                style: TextStyle(fontSize: 15),
              ),
              subtitle: Text(
                item.obs ?? '',
                style: TextStyle(fontSize: 15),
              ),
            )
          : SizedBox();
    }

    _buildTotal(Itens item) {
      double totalComplementos = 0;

      for (var item in item.complementos!) {
        totalComplementos += item.valor * item.quantidade;
      }

      return ListTile(
        title: Text(
          'Total: ',
          textAlign: TextAlign.end,
        ),
        trailing: Text(f.format(item.valor! + totalComplementos)),
      );
    }

    Widget _itemLista(Itens item) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ItemListaWidget(item: item, onDelete: _confirmarExclusao),
          _buildComplementos(item),
          item.complementos!.length > 0 ? _buildTotal(item) : SizedBox(),
          Row(
            children: [
              Expanded(child: _buildObservacao(item)),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: AcoesWidget(item: item),
              ),
            ],
          ),
        ],
      );
    }

    _buildList(List<Itens> itens) {
      return Flexible(
        child: ListView.builder(
          itemCount: itens.length,
          itemBuilder: (context, index) => Card(
            margin: EdgeInsets.all(1),
            elevation: 5,
            child: _itemLista(itens[index]),
          ),
        ),
      );
    }

    Future<void> _abrirModalDescontoGeral() async {
      String tipoDesconto = 'VALOR';
      final txtValor = TextEditingController(
          text: comandaController.descontoGeral > 0
              ? comandaController.descontoGeral.toStringAsFixed(2).replaceAll('.', ',')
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
                  Icon(Icons.discount_rounded, color: Colors.green),
                  SizedBox(width: 8),
                  Text('Desconto Geral na Venda',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Subtotal Itens: R\$ ${f.format(comandaController.subtotalBrutoComanda - comandaController.totalDescontosItens)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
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
                          ? 'Desconto Geral em R\$ *'
                          : 'Desconto Geral em % *',
                      hintText: tipoDesconto == 'VALOR' ? 'Ex: 10,00' : 'Ex: 5',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    comandaController.definirDescontoGeral(0.0);
                    Navigator.pop(ctx);
                  },
                  child: const Text('Remover Desconto',
                      style: TextStyle(color: Colors.red)),
                ),
                ElevatedButton(
                  style:
                      ElevatedButton.styleFrom(backgroundColor: Colors.green[700]),
                  onPressed: () {
                    final text = txtValor.text.trim().replaceAll(',', '.');
                    final numVal = double.tryParse(text) ?? 0.0;
                    if (tipoDesconto == 'VALOR') {
                      comandaController.definirDescontoGeral(numVal);
                    } else {
                      comandaController.definirDescontoGeralPorcentagem(numVal);
                    }
                    Navigator.pop(ctx);
                  },
                  child: const Text('Aplicar Desconto',
                      style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        ),
      );
    }

    return WillPopScope(
      onWillPop: () async => true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Carrinho'),
          actions: [
            if (!comandaController.isEmpty)
              IconButton(
                icon: const Icon(Icons.discount_rounded, color: Colors.amber),
                tooltip: 'Desconto Geral na Venda',
                onPressed: _abrirModalDescontoGeral,
              ),
          ],
        ),
        body: Column(
          children: [
            Consumer<ComandaController>(
              builder: (context, comanda, _) {
                return comanda.itens.isNotEmpty
                    ? _buildList(comanda.itens)
                    : const Center(
                        child: Text(
                          'Não há itens!',
                          style: TextStyle(color: Colors.black),
                        ),
                      );
              },
            ),
            if (!comandaController.isEmpty)
              Consumer<ComandaController>(builder: (context, comanda, _) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    border: Border(top: BorderSide(color: Colors.grey.shade300)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Subtotal:', style: TextStyle(fontSize: 14, color: Colors.grey)),
                          Text('R\$ ${f.format(comanda.subtotalBrutoComanda)}', style: const TextStyle(fontSize: 14)),
                        ],
                      ),
                      if (comanda.totalDescontosItens > 0)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Descontos nos Itens:', style: TextStyle(fontSize: 14, color: Colors.green)),
                            Text('- R\$ ${f.format(comanda.totalDescontosItens)}', style: const TextStyle(fontSize: 14, color: Colors.green, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      if (comanda.descontoGeral > 0)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Desconto Geral Venda:', style: TextStyle(fontSize: 14, color: Colors.green)),
                            Text('- R\$ ${f.format(comanda.descontoGeral)}', style: const TextStyle(fontSize: 14, color: Colors.green, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      const Divider(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Text('TOTAL: ', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                              IconButton(
                                icon: const Icon(Icons.discount_outlined, color: Colors.green, size: 22),
                                tooltip: 'Conceder Desconto Geral',
                                onPressed: _abrirModalDescontoGeral,
                              ),
                            ],
                          ),
                          Text('R\$ ${f.format(comanda.valorComanda)}', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.green[800])),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            if (!comandaController.isEmpty)
              Container(
                decoration: const BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
                margin: const EdgeInsets.all(10),
                width: double.infinity,
                height: 50,
                child: TextButton(
                  onPressed: () {
                    _confirmarSalvamento();
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Text(
                        'Enviar Comanda',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      SizedBox(width: 10),
                      Icon(Icons.send, color: Colors.white),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
