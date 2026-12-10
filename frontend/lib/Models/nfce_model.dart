class NfceModel {
  final String chave;
  final String protocolo;
  final DateTime dataEmissao;
  final String situacao;
  final double valorTotal;

  NfceModel({
    required this.chave,
    required this.protocolo,
    required this.dataEmissao,
    required this.situacao,
    required this.valorTotal,
  });

  /// Cria uma instância de [NfceModel] a partir de um JSON enviado pela API de Nota Fiscal
  factory NfceModel.fromJson(Map<String, dynamic> json) {
    return NfceModel(
      chave: json['chave'] ?? json['nfeChave'] ?? '',
      protocolo: json['protocolo'] ?? json['nfeProtocolo'] ?? '',
      dataEmissao: DateTime.parse(
        json['data_emissao'] ??
            json['emitida_em'] ??
            DateTime.now().toIso8601String(),
      ),
      situacao: json['situacao'] ?? 'DESCONHECIDA',
      valorTotal: (json['valor_total'] ?? json['valor'] ?? 0).toDouble(),
    );
  }

  /// Converte a instância atual de [NfceModel] de volta para um formato JSON
  Map<String, dynamic> toJson() {
    return {
      'chave': chave,
      'protocolo': protocolo,
      'data_emissao': dataEmissao.toIso8601String(),
      'situacao': situacao,
      'valor_total': valorTotal,
    };
  }
}
