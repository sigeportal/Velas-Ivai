import 'package:dio/dio.dart';
import 'package:pdv_portal/Models/dav_pendente_model.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class DavService {
  late Dio dio;

  Future<Dio> _client() async {
    return await DioClient.createDio();
  }

  Future<List<DavPendente>> listarPendentes() async {
    try {
      dio = await _client();
      final response = await dio.get('/v1/davs/pendentes');
      if (response.statusCode == 200) {
        return (response.data as List)
            .map((e) => DavPendente.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      throw Exception('Erro ao listar DAVs pendentes: ${response.statusCode}');
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    }
  }

  Future<DavPendente> buscarPendente(int codigo) async {
    try {
      dio = await _client();
      final response = await dio.get('/v1/davs/pendentes/$codigo');
      if (response.statusCode == 200) {
        return DavPendente.fromJson(
            Map<String, dynamic>.from(response.data as Map));
      }
      throw Exception('Erro ao buscar DAV: ${response.statusCode}');
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    }
  }

  Future<void> salvarCorrecoes(
      int codigo, Map<String, dynamic> correcoes) async {
    try {
      dio = await _client();
      final response =
          await dio.put('/v1/davs/pendentes/$codigo', data: correcoes);
      if (response.statusCode != 200) {
        throw Exception('Erro ao salvar correções: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    }
  }

  Future<void> marcarEmitido(int codigo, Map<String, dynamic> retorno) async {
    try {
      dio = await _client();
      final response =
          await dio.post('/v1/davs/pendentes/$codigo/emitido', data: retorno);
      if (response.statusCode != 200) {
        throw Exception('Erro ao baixar DAV: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    }
  }
}
