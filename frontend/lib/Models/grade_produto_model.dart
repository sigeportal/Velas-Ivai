import 'dart:convert';

class GradeProduto {
  final int codigo;
  final int pro;
  final int tam;
  final double valor; // À Vista
  final double valorDinheiro;
  final double valorPrazo;
  final double quantidade;
  final String tamanho;
  final String codbarra;
  final String cor;

  GradeProduto({
    required this.codigo,
    this.pro = 0,
    this.tam = 0,
    required this.valor,
    this.valorDinheiro = 0.0,
    this.valorPrazo = 0.0,
    this.quantidade = 1.0,
    required this.tamanho,
    this.codbarra = '',
    this.cor = '',
  });

  Map<String, dynamic> toMap() {
    return {
      'codigo': codigo,
      'pro': pro,
      'tam': tam,
      'valor': valor,
      'valorDinheiro': valorDinheiro,
      'valor_dinheiro': valorDinheiro,
      'valorPrazo': valorPrazo,
      'valor_prazo': valorPrazo,
      'quantidade': quantidade,
      'tamanho': tamanho,
      'codbarra': codbarra,
      'cor': cor,
    };
  }

  factory GradeProduto.fromMap(Map<String, dynamic> map) {
    int cod = 0;
    if (map['codigo'] != null) {
      cod = int.tryParse(map['codigo'].toString()) ?? 0;
    } else if (map['id'] != null) {
      cod = int.tryParse(map['id'].toString()) ?? 0;
    } else if (map['GRA_CODIGO'] != null) {
      cod = int.tryParse(map['GRA_CODIGO'].toString()) ?? 0;
    } else if (map['gra_codigo'] != null) {
      cod = int.tryParse(map['gra_codigo'].toString()) ?? 0;
    }

    int pro = 0;
    if (map['pro'] != null) {
      pro = int.tryParse(map['pro'].toString()) ?? 0;
    } else if (map['GRA_PRO'] != null) {
      pro = int.tryParse(map['GRA_PRO'].toString()) ?? 0;
    } else if (map['gra_pro'] != null) {
      pro = int.tryParse(map['gra_pro'].toString()) ?? 0;
    }

    int tamId = 0;
    if (map['tam'] != null) {
      tamId = int.tryParse(map['tam'].toString()) ?? 0;
    } else if (map['GRA_TAM'] != null) {
      tamId = int.tryParse(map['GRA_TAM'].toString()) ?? 0;
    } else if (map['TAM_CODIGO'] != null) {
      tamId = int.tryParse(map['TAM_CODIGO'].toString()) ?? 0;
    } else if (map['gra_tam'] != null) {
      tamId = int.tryParse(map['gra_tam'].toString()) ?? 0;
    }

    double val = 0.0;
    if (map['valor'] != null) {
      val = double.tryParse(map['valor'].toString()) ?? 0.0;
    } else if (map['preco'] != null) {
      val = double.tryParse(map['preco'].toString()) ?? 0.0;
    } else if (map['GRA_VALOR'] != null) {
      val = double.tryParse(map['GRA_VALOR'].toString()) ?? 0.0;
    } else if (map['gra_valor'] != null) {
      val = double.tryParse(map['gra_valor'].toString()) ?? 0.0;
    }

    double valDin = 0.0;
    if (map['valorDinheiro'] != null) {
      valDin = double.tryParse(map['valorDinheiro'].toString()) ?? 0.0;
    } else if (map['valor_dinheiro'] != null) {
      valDin = double.tryParse(map['valor_dinheiro'].toString()) ?? 0.0;
    } else if (map['valordinheiro'] != null) {
      valDin = double.tryParse(map['valordinheiro'].toString()) ?? 0.0;
    } else if (map['GRA_VALOR_DINHEIRO'] != null) {
      valDin = double.tryParse(map['GRA_VALOR_DINHEIRO'].toString()) ?? 0.0;
    } else if (map['gra_valor_dinheiro'] != null) {
      valDin = double.tryParse(map['gra_valor_dinheiro'].toString()) ?? 0.0;
    }

    double valPrz = 0.0;
    if (map['valorPrazo'] != null) {
      valPrz = double.tryParse(map['valorPrazo'].toString()) ?? 0.0;
    } else if (map['valor_prazo'] != null) {
      valPrz = double.tryParse(map['valor_prazo'].toString()) ?? 0.0;
    } else if (map['valorprazo'] != null) {
      valPrz = double.tryParse(map['valorprazo'].toString()) ?? 0.0;
    } else if (map['GRA_VALOR_PRAZO'] != null) {
      valPrz = double.tryParse(map['GRA_VALOR_PRAZO'].toString()) ?? 0.0;
    } else if (map['gra_valor_prazo'] != null) {
      valPrz = double.tryParse(map['gra_valor_prazo'].toString()) ?? 0.0;
    }

    double qtd = 1.0;
    if (map['quantidade'] != null) {
      qtd = double.tryParse(map['quantidade'].toString()) ?? 1.0;
    } else if (map['GRA_QUANTIDADE'] != null) {
      qtd = double.tryParse(map['GRA_QUANTIDADE'].toString()) ?? 1.0;
    } else if (map['gra_quantidade'] != null) {
      qtd = double.tryParse(map['gra_quantidade'].toString()) ?? 1.0;
    }

    String sigla = (map['sigla'] ?? map['TAM_SIGLA'] ?? map['tam_sigla'] ?? '').toString().trim();
    String desc = (map['tamanho'] ?? map['TAM_TAMANHO'] ?? map['tam_tamanho'] ?? '').toString().trim();
    String tam = sigla.isNotEmpty ? sigla : (desc.isNotEmpty ? desc : (map['size']?.toString() ?? map['tam']?.toString() ?? 'Padrão'));

    String codbarra = (map['codbarra'] ?? map['GRA_CODBARRA'] ?? map['gra_codbarra'] ?? '').toString().trim();
    String cor = (map['cor'] ?? map['GRA_COR'] ?? map['gra_cor'] ?? '').toString().trim();

    return GradeProduto(
      codigo: cod,
      pro: pro,
      tam: tamId,
      valor: val,
      valorDinheiro: valDin,
      valorPrazo: valPrz,
      quantidade: qtd,
      tamanho: tam,
      codbarra: codbarra,
      cor: cor,
    );
  }

  String toJson() => json.encode(toMap());

  factory GradeProduto.fromJson(dynamic source) {
    if (source is Map<String, dynamic>) {
      return GradeProduto.fromMap(source);
    }
    if (source is Map) {
      return GradeProduto.fromMap(Map<String, dynamic>.from(source));
    }
    if (source is String) {
      try {
        final decoded = json.decode(source);
        if (decoded is Map) {
          return GradeProduto.fromMap(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }
    return GradeProduto(codigo: 0, valor: 0.0, tamanho: 'Padrão');
  }
}
