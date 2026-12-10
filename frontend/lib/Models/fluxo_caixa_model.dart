class FluxoCaixaLancamento {
  final int codigo;
  final String data;
  final String dataHora;
  final String descricao;
  final String nome;
  final double credito;
  final double debito;
  final int pdv;

  FluxoCaixaLancamento({
    required this.codigo,
    required this.data,
    required this.dataHora,
    required this.descricao,
    required this.nome,
    required this.credito,
    required this.debito,
    required this.pdv,
  });

  factory FluxoCaixaLancamento.fromJson(Map<String, dynamic> json) {
    // Helper para converter qualquer valor numérico para int (seguro em AOT release)
    int toInt(dynamic v) {
      if (v == null) return 0;
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v.toString()) ?? 0;
    }

    // Helper para converter qualquer valor para double (seguro em AOT release)
    double toDouble(dynamic v) {
      if (v == null) return 0.0;
      if (v is double) return v;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString().replaceAll(',', '.')) ?? 0.0;
    }

    return FluxoCaixaLancamento(
      codigo: toInt(json['codigo'] ?? json['Codigo']),
      data: (json['data'] ?? json['Data'] ?? '').toString(),
      dataHora: (json['data_hora'] ?? json['DataHora'] ?? '').toString(),
      descricao: (json['descricao'] ?? json['Descricao'] ?? '').toString(),
      nome: (json['nome'] ?? json['Nome'] ?? '').toString(),
      credito: toDouble(json['credito'] ?? json['Credito']),
      debito: toDouble(json['debito'] ?? json['Debito']),
      pdv: toInt(json['pdv'] ?? json['Pdv']),
    );
  }
}

class FluxoCaixaResumo {
  final double totalCredito;
  final double totalDebito;
  final double saldo;
  final List<FluxoCaixaLancamento> itens;

  FluxoCaixaResumo({
    required this.totalCredito,
    required this.totalDebito,
    required this.saldo,
    required this.itens,
  });
}
