class Empresa {
  int? codigo;
  String? titulo1; // Nome Fantasia ou Título Principal do Cupom
  String? titulo2; // Endereço ou Subtítulo do Cupom
  String? titulo3;
  String? cnpj;
  String? ie; // Inscrição Estadual
  String? razaoSocial;
  String? fantasia;
  String? logradouro;
  String? numero;
  String? complemento;
  String? bairro;
  String? municipio;
  String? uf;
  String? cep;
  String? fone;

  Empresa({
    this.codigo,
    this.titulo1,
    this.titulo2,
    this.titulo3,
    this.cnpj,
    this.ie,
    this.razaoSocial,
    this.fantasia,
    this.logradouro,
    this.numero,
    this.complemento,
    this.bairro,
    this.municipio,
    this.uf,
    this.cep,
    this.fone,
  });

  /// Constrói o objeto Empresa lendo o JSON que vem da API
  factory Empresa.fromJson(Map<String, dynamic> json) {
    return Empresa(
      // Tratamento flexível de chaves (Maiúsculas, minúsculas, camelCase)
      codigo: json['Codigo'] ?? json['codigo'] ?? json['id'] ?? 0,
      titulo1: (json['Titulo1'] ?? json['titulo1'])?.toString(),
      titulo2: (json['Titulo2'] ?? json['titulo2'])?.toString(),
      titulo3: (json['Titulo3'] ?? json['titulo3'])?.toString(),

      // O CNPJ é limpo na hora, garantindo que só restam números
      cnpj: (json['CNPJ'] ?? json['cNPJ'] ?? json['cnpj'])
          ?.toString()
          .replaceAll(RegExp(r'[^0-9]'), ''),

      ie: (json['InscricaoEstadual'] ?? json['inscricaoEstadual'] ?? json['ie'])
          ?.toString(),
      razaoSocial: (json['RazaoSocial'] ?? json['razaoSocial'])?.toString(),
      fantasia: (json['Fantasia'] ?? json['fantasia'])?.toString(),

      // Dados de Endereço (Cruciais para emissão da NFC-e)
      logradouro: (json['Logradouro'] ?? json['logradouro'])?.toString(),
      numero: (json['Numero'] ?? json['numero'])?.toString(),
      complemento: (json['Complemento'] ?? json['complemento'])?.toString(),
      bairro: (json['Bairro'] ?? json['bairro'])?.toString(),
      municipio: (json['Municipio'] ?? json['municipio'])?.toString(),
      uf: (json['UF'] ?? json['uf'] ?? json['uF'])?.toString(),
      cep: (json['CEP'] ?? json['cep'] ?? json['cEP'])
          ?.toString()
          ?.replaceAll(RegExp(r'[^0-9]'), ''),
      fone: (json['Fone'] ?? json['fone'])?.toString(),
    );
  }

  /// Converte a instância de volta para JSON
  Map<String, dynamic> toJson() {
    return {
      'Codigo': codigo,
      'Titulo1': titulo1,
      'Titulo2': titulo2,
      'Titulo3': titulo3,
      'CNPJ': cnpj,
      'InscricaoEstadual': ie,
      'RazaoSocial': razaoSocial,
      'Fantasia': fantasia,
      'Logradouro': logradouro,
      'Numero': numero,
      'Complemento': complemento,
      'Bairro': bairro,
      'Municipio': municipio,
      'UF': uf,
      'CEP': cep,
      'Fone': fone,
    };
  }
}
