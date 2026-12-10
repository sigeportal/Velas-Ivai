import 'package:dio/dio.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class DashboardVendaDiaria {
  final String data;
  final double valor;

  DashboardVendaDiaria({required this.data, required this.valor});

  factory DashboardVendaDiaria.fromJson(Map<String, dynamic> json) {
    return DashboardVendaDiaria(
      data: (json['data'] ?? json['dia'] ?? '').toString(),
      valor: (json['valor'] ?? json['total'] ?? 0.0).toDouble(),
    );
  }
}

class DashboardTopProduto {
  final String nome;
  final double quantidade;
  final double total;

  DashboardTopProduto({
    required this.nome,
    required this.quantidade,
    required this.total,
  });

  factory DashboardTopProduto.fromJson(Map<String, dynamic> json) {
    return DashboardTopProduto(
      nome: (json['nome'] ?? json['descricao'] ?? json['produto'] ?? 'Produto').toString(),
      quantidade: (json['quantidade'] ?? json['qtd'] ?? 0.0).toDouble(),
      total: (json['total'] ?? json['valor'] ?? 0.0).toDouble(),
    );
  }
}

class DashboardEstatisticas {
  final double totalFaturado;
  final double ticketMedio;
  final double maiorVenda;
  final double maiorLucroVenda;
  final List<DashboardVendaDiaria> vendasDiarias;
  final List<DashboardTopProduto> topProdutos;

  DashboardEstatisticas({
    required this.totalFaturado,
    required this.ticketMedio,
    required this.maiorVenda,
    required this.maiorLucroVenda,
    required this.vendasDiarias,
    required this.topProdutos,
  });

  factory DashboardEstatisticas.fromJson(Map<String, dynamic> json) {
    final rootData = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;

    final List<dynamic> vendasJson =
        (rootData['vendasDiarias'] ?? rootData['vendas_diarias'] ?? rootData['grafico'] ?? <dynamic>[]) as List<dynamic>;
    final List<dynamic> topJson =
        (rootData['topProdutos'] ?? rootData['top_produtos'] ?? rootData['ranking'] ?? <dynamic>[]) as List<dynamic>;

    return DashboardEstatisticas(
      totalFaturado:
          (rootData['totalFaturado'] ?? rootData['total_faturado'] ?? rootData['faturado'] ?? 0.0).toDouble(),
      ticketMedio:
          (rootData['ticketMedio'] ?? rootData['ticket_medio'] ?? 0.0).toDouble(),
      maiorVenda:
          (rootData['maiorVenda'] ?? rootData['maior_venda'] ?? 0.0).toDouble(),
      maiorLucroVenda:
          (rootData['maiorLucroVenda'] ?? rootData['maior_lucro_venda'] ?? rootData['maior_lucro'] ?? 0.0).toDouble(),
      vendasDiarias: vendasJson
          .map((e) => DashboardVendaDiaria.fromJson(e as Map<String, dynamic>))
          .toList(),
      topProdutos: topJson
          .map((e) => DashboardTopProduto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DashboardService {
  static Future<Dio> _buildDio() async {
    return await DioClient.createDio(
      connectTimeout: const Duration(milliseconds: 30000),
      receiveTimeout: const Duration(milliseconds: 30000),
    );
  }

  static String _toDmY(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  static String _toYmd(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  static Future<DashboardEstatisticas> obterEstatisticas({
    DateTime? dataInicio,
    DateTime? dataFim,
  }) async {
    try {
      final dio = await _buildDio();
      final queryParams = <String, dynamic>{};

      if (dataInicio != null) {
        queryParams['dataInicio'] = _toDmY(dataInicio);
        queryParams['data_inicio'] = _toYmd(dataInicio);
      }
      if (dataFim != null) {
        queryParams['dataFim'] = _toDmY(dataFim);
        queryParams['data_fim'] = _toYmd(dataFim);
      }

      Response response;
      try {
        response = await dio.get(
          '/v1/dashboard/estatisticas',
          queryParameters: queryParams,
        );
      } catch (e) {
        // Tenta rota sem /v1 se a primeira falhar
        response = await dio.get(
          '/dashboard/estatisticas',
          queryParameters: queryParams,
        );
      }

      if (response.data is Map<String, dynamic>) {
        return DashboardEstatisticas.fromJson(response.data as Map<String, dynamic>);
      }

      throw Exception('Formato de resposta inválido do dashboard');
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        throw Exception('Tempo limite esgotado ao buscar estatísticas do dashboard.');
      }
      final msg = e.response?.data is Map
          ? (e.response?.data['message'] ?? e.response?.data['error'])
          : null;
      throw Exception(msg ?? 'Erro de conexão HTTP ${e.response?.statusCode}');
    } catch (e) {
      throw Exception('Falha ao carregar dados do Dashboard: $e');
    }
  }
}
