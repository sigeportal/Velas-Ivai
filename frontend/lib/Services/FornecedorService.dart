import 'package:dio/dio.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class FornecedorService {
  Future<Dio> _buildDio() async {
    return await DioClient.createDio(
      connectTimeout: const Duration(milliseconds: 10000),
      receiveTimeout: const Duration(milliseconds: 10000),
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

  Future<List<Map<String, dynamic>>> fetchFornecedores() async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/fornecedores');
      final payload = _extractData(response.data);

      if (payload is List) {
        return List<Map<String, dynamic>>.from(payload);
      }
      return [];
    } catch (e) {
      // Retorna lista padrão de fallback se o servidor estritamente falhar
      return [
        {
          'codigo': 1,
          'FOR_CODIGO': 1,
          'razao': 'FORNECEDOR GERAL',
          'FOR_RAZAO': 'FORNECEDOR GERAL',
          'fantasia': 'GERAL',
          'FOR_FANTASIA': 'GERAL',
        }
      ];
    }
  }

  Future<Map<String, dynamic>?> criarFornecedor(String razao, String fantasia, String cnpj, String fone) async {
    try {
      final dio = await _buildDio();
      final response = await dio.post(
        '/v1/fornecedores',
        data: {
          'razao': razao.trim().toUpperCase(),
          'fantasia': fantasia.trim().toUpperCase(),
          'cnpj': cnpj.trim(),
          'fone': fone.trim(),
        },
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return _extractData(response.data);
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}
