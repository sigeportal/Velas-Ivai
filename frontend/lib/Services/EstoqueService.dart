import 'package:dio/dio.dart';
import 'package:pdv_portal/Models/estoque_item_model.dart';
import 'package:pdv_portal/Models/estoque_movimento_model.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class EstoqueService {
  static Future<Dio> _buildDio() async {
    return await DioClient.createDio();
  }

  static dynamic _extractData(dynamic responseData) {
    if (responseData is Map<String, dynamic>) {
      return responseData['data'] ??
          responseData['items'] ??
          responseData['result'] ??
          responseData;
    }
    return responseData;
  }

  static String _formatarErro(dynamic error) {
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Tempo de conexão esgotado.';
      }
      if (error.response != null) {
        final data = error.response?.data;
        if (data is Map && data.containsKey('message')) {
          return data['message'];
        }
        return 'Erro no servidor (HTTP ${error.response?.statusCode})';
      }
      return 'Servidor indisponível. Verifique a conexão.';
    }
    return error.toString();
  }

  /// GET /v1/estoque
  /// Lista todos os produtos com seu saldo atualizado
  static Future<List<EstoqueItem>> listar({String busca = ''}) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/estoque');
      final payload = _extractData(response.data);

      List<EstoqueItem> itens = [];
      if (payload is List) {
        itens = payload
            .map((e) => EstoqueItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      // Filtragem local dos produtos do estoque (pois a rota não requer parâmetros de busca)
      if (busca.isNotEmpty) {
        final termo = busca.toLowerCase();
        itens = itens.where((item) {
          return item.nome.toLowerCase().contains(termo) ||
              item.codigo.toString().contains(termo);
        }).toList();
      }

      return itens;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao carregar estoque: $e');
    }
  }

  /// POST /v1/estoque/{codigo}/ajuste
  /// Ajusta a quantidade e grava o log no banco
  static Future<void> ajustar({
    required int codigoProduto,
    required double quantidade,
    required String tipo,
    required String documento,
  }) async {
    try {
      final dio = await _buildDio();
      await dio.post('/v1/estoque/$codigoProduto/ajuste', data: {
        'quantidade': quantidade,
        'tipo': tipo,
        'documento': documento,
      });
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao ajustar estoque: $e');
    }
  }

  /// GET /v1/estoque/{codigo}/historico
  /// Puxa toda a movimentação de um produto
  static Future<List<EstoqueMovimento>> historico(int codigoProduto) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/estoque/$codigoProduto/historico');
      final payload = _extractData(response.data);
      if (payload is List) {
        return payload
            .map((e) => EstoqueMovimento.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao carregar histórico: $e');
    }
  }
}
