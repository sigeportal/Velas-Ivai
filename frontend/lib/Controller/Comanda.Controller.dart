import 'package:pdv_portal/Models/comanda_model.dart';
import 'package:pdv_portal/Models/complementos_model.dart';
import 'package:pdv_portal/Models/grade_produto_model.dart';
import 'package:pdv_portal/Models/itens_model.dart';
import 'package:pdv_portal/Models/niveis_model.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Services/ComandaService.dart';
import 'package:pdv_portal/Services/VendaService.dart';
import 'package:flutter/cupertino.dart';

class ComandaController extends ChangeNotifier {
  List<Itens> itens = [];

  // Tabela de Preço Ativa: 'dinheiro', 'vista' (padrão) ou 'prazo'
  String _tabelaPreco = 'vista';
  String get tabelaPreco => _tabelaPreco;

  void alterarTabelaPreco(String novaTabela) {
    if (_tabelaPreco == novaTabela) return;
    _tabelaPreco = novaTabela;

    for (var item in itens) {
      if (_tabelaPreco == 'dinheiro') {
        item.valor = item.valorOriginalDinheiro ?? item.valor;
      } else if (_tabelaPreco == 'prazo') {
        item.valor = item.valorOriginalPrazo ?? item.valor;
      } else {
        item.valor = item.valorOriginalVista ?? item.valor;
      }
    }
    notifyListeners();
  }

  // Desconto Geral Concedido no Fechamento da Venda (R$)
  double _descontoGeral = 0.0;
  double get descontoGeral => _descontoGeral;

  void definirDescontoGeral(double valor) {
    _descontoGeral = valor < 0 ? 0.0 : valor;
    notifyListeners();
  }

  void definirDescontoGeralPorcentagem(double percentual) {
    final subtotal = subtotalBrutoComanda - totalDescontosItens;
    if (subtotal > 0 && percentual > 0) {
      _descontoGeral = subtotal * (percentual / 100.0);
    } else {
      _descontoGeral = 0.0;
    }
    notifyListeners();
  }

  void definirDescontoItem(int index, double valorDesconto) {
    if (index >= 0 && index < itens.length) {
      itens[index].desconto = valorDesconto < 0 ? 0.0 : valorDesconto;
      notifyListeners();
    }
  }

  void definirDescontoItemPorcentagem(int index, double percentual) {
    if (index >= 0 && index < itens.length) {
      final item = itens[index];
      final valUnit = (item.valor ?? 0.0) * (item.quantidade ?? 1.0);
      if (valUnit > 0 && percentual > 0) {
        item.desconto = valUnit * (percentual / 100.0);
      } else {
        item.desconto = 0.0;
      }
      notifyListeners();
    }
  }

  void resetarDescontos() {
    _descontoGeral = 0.0;
    for (var item in itens) {
      item.desconto = 0.0;
    }
    notifyListeners();
  }

  double get subtotalBrutoComanda {
    double soma = 0.0;
    for (var item in itens) {
      double valorItemBase = (item.valor ?? 0.0).toDouble();
      double valorAdicionais = 0.0;

      if (item.complementos != null && item.complementos!.isNotEmpty) {
        for (var comp in item.complementos!) {
          double valComp = (comp.valor).toDouble();
          double qtdComp = (comp.quantidade ?? 1).toDouble();
          valorAdicionais += (valComp * qtdComp);
        }
      }

      if (item.opcoesNiveis != null && item.opcoesNiveis!.isNotEmpty) {
        for (var op in item.opcoesNiveis!) {
          double valOp = (op.valorAdicional).toDouble();
          double qtdOp = (op.quantidade ?? 1).toDouble();
          valorAdicionais += (valOp * qtdOp);
        }
      }

      double quantidadeItem = (item.quantidade ?? 1.0).toDouble();
      if (quantidadeItem == 0) quantidadeItem = 1.0;

      soma += ((valorItemBase + valorAdicionais) * quantidadeItem);
    }
    return soma;
  }

  double get totalDescontosItens {
    double totalDesc = 0.0;
    for (var item in itens) {
      totalDesc += (item.desconto ?? 0.0);
    }
    return totalDesc;
  }

  double get totalDescontos => totalDescontosItens + _descontoGeral;

  double get valorComanda {
    final finalValue = subtotalBrutoComanda - totalDescontosItens - _descontoGeral;
    return finalValue < 0.0 ? 0.0 : finalValue;
  }

  double getQuantidade(int produto) {
    double quantidade = 0;
    for (var element in itens) {
      if (element.produto == produto) {
        quantidade += element.quantidade!;
      }
    }
    return quantidade;
  }

  int get totalItens => itens.length;
  bool get isEmpty => itens.isEmpty;

  void carregarItensDaComanda(List<Itens> itensDoBanco) {
    itens.clear();
    itens.addAll(itensDoBanco);
    notifyListeners();
  }

  void adicionaItem(Produtos produto, String idAgrupamento,
      {GradeProduto? gradeProduto,
      double quantidade = 1.0,
      required int usuario}) {
    // Valores base dos preços do produto principal
    double precoDinheiro = (produto.valor_dinheiro > 0) ? produto.valor_dinheiro : produto.valor;
    double precoVista = produto.valor;
    double precoPrazo = (produto.valorv_prazo > 0) ? produto.valorv_prazo : produto.valor;

    // Se for grade, usamos os valores da grade, aplicando proporção apenas como fallback
    if (gradeProduto != null) {
      precoVista = gradeProduto.valor;
      
      if (gradeProduto.valorDinheiro > 0) {
        precoDinheiro = gradeProduto.valorDinheiro;
      } else if (produto.valor > 0) {
        final double fatorDinheiro = precoDinheiro / produto.valor;
        precoDinheiro = gradeProduto.valor * fatorDinheiro;
      } else {
        precoDinheiro = gradeProduto.valor;
      }

      if (gradeProduto.valorPrazo > 0) {
        precoPrazo = gradeProduto.valorPrazo;
      } else if (produto.valor > 0) {
        final double fatorPrazo = precoPrazo / produto.valor;
        precoPrazo = gradeProduto.valor * fatorPrazo;
      } else {
        precoPrazo = gradeProduto.valor;
      }
    }

    // Define o valor ativo baseado na tabela ativa
    double valorAtivo = precoVista;
    if (_tabelaPreco == 'dinheiro') {
      valorAtivo = precoDinheiro;
    } else if (_tabelaPreco == 'prazo') {
      valorAtivo = precoPrazo;
    }

    itens.add(
      Itens(
        codigo: DateTime.now().millisecondsSinceEpoch,
        produto: produto.codigo,
        quantidade: quantidade,
        valor: valorAtivo,
        valorOriginalDinheiro: precoDinheiro,
        valorOriginalVista: precoVista,
        valorOriginalPrazo: precoPrazo,
        nome: produto.nome,
        grade: produto.grade,
        codGrupo: produto.grupo,
        gradeProduto: gradeProduto,
        usuario: usuario,
        idAgrupamento: (gradeProduto != null) ? idAgrupamento : '',
        complementos: [],
        opcoesNiveis: [],
        isBebida: produto.g1_nome.toLowerCase().contains('bebida'),
        isPastel: produto.g1_nome.toLowerCase().contains('past'),
      ),
    );

    notifyListeners();
  }

  void clear() {
    itens.clear();
    notifyListeners();
  }

  void removeItem(int? codProduto) {
    var index = itens.lastIndexWhere((e) => e.produto == codProduto);
    if (index != -1) {
      itens.removeAt(index);
      notifyListeners();
    }
  }

  void removeItemCarrinho(Itens item) {
    itens.remove(item);
    notifyListeners();
  }

  void diminuirQuantidade(int? codigo) {
    var index = itens.lastIndexWhere((e) => e.produto == codigo);

    if (index != -1) {
      var item = itens[index];
      if ((item.quantidade ?? 0) > 1) {
        item.quantidade = item.quantidade! - 1.0;
      } else {
        itens.removeAt(index);
      }
    }
    notifyListeners();
  }

  // --- NOVA FUNÇÃO PARA DEFINIR UMA QUANTIDADE EXATA DIGITADA ---
  void alterarQuantidadeItem(int? codigoUnicoDoItem, double novaQuantidade) {
    var indice =
        itens.indexWhere((element) => element.codigo == codigoUnicoDoItem);
    if (indice != -1) {
      if (novaQuantidade <= 0) {
        itens.removeAt(indice); // Remove do carrinho se zerar a quantidade
      } else {
        itens[indice].quantidade = novaQuantidade;
      }
      notifyListeners();
    }
  }

  // --- FUNÇÃO CORRIGIDA PARA ENVIAR APENAS ITENS NOVOS ---
  Future<bool> insereComanda(int? mesa) async {
    final comandaService = ComandaService();
    var resultado = false;
    try {
      // 1. Busca como a comanda está lá no banco atualmente
      var comandaExistente = await comandaService.fetchComanda(mesa);

      var comanda = Comanda();
      comanda.mesa = mesa;
      comanda.valor = valorComanda; // Envia o valor atualizado e recalculado

      if (comandaExistente.itens == null || comandaExistente.itens!.isEmpty) {
        // Se o banco retornou vazio, é uma COMANDA NOVA, envia tudo.
        comanda.itens = [...itens];
        resultado = await comandaService.criaComanda(comanda);
      } else {
        // Se a comanda JÁ EXISTE, filtramos a lista.
        // O segredo: Se o código do item local NÃO existir na lista do banco, é porque ele é NOVO.
        List<Itens> itensNovos = itens.where((itemLocal) {
          return !comandaExistente.itens!
              .any((itemBanco) => itemBanco.codigo == itemLocal.codigo);
        }).toList();

        // Envia apenas o delta (o que for novo) para o PUT
        comanda.itens = itensNovos;

        resultado = await comandaService.atualizarComanda(comanda);
      }

      if (resultado) {
        clear(); // Limpa o carrinho após enviar para a cozinha
      }
      return resultado;
    } catch (e) {
      throw Exception(e);
    }
  }

  void adicionaObservacao(int? codItem, String obs) {
    var indice = itens.indexWhere((element) => element.codigo == codItem);
    if (indice != -1) {
      itens[indice].obs = obs;
      notifyListeners();
    }
  }

  void adicionaComplementos(int? codItem, List<Complementos> complementos) {
    var indice = itens.indexWhere((element) => element.codigo == codItem);
    if (indice != -1) {
      itens[indice].complementos = List.from(complementos);
      notifyListeners();
    }
  }

  void adicionaOpcoesNivel(int? codItem, List<OpcaoNivel> opcoes) {
    var indice = itens.indexWhere((element) => element.codigo == codItem);
    if (indice != -1) {
      itens[indice].opcoesNiveis = List.from(opcoes);
      notifyListeners();
    }
  }

  Future<bool> deletarItemComanda(int codigo) async {
    final comandaService = ComandaService();
    try {
      final result = await comandaService.deletarItemComanda(codigo);
      return result;
    } catch (e) {
      throw Exception(e);
    }
  }

  Future<Comanda> buscaComanda(int codigo) async {
    final comandaService = ComandaService();
    try {
      final result = await comandaService.fetchComanda(codigo);
      return result;
    } catch (e) {
      throw Exception(e);
    }
  }

  Future<Map<String, dynamic>> inserirVenda(
      Map<String, dynamic> vendaData) async {
    final vendaService = VendaService();
    try {
      final resultado = await vendaService.inserirVenda(vendaData);
      notifyListeners();
      return resultado;
    } catch (e) {
      throw Exception('Erro ao inserir venda: $e');
    }
  }
}
