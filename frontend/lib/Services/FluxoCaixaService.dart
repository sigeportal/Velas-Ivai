import 'package:dio/dio.dart';
import 'package:pdv_portal/Models/fluxo_caixa_model.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class FluxoCaixaService {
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

  static Future<List<Map<String, dynamic>>> listarContas() async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/fluxo-caixa/contas');
      final raw = response.data;
      List<dynamic> data = [];
      if (raw is Map<String, dynamic>) {
        final d = raw['data'] ?? raw['itens'] ?? raw['contas'];
        if (d is List) data = d;
      } else if (raw is List) {
        data = raw;
      }
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return [
        {'codigo': 0, 'descricao': 'Caixa Fisico (MOV_CON = 0)'},
      ];
    }
  }

  static Future<FluxoCaixaResumo> listar({
    required DateTime dataInicio,
    required DateTime dataFim,
    int pdv = 1,
    int? movCon,
  }) async {
    try {
      final dio = await _buildDio();
      final queryParams = <String, dynamic>{
        'dataInicio': _toDmY(dataInicio),
        'dataFim': _toDmY(dataFim),
        'pdv': pdv,
      };
      if (movCon != null) {
        queryParams['movCon'] = movCon;
        queryParams['MOV_CON'] = movCon;
      }
      final response = await dio.get(
        '/v1/fluxo-caixa',
        queryParameters: queryParams,
      );

      // Safe casting para release mode (evita TypeError no AOT)
      final raw = response.data;
      Map<String, dynamic> data = {};
      if (raw is Map<String, dynamic>) {
        final d = raw['data'];
        if (d is Map<String, dynamic>) {
          data = d;
        } else {
          data = raw;
        }
      }

      Map<String, dynamic> totais = {};
      final totaisRaw = data['totais'];
      if (totaisRaw is Map<String, dynamic>) {
        totais = totaisRaw;
      } else if (totaisRaw is Map) {
        totais = Map<String, dynamic>.from(totaisRaw);
      }

      final itensRaw = data['itens'];
      List<dynamic> itensJson = [];
      if (itensRaw is List) itensJson = itensRaw;

      double _toDouble(dynamic v) {
        if (v == null) return 0.0;
        if (v is num) return v.toDouble();
        return double.tryParse(v.toString()) ?? 0.0;
      }

      final itens = itensJson
          .whereType<Map>()
          .map((e) => FluxoCaixaLancamento.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      return FluxoCaixaResumo(
        totalCredito: _toDouble(totais['total_credito']),
        totalDebito: _toDouble(totais['total_debito']),
        saldo: _toDouble(totais['saldo']),
        itens: itens,
      );
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao carregar fluxo de caixa: $e');
    }
  }

  static Future<void> lancar({
    required String tipo,
    required double valor,
    String descricao = '',
    int pdv = 1,
    int movCon = 0,
    String planoContas = '',
  }) async {
    try {
      final dio = await _buildDio();
      await dio.post('/v1/fluxo-caixa/lancamentos', data: {
        'tipo': tipo,
        'valor': valor,
        'descricao': descricao,
        'pdv': pdv,
        'movCon': movCon,
        'MOV_CON': movCon,
        'planoContas': planoContas,
        'plano_contas': planoContas,
      });
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Falha ao lancar movimentacao: $e');
    }
  }

  static String _toYmd(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  static String _toDmY(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }
}
