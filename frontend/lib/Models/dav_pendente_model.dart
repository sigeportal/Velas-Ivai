class DavPendente {
  final int codigo;
  final DateTime data;
  final int clienteCodigo;
  final String cliente;
  final String cpfCnpj;
  final double valor;
  final int venda;
  final int fatura;
  final int estado;
  final int itensQuantidade;
  final bool temInvalidos;
  final List<DavPendenteItem> itens;

  DavPendente({
    required this.codigo,
    required this.data,
    required this.clienteCodigo,
    required this.cliente,
    required this.cpfCnpj,
    required this.valor,
    required this.venda,
    required this.fatura,
    required this.estado,
    required this.itensQuantidade,
    required this.temInvalidos,
    required this.itens,
  });

  factory DavPendente.fromJson(Map<String, dynamic> json) {
    final itensRaw = json['itens'];
    return DavPendente(
      codigo: _asInt(json['codigo']),
      data: DateTime.tryParse((json['data'] ?? '').toString()) ??
          DateTime.now(),
      clienteCodigo: _asInt(json['clienteCodigo']),
      cliente: (json['cliente'] ?? '').toString(),
      cpfCnpj: (json['cpfCnpj'] ?? '').toString(),
      valor: _asDouble(json['valor']),
      venda: _asInt(json['venda']),
      fatura: _asInt(json['fatura']),
      estado: _asInt(json['estado']),
      itensQuantidade: _asInt(json['itensQuantidade']),
      temInvalidos: json['temInvalidos'] == true,
      itens: itensRaw is List
          ? itensRaw
              .map((e) => DavPendenteItem.fromJson(
                  Map<String, dynamic>.from(e as Map)))
              .toList()
          : <DavPendenteItem>[],
    );
  }
}

class DavPendenteItem {
  final int codigo;
  final int produto;
  final String nome;
  final String descricao;
  final double quantidade;
  final double valorUnitario;
  final double valorTotal;
  final String ncm;
  final String cest;
  final String cfop;
  final String cstIcms;
  final double aliqIcms;
  final String embalagem;
  final String gtin;
  final bool invalido;

  DavPendenteItem({
    required this.codigo,
    required this.produto,
    required this.nome,
    required this.descricao,
    required this.quantidade,
    required this.valorUnitario,
    required this.valorTotal,
    required this.ncm,
    required this.cest,
    required this.cfop,
    required this.cstIcms,
    required this.aliqIcms,
    required this.embalagem,
    required this.gtin,
    required this.invalido,
  });

  factory DavPendenteItem.fromJson(Map<String, dynamic> json) {
    return DavPendenteItem(
      codigo: _asInt(json['codigo']),
      produto: _asInt(json['produto']),
      nome: (json['nome'] ?? '').toString(),
      descricao: (json['descricao'] ?? '').toString(),
      quantidade: _asDouble(json['quantidade']),
      valorUnitario: _asDouble(json['valorUnitario']),
      valorTotal: _asDouble(json['valorTotal']),
      ncm: (json['ncm'] ?? '').toString(),
      cest: (json['cest'] ?? '').toString(),
      cfop: (json['cfop'] ?? '').toString(),
      cstIcms: (json['cstIcms'] ?? '').toString(),
      aliqIcms: _asDouble(json['aliqIcms']),
      embalagem: (json['embalagem'] ?? '').toString(),
      gtin: (json['gtin'] ?? '').toString(),
      invalido: json['invalido'] == true,
    );
  }
}

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse((value ?? '').toString()) ?? 0;
}

double _asDouble(dynamic value) {
  if (value is double) return value;
  if (value is int) return value.toDouble();
  if (value is num) return value.toDouble();
  return double.tryParse((value ?? '').toString().replaceAll(',', '.')) ?? 0.0;
}
