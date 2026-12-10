import 'package:pdv_portal/Utils/dio_client.dart';

class CidadeModel {
  final int codigo;
  final String nome;
  final String uf;
  final String descricao;

  CidadeModel({
    required this.codigo,
    required this.nome,
    required this.uf,
    required this.descricao,
  });

  factory CidadeModel.fromJson(Map<String, dynamic> json) {
    final nome = (json['nome'] ?? json['CID_NOME'] ?? '').toString();
    final uf = (json['uf'] ?? json['CID_UF'] ?? '').toString();
    final desc = (json['descricao'] ?? '').toString();
    return CidadeModel(
      codigo: json['codigo'] ?? json['CID_CODIGO'] ?? 0,
      nome: nome,
      uf: uf,
      descricao: desc.isNotEmpty ? desc : (uf.isNotEmpty ? '$nome-$uf' : nome),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CidadeModel &&
          runtimeType == other.runtimeType &&
          codigo == other.codigo;

  @override
  int get hashCode => codigo.hashCode;
}

class CidadesService {
  static Future<List<CidadeModel>> fetchCidades() async {
    try {
      final dio = await DioClient.createDio(
        connectTimeout: const Duration(milliseconds: 10000),
        receiveTimeout: const Duration(milliseconds: 10000),
      );

      final response = await dio.get('/v1/cidades');
      if (response.data is List) {
        return (response.data as List)
            .map((e) => CidadeModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    // Lista de cidades padrao de contingencia se o servidor offline
    return [
      CidadeModel(codigo: 1, nome: 'ABADIA DE GOIÁS', uf: 'GO', descricao: 'ABADIA DE GOIÁS-GO'),
      CidadeModel(codigo: 2, nome: 'SORRISO', uf: 'MT', descricao: 'SORRISO-MT'),
      CidadeModel(codigo: 3, nome: 'GOIÂNIA', uf: 'GO', descricao: 'GOIÂNIA-GO'),
      CidadeModel(codigo: 4, nome: 'CUIABÁ', uf: 'MT', descricao: 'CUIABÁ-MT'),
      CidadeModel(codigo: 5, nome: 'SÃO PAULO', uf: 'SP', descricao: 'SÃO PAULO-SP'),
      CidadeModel(codigo: 6, nome: 'RIO DE JANEIRO', uf: 'RJ', descricao: 'RIO DE JANEIRO-RJ'),
    ];
  }
}
