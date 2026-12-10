import 'package:dio/dio.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class TamanhoService {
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

  Future<List<Map<String, dynamic>>> fetchTamanhos() async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/tamanhos');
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

  Future<Map<String, dynamic>?> salvarTamanho(Map<String, dynamic> tamanhoData) async {
    final dio = await _buildDio();
    final codigo = int.tryParse((tamanhoData['codigo'] ?? tamanhoData['TAM_CODIGO'] ?? 0).toString()) ?? 0;
    final tamanho = (tamanhoData['tamanho'] ?? tamanhoData['TAM_TAMANHO'] ?? '').toString();
    final sigla = (tamanhoData['sigla'] ?? tamanhoData['TAM_SIGLA'] ?? tamanho).toString();
    final valor = double.tryParse((tamanhoData['valor'] ?? tamanhoData['TAM_VALOR'] ?? 0.0).toString()) ?? 0.0;

    final payload = {
      'codigo': codigo,
      'tamanho': tamanho,
      'sigla': sigla,
      'valor': valor,
    };

    Response response;
    if (codigo == 0) {
      response = await dio.post('/v1/tamanhos', data: payload);
    } else {
      response = await dio.put('/v1/tamanhos', data: payload);
    }

    final data = _extractData(response.data);
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return null;
  }

  Future<bool> deletarTamanho(int id) async {
    try {
      final dio = await _buildDio();
      final response = await dio.delete('/v1/tamanhos/$id');
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (_) {
      return false;
    }
  }
}
