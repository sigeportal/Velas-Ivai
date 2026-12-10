class NfceEmitidaItem {
  final String cliente;
  final int nf;
  final String data;
  final String cfop;
  final double valorTotal;
  final double valorIcms;

  NfceEmitidaItem({
    required this.cliente,
    required this.nf,
    required this.data,
    required this.cfop,
    required this.valorTotal,
    required this.valorIcms,
  });

  factory NfceEmitidaItem.fromJson(Map<String, dynamic> json) {
    return NfceEmitidaItem(
      cliente: json['cliente']?.toString() ?? '',
      nf: int.tryParse(json['nf']?.toString() ?? '') ?? 0,
      data: json['data']?.toString() ?? '',
      cfop: json['cfop']?.toString() ?? '',
      valorTotal: (json['valor_total'] ?? 0).toDouble(),
      valorIcms: (json['valor_icms'] ?? 0).toDouble(),
    );
  }
}

class NfceCfopTotal {
  final String cfop;
  final String natureza;
  final double total;

  NfceCfopTotal({
    required this.cfop,
    required this.natureza,
    required this.total,
  });

  factory NfceCfopTotal.fromJson(Map<String, dynamic> json) {
    return NfceCfopTotal(
      cfop: json['cfop']?.toString() ?? '',
      natureza: json['natureza']?.toString() ?? '',
      total: (json['total'] ?? 0).toDouble(),
    );
  }
}

class NfceEmitidasResumo {
  final double soma;
  final int total;

  NfceEmitidasResumo({
    required this.soma,
    required this.total,
  });

  factory NfceEmitidasResumo.fromJson(Map<String, dynamic> json) {
    return NfceEmitidasResumo(
      soma: (json['soma'] ?? 0).toDouble(),
      total: int.tryParse(json['total']?.toString() ?? '') ?? 0,
    );
  }
}
