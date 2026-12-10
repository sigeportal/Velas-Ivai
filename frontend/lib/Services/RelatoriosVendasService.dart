import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class RelatoriosVendasService {
  static Future<Dio> _buildDio() async {
    return await DioClient.createDio();
  }

  static String _toYmd(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  static String _formatarErro(dynamic error) {
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Tempo de conexão esgotado. Tente novamente.';
      }
      if (error.type == DioExceptionType.connectionError) {
        return 'Servidor indisponível. Verifique sua conexão com o backend.';
      }

      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final message = data['message'] ?? data['error'];
        if (message is String && message.trim().isNotEmpty) {
          return message;
        }
      }

      if (error.response?.statusCode != null) {
        return 'Erro no servidor (HTTP ${error.response?.statusCode}).';
      }
    }
    return error.toString();
  }

  /// 1. Relatório de Vendas Diário
  static Future<Map<String, dynamic>> carregarVendasDiario({
    required DateTime dataInicio,
    required DateTime dataFim,
  }) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get(
        '/v1/relatorios/vendas/diario',
        queryParameters: {
          'dataInicio': _toYmd(dataInicio),
          'dataFim': _toYmd(dataFim),
        },
      );
      final root = response.data as Map<String, dynamic>;
      return (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatório diário: $e');
    }
  }

  /// 2. Relatório de Vendas Analítico
  static Future<Map<String, dynamic>> carregarVendasAnalitico({
    required DateTime dataInicio,
    required DateTime dataFim,
    int? cliente,
    int? grupo,
    int? vendedor,
  }) async {
    try {
      final dio = await _buildDio();
      final Map<String, dynamic> params = {
        'dataInicio': _toYmd(dataInicio),
        'dataFim': _toYmd(dataFim),
      };
      if (cliente != null && cliente > 0) params['cliente'] = cliente;
      if (grupo != null && grupo > 0) params['grupo'] = grupo;
      if (vendedor != null && vendedor > 0) params['vendedor'] = vendedor;

      final response = await dio.get(
        '/v1/relatorios/vendas/analitico',
        queryParameters: params,
      );
      final root = response.data as Map<String, dynamic>;
      return (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatório analítico: $e');
    }
  }

  /// 3. Relatório de Vendas Por Grupo
  static Future<Map<String, dynamic>> carregarVendasPorGrupo({
    required DateTime dataInicio,
    required DateTime dataFim,
  }) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get(
        '/v1/relatorios/vendas/por-grupo',
        queryParameters: {
          'dataInicio': _toYmd(dataInicio),
          'dataFim': _toYmd(dataFim),
        },
      );
      final root = response.data as Map<String, dynamic>;
      return (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatório por grupo: $e');
    }
  }

  /// 4. Relatório de Vendas Por Grupo Específico (Grupo E)
  static Future<Map<String, dynamic>> carregarVendasPorGrupoEspecifico({
    required DateTime dataInicio,
    required DateTime dataFim,
    required int grupo,
  }) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get(
        '/v1/relatorios/vendas/por-grupo-especifico',
        queryParameters: {
          'dataInicio': _toYmd(dataInicio),
          'dataFim': _toYmd(dataFim),
          'grupo': grupo,
        },
      );
      final root = response.data as Map<String, dynamic>;
      return (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatório de grupo específico: $e');
    }
  }

  /// 5. Relatório de Vendas Por Produto
  static Future<Map<String, dynamic>> carregarVendasPorProduto({
    required DateTime dataInicio,
    required DateTime dataFim,
    required int produto,
  }) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get(
        '/v1/relatorios/vendas/por-produto',
        queryParameters: {
          'dataInicio': _toYmd(dataInicio),
          'dataFim': _toYmd(dataFim),
          'produto': produto,
        },
      );
      final root = response.data as Map<String, dynamic>;
      return (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatório por produto: $e');
    }
  }

  /// 6. Relatório de Vendas Por Cliente
  static Future<Map<String, dynamic>> carregarVendasPorCliente({
    required DateTime dataInicio,
    required DateTime dataFim,
    required int cliente,
  }) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get(
        '/v1/relatorios/vendas/por-cliente',
        queryParameters: {
          'dataInicio': _toYmd(dataInicio),
          'dataFim': _toYmd(dataFim),
          'cliente': cliente,
        },
      );
      final root = response.data as Map<String, dynamic>;
      return (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatório por cliente: $e');
    }
  }

  /// 7. Relatório de Vendas Por Vendedor
  static Future<Map<String, dynamic>> carregarVendasPorVendedor({
    required DateTime dataInicio,
    required DateTime dataFim,
    int? vendedor,
  }) async {
    try {
      final dio = await _buildDio();
      final Map<String, dynamic> params = {
        'dataInicio': _toYmd(dataInicio),
        'dataFim': _toYmd(dataFim),
      };
      if (vendedor != null && vendedor > 0) params['vendedor'] = vendedor;

      final response = await dio.get(
        '/v1/relatorios/vendas/por-vendedor',
        queryParameters: params,
      );
      final root = response.data as Map<String, dynamic>;
      return (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatório por vendedor: $e');
    }
  }

  /// 8. Relatório de Comissão Por Vendedor
  static Future<Map<String, dynamic>> carregarComissaoVendedor({
    required DateTime dataInicio,
    required DateTime dataFim,
    int? vendedor,
  }) async {
    try {
      final dio = await _buildDio();
      final Map<String, dynamic> params = {
        'dataInicio': _toYmd(dataInicio),
        'dataFim': _toYmd(dataFim),
      };
      if (vendedor != null && vendedor > 0) params['vendedor'] = vendedor;

      final response = await dio.get(
        '/v1/relatorios/vendas/comissao-vendedor',
        queryParameters: params,
      );
      final root = response.data as Map<String, dynamic>;
      return (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatório de comissões: $e');
    }
  }

  /// 9. Relatório de Média por Tickets
  static Future<Map<String, dynamic>> carregarMediaTickets({
    required DateTime dataInicio,
    required DateTime dataFim,
  }) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get(
        '/v1/relatorios/vendas/media-tickets',
        queryParameters: {
          'dataInicio': _toYmd(dataInicio),
          'dataFim': _toYmd(dataFim),
        },
      );
      final root = response.data as Map<String, dynamic>;
      return (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatório de média por tickets: $e');
    }
  }
}
