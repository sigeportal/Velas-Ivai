class EstoqueItem {
  final int codigo;
  final String nome;
  final double quantidade;
  final double valor;
  final String estado;
  final double estoqueMinimo;

  EstoqueItem({
    required this.codigo,
    required this.nome,
    required this.quantidade,
    required this.valor,
    required this.estado,
    double? estoqueMinimo,
  }) : estoqueMinimo = estoqueMinimo ?? 5.0;

  factory EstoqueItem.fromJson(Map<String, dynamic> json) {
    final rawMin = json['estoqueMinimo'] ?? json['quantidadem'] ?? json['pro_quantidadem'] ?? 5.0;
    return EstoqueItem(
      codigo: json['codigo'] ?? 0,
      nome: json['nome'] ?? '',
      quantidade: (json['quantidade'] ?? 0).toDouble(),
      valor: (json['valor'] ?? 0).toDouble(),
      estado: json['estado'] ?? '',
      estoqueMinimo: (rawMin as num).toDouble(),
    );
  }
}
