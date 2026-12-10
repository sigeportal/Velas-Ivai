import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class DatasetService {
  static Future<Dio> _buildDio() async {
    return await DioClient.createDio();
  }

  static String _formatarErro(dynamic error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final message = data['message'] ?? data['error'] ?? data['msg'];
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

  /// Executa uma consulta SQL (SELECT) e retorna a lista de linhas
  static Future<List<Map<String, dynamic>>> query(String sql) async {
    try {
      final dio = await _buildDio();
      final response = await dio.post('/v1/dataset', data: {'sql': sql});
      dynamic raw = response.data;

      if (raw is String) {
        try {
          raw = jsonDecode(raw);
        } catch (_) {}
      }

      List<Map<String, dynamic>> normalizeRows(List list) {
        return list.map((e) {
          if (e is! Map) return <String, dynamic>{};
          final origMap = Map<String, dynamic>.from(e);
          final normMap = <String, dynamic>{};
          origMap.forEach((key, value) {
            normMap[key] = value;
            normMap[key.toLowerCase()] = value;
            normMap[key.toUpperCase()] = value;
          });
          return normMap;
        }).toList();
      }

      if (raw is List) {
        return normalizeRows(raw);
      } else if (raw is Map) {
        final data = raw['data'] ??
            raw['itens'] ??
            raw['result'] ??
            raw['records'] ??
            raw['rows'] ??
            raw['dados'];

        if (data is List) {
          return normalizeRows(data);
        } else if (data is Map) {
          // Tratamento para o caso em que o Delphi retorna data contendo ToJSONObject()
          return normalizeRows([data]);
        }

        final rawMap = Map<String, dynamic>.from(raw);
        rawMap.remove('msg');
        if (rawMap.isNotEmpty) {
          return normalizeRows([rawMap]);
        }
      }
      return [];
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao executar consulta SQL: $e');
    }
  }

  /// Executa um comando SQL (INSERT, UPDATE, DELETE)
  static Future<bool> execute(String sql) async {
    try {
      final dio = await _buildDio();
      final response = await dio.post('/v1/dataset', data: {'sql': sql});
      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao executar comando SQL: $e');
    }
  }

  /// Retorna o próximo código incremental gerador (MAX + 1) para uma tabela
  static Future<int> obterProximoCodigo(
      String tabela, String campoCodigo) async {
    try {
      final sql =
          'SELECT COALESCE(MAX($campoCodigo), 0) + 1 AS PROXIMO FROM $tabela';
      final res = await query(sql);
      if (res.isNotEmpty) {
        final firstRow = res.first;
        final val = firstRow['PROXIMO'] ??
            firstRow['proximo'] ??
            firstRow['PROX'] ??
            firstRow['proximo_codigo'] ??
            1;
        if (val is num) return val.toInt();
        return int.tryParse(val.toString()) ?? 1;
      }
      return 1;
    } catch (_) {
      return DateTime.now().millisecondsSinceEpoch % 1000000;
    }
  }
}
