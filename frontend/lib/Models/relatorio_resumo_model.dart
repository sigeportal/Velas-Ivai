class VendasDiaResumo {
  final String data;
  final int quantidade;
  final double total;

  VendasDiaResumo({
    required this.data,
    required this.quantidade,
    required this.total,
  });

  factory VendasDiaResumo.fromJson(Map<String, dynamic> json) {
    return VendasDiaResumo(
      data: json['data'] ?? '',
      quantidade: json['quantidade'] ?? 0,
      total: (json['total'] ?? 0).toDouble(),
    );
  }
}

class ProdutoTopResumo {
  final int codigo;
  final String descricao;
  final double quantidade;
  final double total;

  ProdutoTopResumo({
    required this.codigo,
    required this.descricao,
    required this.quantidade,
    required this.total,
  });

  factory ProdutoTopResumo.fromJson(Map<String, dynamic> json) {
    return ProdutoTopResumo(
      codigo: json['codigo'] ?? 0,
      descricao: json['descricao'] ?? '',
      quantidade: (json['quantidade'] ?? 0).toDouble(),
      total: (json['total'] ?? 0).toDouble(),
    );
  }
}

class RelatorioResumoModel {
  final double totalVendas;
  final int quantidadeVendas;
  final double ticketMedio;

  final double totalCredito;
  final double totalDebito;
  final double saldo;

  final List<VendasDiaResumo> vendasPorDia;
  final List<ProdutoTopResumo> topProdutos;

  RelatorioResumoModel({
    required this.totalVendas,
    required this.quantidadeVendas,
    required this.ticketMedio,
    required this.totalCredito,
    required this.totalDebito,
    required this.saldo,
    required this.vendasPorDia,
    required this.topProdutos,
  });

  factory RelatorioResumoModel.empty() {
    return RelatorioResumoModel(
      totalVendas: 0,
      quantidadeVendas: 0,
      ticketMedio: 0,
      totalCredito: 0,
      totalDebito: 0,
      saldo: 0,
      vendasPorDia: <VendasDiaResumo>[],
      topProdutos: <ProdutoTopResumo>[],
    );
  }
}
