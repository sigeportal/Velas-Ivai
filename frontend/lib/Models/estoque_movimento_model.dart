class EstoqueMovimento {
  final int codigo;
  final String data;
  final String origem;
  final String documento;
  final double quantidade;
  final String tipo;
  final double quantidadeApos;

  EstoqueMovimento({
    required this.codigo,
    required this.data,
    required this.origem,
    required this.documento,
    required this.quantidade,
    required this.tipo,
    required this.quantidadeApos,
  });

  factory EstoqueMovimento.fromJson(Map<String, dynamic> json) {
    return EstoqueMovimento(
      codigo: json['codigo'] ?? 0,
      data: json['data'] ?? '',
      origem: json['origem'] ?? '',
      documento: json['documento'] ?? '',
      quantidade: (json['quantidade'] ?? 0).toDouble(),
      tipo: json['tipo'] ?? '',
      quantidadeApos: (json['quantidade_apos'] ?? 0).toDouble(),
    );
  }
}
