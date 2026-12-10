import 'package:dio/dio.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class GrupoSubGrupoService {
  Future<Dio> _buildDio() async {
    return await DioClient.createDio(
      connectTimeout: const Duration(milliseconds: 15000),
      receiveTimeout: const Duration(milliseconds: 15000),
    );
  }

  dynamic _extractData(dynamic responseData) {
    if (responseData is Map<String, dynamic>) {
      return responseData['data'] ??
          responseData['items'] ??
          responseData['result'] ??
          responseData;
    }
    return responseData;
  }

  // ======================================================
  // GRUPOS (/v1/grupos)
  // ======================================================
  Future<List<Map<String, dynamic>>> fetchGrupos() async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/grupos');
      final data = _extractData(response.data);

      if (data is List) {
        return List<Map<String, dynamic>>.from(
          data.map((x) => Map<String, dynamic>.from(x as Map)),
        );
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> salvarGrupo(Map<String, dynamic> grupoData) async {
    final dio = await _buildDio();
    final codigo = int.tryParse((grupoData['codigo'] ?? grupoData['G1_CODIGO'] ?? 0).toString()) ?? 0;
    final payload = {
      'codigo': codigo,
      'nome': (grupoData['nome'] ?? grupoData['G1_NOME'] ?? '').toString(),
    };

    Response response;
    if (codigo == 0) {
      response = await dio.post('/v1/grupos', data: payload);
    } else {
      response = await dio.put('/v1/grupos', data: payload);
    }

    final data = _extractData(response.data);
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return null;
  }

  Future<bool> deletarGrupo(int id) async {
    try {
      final dio = await _buildDio();
      final response = await dio.delete('/v1/grupos/$id');
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  // ======================================================
  // SUBGRUPOS (/v1/subgrupos)
  // ======================================================
  Future<List<Map<String, dynamic>>> fetchSubgrupos({int? grupo, int? g1}) async {
    try {
      final dio = await _buildDio();
      final Map<String, dynamic> query = {};
      final filtroGrupo = grupo ?? g1;
      if (filtroGrupo != null && filtroGrupo > 0) {
        query['grupo'] = filtroGrupo;
        query['g1'] = filtroGrupo;
      }

      final response = await dio.get('/v1/subgrupos', queryParameters: query);
      final data = _extractData(response.data);

      if (data is List) {
        return List<Map<String, dynamic>>.from(
          data.map((x) => Map<String, dynamic>.from(x as Map)),
        );
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> salvarSubgrupo(Map<String, dynamic> subgrupoData) async {
    final dio = await _buildDio();
    final codigo = int.tryParse((subgrupoData['codigo'] ?? subgrupoData['GRU_CODIGO'] ?? 0).toString()) ?? 0;
    final g1 = int.tryParse((subgrupoData['g1'] ?? subgrupoData['gru_g1'] ?? subgrupoData['GRU_G1'] ?? 0).toString()) ?? 0;
    final payload = {
      'codigo': codigo,
      'nome': (subgrupoData['nome'] ?? subgrupoData['GRU_NOME'] ?? '').toString(),
      'g1': g1,
      'gru_g1': g1,
    };

    Response response;
    if (codigo == 0) {
      response = await dio.post('/v1/subgrupos', data: payload);
    } else {
      response = await dio.put('/v1/subgrupos', data: payload);
    }

    final data = _extractData(response.data);
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return null;
  }

  Future<bool> deletarSubgrupo(int id) async {
    try {
      final dio = await _buildDio();
      final response = await dio.delete('/v1/subgrupos/$id');
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (_) {
      return false;
    }
  }
}
