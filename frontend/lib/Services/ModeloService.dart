import 'package:pdv_portal/Utils/dio_client.dart';

class ModeloService {
  dynamic _extractData(dynamic responseData) {
    if (responseData is Map<String, dynamic>) {
      return responseData['data'] ??
          responseData['items'] ??
          responseData['result'] ??
          responseData;
    }
    return responseData;
  }

  Future<List<Map<String, dynamic>>> fetchModelos({
    int? grupo,
    int? subgrupo,
  }) async {
    try {
      final dio = await DioClient.createDio();
      final Map<String, dynamic> query = {};
      if (grupo != null && grupo > 0) query['grupo'] = grupo;
      if (subgrupo != null && subgrupo > 0) query['subgrupo'] = subgrupo;

      final response = await dio.get('/v1/modelos', queryParameters: query);
      final payload = _extractData(response.data);
      if (payload is List) {
        return List<Map<String, dynamic>>.from(payload);
      } else if (payload is Map) {
        return [Map<String, dynamic>.from(payload)];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> criarModelo(Map<String, dynamic> payload) async {
    try {
      final dio = await DioClient.createDio();
      final response = await dio.post('/v1/modelos', data: payload);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final raw = response.data;
        if (raw is Map<String, dynamic>) return raw;
        if (raw is Map) return Map<String, dynamic>.from(raw);
        return <String, dynamic>{'sucesso': true};
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> atualizarModelo(int id, Map<String, dynamic> payload) async {
    try {
      final dio = await DioClient.createDio();
      final response = await dio.put('/v1/modelos/$id', data: payload);
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> deletarModelo(int id) async {
    try {
      final dio = await DioClient.createDio();
      final response = await dio.delete('/v1/modelos/$id');
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      rethrow;
    }
  }
}
