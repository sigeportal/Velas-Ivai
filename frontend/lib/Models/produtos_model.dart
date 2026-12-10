class Produtos {
  final int codigo;
  final String nome;
  final String codbarra;
  final double valor; // Preço Venda
  final int categoria; // Grupo
  final int grade;
  final int grupo;
  final String g1_nome;

  // Hierarquia e Classificação de Confecções
  final int grupo1;
  final int modelo;
  final String cor;
  final String marca;
  final String colecao;
  final String referencia;
  final String descricao;
  final String como_eh_vendido;
  final String caminho_imagem;

  // Novos campos baseados no Swagger e Delphi
  final double quantidade; // Estoque atual
  final double quantidadem; // Estoque Mínimo
  final double valorc; // Custo
  final double valorcm; // Custo Médio
  final double valorl; // Lucro / Margem
  final double valorf;
  final double quantidadef;
  final double valorv_prazo; // Preço a Prazo
  final double valors; // Preço Sugerido
  final double valor_dinheiro; // Preço Dinheiro
  final double valorp;
  final String embalagem;
  final String fabricante;
  final String local;
  final String balanca; // 'S' ou 'N'
  final int dias_validade;
  final String estado; // 'ATIVO' ou 'INATIVO'
  final int est;
  final int codTotalizador;

  // Fiscal
  final String ncm;
  final String cfop;
  final String cest;
  final String gtin;
  final String abc;

  // Conciliação Fiscal
  final int? proCodFiscal;
  final String? descFiscal;
  final String? proFiscalGerar;
  final String? proEmitirNegativo;

  // Match de Grade específica vindo da busca por código de barras
  final int? graCodigoMatch;
  final String? graCodbarraMatch;
  final String? graTamSiglaMatch;
  final double? graValorMatch;

  final int pro_for;
  int get codfor => pro_for;

  // Getters de compatibilidade
  int get pro_grupo1 => grupo1;
  int get pro_modelo => modelo;
  String get pro_cor => cor;
  String get pro_marca => marca;
  String get pro_colecao => colecao;
  String get pro_referencia => referencia;
  String get pro_descricao => descricao;

  Produtos({
    required this.codigo,
    required this.nome,
    required this.codbarra,
    required this.valor,
    required this.categoria,
    required this.grade,
    required this.grupo,
    required this.g1_nome,
    this.grupo1 = 0,
    this.modelo = 0,
    this.cor = '',
    this.marca = '',
    this.colecao = '',
    this.referencia = '',
    this.descricao = '',
    this.como_eh_vendido = 'UNIDADE',
    this.caminho_imagem = '',
    this.quantidade = 0.0,
    this.quantidadem = 0.0,
    this.valorc = 0.0,
    this.valorcm = 0.0,
    this.valorl = 0.0,
    this.valorf = 0.0,
    this.quantidadef = 0.0,
    this.valorv_prazo = 0.0,
    this.valors = 0.0,
    this.valor_dinheiro = 0.0,
    this.valorp = 0.0,
    this.embalagem = 'UN',
    this.fabricante = '',
    this.local = '',
    this.balanca = 'N',
    this.dias_validade = 0,
    this.estado = 'ATIVO',
    this.est = 0,
    this.codTotalizador = 0,
    this.ncm = '',
    this.cfop = '',
    this.cest = '',
    this.gtin = '',
    this.abc = '',
    this.proCodFiscal,
    this.descFiscal,
    this.proFiscalGerar = 'S',
    this.proEmitirNegativo = 'N',
    this.pro_for = 1,
    this.graCodigoMatch,
    this.graCodbarraMatch,
    this.graTamSiglaMatch,
    this.graValorMatch,
  });

  /// Suporte a indexador dinâmico pData['campo'] para robustez e compatibilidade
  dynamic operator [](String key) {
    switch (key.toLowerCase()) {
      case 'codigo':
      case 'pro_codigo':
        return codigo;
      case 'nome':
      case 'pro_nome':
        return nome;
      case 'codbarra':
      case 'pro_codbarra':
        return codbarra;
      case 'valor':
      case 'valorv':
      case 'pro_valorv':
        return valor;
      case 'categoria':
      case 'gru':
      case 'pro_gru':
        return categoria;
      case 'grade':
      case 'gra_codigo':
        return grade;
      case 'grupo':
      case 'gru_g1':
        return grupo;
      case 'grupo1':
      case 'pro_grupo1':
        return grupo1;
      case 'modelo':
      case 'pro_modelo':
        return modelo;
      case 'cor':
      case 'pro_cor':
        return cor;
      case 'marca':
      case 'pro_marca':
        return marca;
      case 'colecao':
      case 'pro_colecao':
        return colecao;
      case 'referencia':
      case 'pro_referencia':
        return referencia;
      case 'descricao':
      case 'pro_descricao':
        return descricao;
      case 'quantidade':
      case 'pro_quantidade':
        return quantidade;
      case 'valorc':
      case 'pro_valorc':
        return valorc;
      case 'valorv_prazo':
      case 'valorp':
      case 'pro_valorp':
      case 'pro_valorv_prazo':
        return valorv_prazo;
      case 'valor_dinheiro':
      case 'pro_valor_dinheiro':
        return valor_dinheiro;
      case 'embalagem':
      case 'pro_embalagem':
        return embalagem;
      case 'fabricante':
      case 'pro_fabricante':
        return fabricante;
      case 'ncm':
      case 'pro_ncm':
        return ncm;
      case 'cfop':
      case 'pro_cfop':
        return cfop;
      default:
        return null;
    }
  }

  factory Produtos.fromJson(Map<String, dynamic> json) {
    // A API pode retornar chaves com a primeira letra maiúscula ou minúscula
    dynamic getValue(String key1, String key2, [String? key3, String? key4]) =>
        json[key1] ?? json[key2] ?? (key3 != null ? json[key3] : null) ?? (key4 != null ? json[key4] : null);

    int? parseNullableInt(dynamic val) {
      if (val == null) return null;
      if (val is int) return val;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString());
    }

    double parseDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is double) return val;
      if (val is int) return val.toDouble();
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString()) ?? 0.0;
    }

    double? parseNullableDouble(dynamic val) {
      if (val == null) return null;
      if (val is double) return val;
      if (val is int) return val.toDouble();
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString());
    }

    return Produtos(
      pro_for: parseNullableInt(getValue('Pro_for', 'pro_for', 'Codfor', 'PRO_FOR')) ?? 1,
      codigo: parseNullableInt(getValue('Codigo', 'codigo', 'PRO_CODIGO', 'pro_codigo')) ?? 0,
      nome: (getValue('Nome', 'nome', 'PRO_NOME', 'pro_nome') ?? '').toString(),
      codbarra: (getValue('Codbarra', 'codbarra', 'PRO_CODBARRA', 'pro_codbarra') ?? '').toString(),
      valor: parseDouble(getValue('valorv', 'valor', 'PRO_VALORV', 'pro_valorv') ?? getValue('Valor', 'PRO_VALOR')),
      categoria: parseNullableInt(getValue('Gru', 'categoria', 'grupo', 'PRO_GRU')) ?? 0,
      grade: parseNullableInt(getValue('Grade', 'grade', 'GRA_CODIGO', 'gra_codigo')) ?? 0,
      grupo: parseNullableInt(getValue('Gru', 'grupo', 'GRU_G1', 'gru_g1')) ?? 0,
      g1_nome: (getValue('G1_nome', 'g1_nome') ?? '').toString(),
      grupo1: parseNullableInt(getValue('Grupo1', 'grupo1', 'PRO_GRUPO1', 'pro_grupo1')) ??
          parseNullableInt(getValue('Gru', 'grupo', 'GRU_G1', 'gru_g1')) ??
          0,
      modelo: parseNullableInt(getValue('Modelo', 'modelo', 'PRO_MODELO', 'pro_modelo')) ?? 0,
      cor: (getValue('Cor', 'cor', 'PRO_COR', 'pro_cor') ?? '').toString(),
      marca: (getValue('Marca', 'marca', 'PRO_MARCA', 'pro_marca') ?? '').toString(),
      colecao: (getValue('Colecao', 'colecao', 'PRO_COLECAO', 'pro_colecao') ?? '').toString(),
      referencia: (getValue('Referencia', 'referencia', 'PRO_REFERENCIA', 'pro_referencia') ?? '').toString(),
      descricao: (getValue('Descricao', 'descricao', 'PRO_DESCRICAO', 'pro_descricao') ?? '').toString(),
      como_eh_vendido: (getValue('Como_eh_vendido', 'como_eh_vendido', 'PRO_COMO_EH_VENDIDO') ?? 'UNIDADE').toString(),
      caminho_imagem: (getValue('Caminho_imagem', 'caminho_imagem', 'PRO_CAMINHO_IMAGEM') ?? '').toString(),
      quantidade: parseDouble(getValue('Quantidade', 'quantidade', 'QTD_VENDIDA', 'qtd_vendida')),
      quantidadem: parseDouble(getValue('Quantidadem', 'quantidadem', 'PRO_QUANTIDADEM')),
      valorc: parseDouble(getValue('Valorc', 'valorc', 'PRO_VALORC', 'pro_valorc')),
      valorcm: parseDouble(getValue('Valorcm', 'valorcm', 'PRO_VALORCM')),
      valorl: parseDouble(getValue('Valorl', 'valorl', 'PRO_VALORL')),
      valorf: parseDouble(getValue('Valorf', 'valorf', 'PRO_VALORF')),
      quantidadef: parseDouble(getValue('Quantidadef', 'quantidadef', 'PRO_QUANTIDADEF')),
      valorv_prazo: parseDouble(getValue('Valorp', 'valorp', 'pro_valorp', 'PRO_VALORP') ??
          getValue('Valorv_prazo', 'valorv_prazo', 'PRO_VALORV_PRAZO', 'pro_valorv_prazo') ??
          getValue('valorv', 'valor')),
      valors: parseDouble(getValue('Valors', 'valors', 'PRO_VALORS')),
      valor_dinheiro: parseDouble(getValue('Valor_dinheiro', 'valor_dinheiro', 'pro_valor_dinheiro', 'PRO_VALOR_DINHEIRO') ??
          getValue('valorv', 'valor')),
      valorp: parseDouble(getValue('Valorp', 'valorp', 'pro_valorp', 'PRO_VALORP')),
      embalagem: (getValue('Embalagem', 'embalagem', 'PRO_EMBALAGEM') ?? 'UN').toString(),
      fabricante: (getValue('Fabricante', 'fabricante', 'PRO_FABRICANTE') ?? '').toString(),
      local: (getValue('Local', 'local', 'PRO_LOCAL') ?? '').toString(),
      balanca: (getValue('Balanca', 'balanca', 'PRO_BALANCA') ?? 'N').toString(),
      dias_validade: parseNullableInt(getValue('Dias_validade', 'dias_validade', 'PRO_DIAS_VALIDADE')) ?? 0,
      estado: (getValue('Estado', 'estado', 'PRO_ESTADO') ?? 'ATIVO').toString(),
      est: parseNullableInt(getValue('Est', 'est', 'PRO_EST')) ?? 0,
      codTotalizador: parseNullableInt(getValue('CodTotalizador', 'pro_totalizador', 'PRO_TOTALIZADOR')) ?? 0,
      ncm: (getValue('Ncm', 'ncm', 'PRO_NCM') ?? '').toString(),
      cfop: (getValue('Cfop', 'cfop', 'PRO_CFOP') ?? '').toString(),
      cest: (getValue('Cest', 'cest', 'PRO_CEST') ?? '').toString(),
      gtin: (getValue('Gtin', 'gtin', 'PRO_GTIN') ?? '').toString(),
      abc: (getValue('Abc', 'abc', 'PRO_ABC') ?? '').toString(),
      proCodFiscal: parseNullableInt(
          getValue('Pro_cod_fiscal', 'pro_cod_fiscal', 'proCodFiscal', 'PRO_COD_FISCAL')),
      descFiscal: (getValue('Desc_fiscal', 'desc_fiscal', 'descFiscal') ?? '')?.toString(),
      proFiscalGerar: (getValue('Pro_fiscal_gerar', 'pro_fiscal_gerar', 'proFiscalGerar', 'PRO_FISCAL_GERAR') ?? 'S')
          .toString(),
      proEmitirNegativo:
          (getValue('Pro_emitir_negativo', 'pro_emitir_negativo', 'proEmitirNegativo', 'PRO_EMITIR_NEGATIVO') ?? 'N')
              .toString(),
      graCodigoMatch: parseNullableInt(getValue('gra_codigo_match', 'GRA_CODIGO_MATCH')),
      graCodbarraMatch: (getValue('gra_codbarra_match', 'GRA_CODBARRA_MATCH'))?.toString(),
      graTamSiglaMatch: (getValue('gra_tam_sigla_match', 'GRA_TAM_SIGLA_MATCH'))?.toString(),
      graValorMatch: parseNullableDouble(getValue('gra_valor_match', 'GRA_VALOR_MATCH')),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "Codigo": codigo,
      "Nome": nome,
      "Codbarra": codbarra,
      "Valorv": valor,
      "Gru": categoria,
      "Grade": grade,
      "Grupo": grupo,
      "Grupo1": grupo1,
      "Modelo": modelo,
      "Cor": cor,
      "Marca": marca,
      "Colecao": colecao,
      "Referencia": referencia,
      "Descricao": descricao,
      "Como_eh_vendido": como_eh_vendido,
      "Caminho_imagem": caminho_imagem,
      "Quantidade": quantidade,
      "Quantidadem": quantidadem,
      "Valorc": valorc,
      "Valorcm": valorcm,
      "Valorl": valorl,
      "Valorf": valorf,
      "Quantidadef": quantidadef,
      "Valorv_prazo": valorv_prazo,
      "pro_valorp": valorv_prazo,
      "Valorp": valorv_prazo,
      "Valors": valors,
      "Valor_dinheiro": valor_dinheiro,
      "pro_valor_dinheiro": valor_dinheiro,
      "Embalagem": embalagem,
      "Fabricante": fabricante,
      "Local": local,
      "Balanca": balanca,
      "Dias_validade": dias_validade,
      "Estado": estado,
      "Est": est,
      "CodTotalizador": codTotalizador,
      "Ncm": ncm,
      "Cfop": cfop,
      "Cest": cest,
      "Gtin": gtin,
      "Abc": abc,
      "Tipo": "MERCADORIA",
      "Pro_for": pro_for,
      "Pro_cod_fiscal": proCodFiscal,
      "Desc_fiscal": descFiscal,
      "Pro_fiscal_gerar": proFiscalGerar ?? "S",
      "Pro_emitir_negativo": proEmitirNegativo ?? "N",
      "proCodFiscal": proCodFiscal,
      "descFiscal": descFiscal,
      "proFiscalGerar": proFiscalGerar ?? "S",
      "proEmitirNegativo": proEmitirNegativo ?? "N",
    };
  }

  Produtos copyWith({
    int? codigo,
    String? nome,
    String? codbarra,
    double? valor,
    int? categoria,
    int? grade,
    int? grupo,
    String? g1_nome,
    int? grupo1,
    int? modelo,
    String? cor,
    String? marca,
    String? colecao,
    String? referencia,
    String? descricao,
    String? como_eh_vendido,
    String? caminho_imagem,
    double? quantidade,
    double? quantidadem,
    double? valorc,
    double? valorcm,
    double? valorl,
    double? valorf,
    double? quantidadef,
    double? valorv_prazo,
    double? valors,
    double? valor_dinheiro,
    double? valorp,
    String? embalagem,
    String? fabricante,
    String? local,
    String? balanca,
    int? dias_validade,
    String? estado,
    int? est,
    int? codTotalizador,
    String? ncm,
    String? cfop,
    String? cest,
    String? gtin,
    String? abc,
    int? proCodFiscal,
    String? descFiscal,
    String? proFiscalGerar,
    String? proEmitirNegativo,
    int? pro_for,
    int? graCodigoMatch,
    String? graCodbarraMatch,
    String? graTamSiglaMatch,
    double? graValorMatch,
  }) {
    return Produtos(
      codigo: codigo ?? this.codigo,
      nome: nome ?? this.nome,
      codbarra: codbarra ?? this.codbarra,
      valor: valor ?? this.valor,
      categoria: categoria ?? this.categoria,
      grade: grade ?? this.grade,
      grupo: grupo ?? this.grupo,
      g1_nome: g1_nome ?? this.g1_nome,
      grupo1: grupo1 ?? this.grupo1,
      modelo: modelo ?? this.modelo,
      cor: cor ?? this.cor,
      marca: marca ?? this.marca,
      colecao: colecao ?? this.colecao,
      referencia: referencia ?? this.referencia,
      descricao: descricao ?? this.descricao,
      como_eh_vendido: como_eh_vendido ?? this.como_eh_vendido,
      caminho_imagem: caminho_imagem ?? this.caminho_imagem,
      quantidade: quantidade ?? this.quantidade,
      quantidadem: quantidadem ?? this.quantidadem,
      valorc: valorc ?? this.valorc,
      valorcm: valorcm ?? this.valorcm,
      valorl: valorl ?? this.valorl,
      valorf: valorf ?? this.valorf,
      quantidadef: quantidadef ?? this.quantidadef,
      valorv_prazo: valorv_prazo ?? this.valorv_prazo,
      valors: valors ?? this.valors,
      valor_dinheiro: valor_dinheiro ?? this.valor_dinheiro,
      valorp: valorp ?? this.valorp,
      embalagem: embalagem ?? this.embalagem,
      fabricante: fabricante ?? this.fabricante,
      local: local ?? this.local,
      balanca: balanca ?? this.balanca,
      dias_validade: dias_validade ?? this.dias_validade,
      estado: estado ?? this.estado,
      est: est ?? this.est,
      codTotalizador: codTotalizador ?? this.codTotalizador,
      ncm: ncm ?? this.ncm,
      cfop: cfop ?? this.cfop,
      cest: cest ?? this.cest,
      gtin: gtin ?? this.gtin,
      abc: abc ?? this.abc,
      proCodFiscal: proCodFiscal ?? this.proCodFiscal,
      descFiscal: descFiscal ?? this.descFiscal,
      proFiscalGerar: proFiscalGerar ?? this.proFiscalGerar,
      proEmitirNegativo: proEmitirNegativo ?? this.proEmitirNegativo,
      pro_for: pro_for ?? this.pro_for,
      graCodigoMatch: graCodigoMatch ?? this.graCodigoMatch,
      graCodbarraMatch: graCodbarraMatch ?? this.graCodbarraMatch,
      graTamSiglaMatch: graTamSiglaMatch ?? this.graTamSiglaMatch,
      graValorMatch: graValorMatch ?? this.graValorMatch,
    );
  }
}
