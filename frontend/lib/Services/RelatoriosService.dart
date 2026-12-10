import 'package:dio/dio.dart';
import 'package:pdv_portal/Models/relatorio_resumo_model.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class RelatoriosService {
  static Future<Dio> _buildDio() async {
    return await DioClient.createDio();
  }

  static String _formatarErro(dynamic error) {
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Tempo de conexao esgotado. Tente novamente.';
      }
      if (error.type == DioExceptionType.connectionError) {
        return 'Servidor indisponivel. Verifique sua conexao e URL configurada.';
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

  /// ROTA 1: Carrega o Resumo (Gráficos, Top Produtos, Evolução Diária)
  static Future<RelatorioResumoModel> carregarResumo({
    required DateTime dataInicio,
    required DateTime dataFim,
    int pdv = 1,
  }) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get(
        '/v1/relatorios/resumo',
        queryParameters: {
          'dataInicio': _toYmd(dataInicio),
          'dataFim': _toYmd(dataFim),
          'pdv': pdv,
        },
      );

      final root = response.data as Map<String, dynamic>;
      final data =
          (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;

      final resumoVendas = (data['resumo_vendas'] ?? <String, dynamic>{})
          as Map<String, dynamic>;
      final resumoCaixa =
          (data['resumo_caixa'] ?? <String, dynamic>{}) as Map<String, dynamic>;

      final vendasPorDiaJson =
          (data['vendas_por_dia'] ?? <dynamic>[]) as List<dynamic>;
      final topProdutosJson =
          (data['top_produtos'] ?? <dynamic>[]) as List<dynamic>;

      return RelatorioResumoModel(
        totalVendas: (resumoVendas['total_vendas'] ?? 0).toDouble(),
        quantidadeVendas: resumoVendas['quantidade_vendas'] ?? 0,
        ticketMedio: (resumoVendas['ticket_medio'] ?? 0).toDouble(),
        totalCredito: (resumoCaixa['total_credito'] ?? 0).toDouble(),
        totalDebito: (resumoCaixa['total_debito'] ?? 0).toDouble(),
        saldo: (resumoCaixa['saldo'] ?? 0).toDouble(),
        vendasPorDia: vendasPorDiaJson
            .map((e) => VendasDiaResumo.fromJson(e as Map<String, dynamic>))
            .toList(),
        topProdutos: topProdutosJson
            .map((e) => ProdutoTopResumo.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatorio de resumo: $e');
    }
  }

  /// ROTA 2: Carrega a Listagem Analítica (Todas as Vendas e Pagamentos)
  static Future<Map<String, dynamic>> carregarVendasAnalitico({
    required DateTime dataInicio,
    required DateTime dataFim,
  }) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get(
        '/v1/relatorios/vendas-analitico',
        queryParameters: {
          'dataInicio': _toYmd(dataInicio),
          'dataFim': _toYmd(dataFim),
        },
      );

      final root = response.data as Map<String, dynamic>;
      final data =
          (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      return data;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatorio analitico: $e');
    }
  }

  /// ROTA 3: Carrega o Relatório de NFC-e emitidas
  static Future<Map<String, dynamic>> carregarNfceEmitidas({
    required DateTime dataInicio,
    required DateTime dataFim,
  }) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get(
        '/v1/relatorios/nfce-emitidas',
        queryParameters: {
          'dataInicio': _toYmd(dataInicio),
          'dataFim': _toYmd(dataFim),
        },
      );

      final root = response.data as Map<String, dynamic>;
      final data =
          (root['data'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      return data;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar relatorio NFC-e emitidas: $e');
    }
  }

  // Formato Universal YYYY-MM-DD evita problemas com rotas de API REST
  static String _toYmd(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }
}
