import 'package:dio/dio.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class GradeService {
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

  Future<List<Map<String, dynamic>>> fetchGrades() async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/grades');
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

  Future<List<Map<String, dynamic>>> fetchGradesProduto(int codProduto) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/grades/produto/$codProduto');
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

  Future<Map<String, dynamic>?> buscarPorCodbarra(String codbarra) async {
    try {
      final dio = await _buildDio();
      final codLimpo = codbarra.trim();
      final response = await dio.get('/v1/grades/codbarra/$codLimpo');
      final data = _extractData(response.data);
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> salvarGrade(Map<String, dynamic> gradeData) async {
    final dio = await _buildDio();
    final codigo = int.tryParse((gradeData['codigo'] ?? gradeData['GRA_CODIGO'] ?? 0).toString()) ?? 0;
    final pro = int.tryParse((gradeData['pro'] ?? gradeData['GRA_PRO'] ?? 0).toString()) ?? 0;
    final tam = int.tryParse((gradeData['tam'] ?? gradeData['GRA_TAM'] ?? 0).toString()) ?? 0;
    final valor = double.tryParse((gradeData['valor'] ?? gradeData['GRA_VALOR'] ?? 0.0).toString()) ?? 0.0;
    final valorDinheiro = double.tryParse((gradeData['valor_dinheiro'] ?? gradeData['valordinheiro'] ?? gradeData['GRA_VALOR_DINHEIRO'] ?? valor).toString()) ?? valor;
    final valorPrazo = double.tryParse((gradeData['valor_prazo'] ?? gradeData['valorprazo'] ?? gradeData['GRA_VALOR_PRAZO'] ?? valor).toString()) ?? valor;
    final quantidade = double.tryParse((gradeData['quantidade'] ?? gradeData['GRA_QUANTIDADE'] ?? 1.0).toString()) ?? 1.0;
    final codbarra = (gradeData['codbarra'] ?? gradeData['GRA_CODBARRA'] ?? '').toString();

    final payload = {
      'codigo': codigo,
      'pro': pro,
      'tam': tam,
      'valor': valor,
      'valor_dinheiro': valorDinheiro,
      'valordinheiro': valorDinheiro,
      'valor_prazo': valorPrazo,
      'valorprazo': valorPrazo,
      'quantidade': quantidade,
      'gra_quantidade': quantidade,
      'codbarra': codbarra,
      'gra_codbarra': codbarra,
    };

    Response response;
    if (codigo == 0) {
      response = await dio.post('/v1/grades', data: payload);
    } else {
      response = await dio.put('/v1/grades', data: payload);
    }

    final data = _extractData(response.data);
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return null;
  }

  Future<bool> deletarGrade(int id) async {
    try {
      final dio = await _buildDio();
      final response = await dio.delete('/v1/grades/$id');
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (_) {
      return false;
    }
  }
}
