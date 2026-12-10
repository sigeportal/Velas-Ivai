import 'package:dio/dio.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class CaixaService {
  static Future<Dio> _buildDio() async {
    return await DioClient.createDio();
  }

  static String _formatarErro(dynamic error) {
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Tempo de conexão esgotado. Tente novamente.';
      }
      if (error.response != null) {
        final data = error.response?.data;

        // Lendo o campo "error" ou "message" definido na API
        if (data is Map) {
          if (data.containsKey('error') && data['error'] != null) {
            return data['error'].toString();
          }
          if (data.containsKey('message') && data['message'] != null) {
            return data['message'].toString();
          }
        }

        // Se a API retornar apenas uma string simples no erro
        if (data is String && data.isNotEmpty) {
          return data;
        }

        return 'Erro no servidor (HTTP ${error.response?.statusCode})';
      }
      return 'Servidor indisponível. Verifique a conexão.';
    }
    return error.toString();
  }

  /// GET /v1/caixa/status
  /// Verifica na nuvem se o caixa atual está aberto
  static Future<Map<String, dynamic>> consultarStatusCaixa() async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/caixa/status');

      if (response.statusCode == 200 && response.data != null) {
        return response.data as Map<String, dynamic>;
      }
      return {'success': false, 'message': 'Resposta inválida do servidor.'};
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao consultar status do caixa na API: $e');
    }
  }

  /// POST /v1/caixa/abrir
  static Future<bool> abrirCaixa({required int pdv, required int fun}) async {
    try {
      final dio = await _buildDio();

      final payload = {"pdv": pdv, "fun": fun};
      final response = await dio.post('/v1/caixa/abrir', data: payload);

      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao abrir o caixa na API: $e');
    }
  }

  /// POST /v1/caixa/fechar
  static Future<bool> fecharCaixa({required int pdv, required int fun}) async {
    try {
      final dio = await _buildDio();

      final payload = {"pdv": pdv, "fun": fun};

      final response = await dio.post('/v1/caixa/fechar', data: payload);

      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao fechar o caixa na API: $e');
    }
  }

  /// GET /v1/caixa/resumo
  /// Obtém o resumo financeiro detalhado do caixa aberto (Saldo inicial, entradas, saídas, formas de pagamento)
  static Future<Map<String, dynamic>> obterResumoCaixa({int pdv = 1}) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/caixa/resumo', queryParameters: {'pdv': pdv});

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map<String, dynamic>) {
          if (data.containsKey('data') && data['data'] is Map<String, dynamic>) {
            return data['data'] as Map<String, dynamic>;
          }
          return data;
        }
      }
      return {};
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao obter resumo do caixa: $e');
    }
  }
}
