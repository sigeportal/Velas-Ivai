import 'package:dio/dio.dart';
import 'package:pdv_portal/Services/ConciliacaoFiscalService.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class NfceService {
  // URL Fixa do Servidor de Nota Fiscal (Cloud)
  static const String _baseUrl =
      'https://servidor-nota-fiscal-fboxwqyjfq-rj.a.run.app';

  /// Realiza o login usando o CNPJ da empresa para obter o Token JWT
  static Future<String> login(String cnpj) async {
    try {
      final dio = await DioClient.createDio(
          baseUrl: _baseUrl,
          connectTimeout: const Duration(milliseconds: 10000),
          receiveTimeout: const Duration(milliseconds: 10000));

      // Limpa a formatação do CNPJ para garantir que só vão números
      final cnpjLimpo = cnpj.replaceAll(RegExp(r'[^0-9]'), '');

      if (cnpjLimpo.isEmpty) {
        throw Exception(
            "CNPJ da empresa não configurado. Impossível emitir NFC-e.");
      }

      final payload = {
        "username": cnpjLimpo,
        "password": "portal3694" // Senha padrão da API Fiscal
      };

      final response = await dio.post('/v1/auth/login', data: payload);

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data['data'];
        if (data != null && data['token'] != null) {
          return data['token'].toString();
        }
      }

      throw Exception("O servidor fiscal não retornou um Token válido.");
    } on DioException catch (e) {
      if (e.response != null) {
        final erro = e.response?.data;
        if (erro is Map && erro.containsKey('message')) {
          throw Exception("Falha na Autenticação Fiscal: ${erro['message']}");
        }
        throw Exception(
            "Falha na Autenticação Fiscal: HTTP ${e.response?.statusCode}");
      }
      throw Exception(
          "Servidor de Nota Fiscal indisponível. Verifique a ligação à Internet.");
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  /// Mapeia itens operacionais em itens fiscais via ConciliacaoFiscalService
  static Future<List<Map<String, dynamic>>> mapearItensFiscais(
      List<Map<String, dynamic>> itens) async {
    return await ConciliacaoFiscalService().mapearItensFiscais(itens);
  }

  /// Submete o payload formatado para a rota de emissão de NFC-e
  static Future<Map<String, dynamic>> emitirNfce(
      String token, Map<String, dynamic> payloadNfce) async {
    try {
      if (payloadNfce['itens'] is List) {
        final rawItens = List<Map<String, dynamic>>.from(
            (payloadNfce['itens'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map)));
        final itensMapeados =
            await ConciliacaoFiscalService().mapearItensFiscais(rawItens);
        payloadNfce['itens'] = itensMapeados;
      }

      final dio = await DioClient.createDio(
          baseUrl: _baseUrl,
          connectTimeout: const Duration(milliseconds: 30000),
          receiveTimeout: const Duration(milliseconds: 30000),
          extraHeaders: {
            'Authorization': 'Bearer $token',
          });

      final response = await dio.post('/v1/nfce', data: payloadNfce);

      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }

      throw Exception("Resposta inválida da SEFAZ.");
    } on DioException catch (e) {
      if (e.response != null) {
        final erro = e.response?.data;
        if (erro is Map && erro.containsKey('message')) {
          throw Exception("Erro ao emitir NFC-e: ${erro['message']}");
        }
        if (erro is Map && erro.containsKey('error')) {
          throw Exception("Erro ao emitir NFC-e: ${erro['error']}");
        }
        if (erro is Map && erro.containsKey('errors')) {
          throw Exception("Erro ao emitir NFC-e: ${erro['errors']}");
        }
        if (erro != null && erro.toString().trim().isNotEmpty) {
          throw Exception("Erro ao emitir NFC-e: ${erro.toString()}");
        }
        throw Exception("Erro HTTP ${e.response?.statusCode} ao emitir NFC-e.");
      }
      throw Exception("Tempo limite excedido a aguardar resposta da SEFAZ.");
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  /// Lista as NFC-e emitidas
  static Future<List<dynamic>> listarNfce(String token,
      {int limit = 50}) async {
    try {
      final dio = await DioClient.createDio(
          baseUrl: _baseUrl,
          extraHeaders: {
            'Authorization': 'Bearer $token',
          });

      final response =
          await dio.get('/v1/nfce', queryParameters: {'limit': limit});

      if (response.statusCode == 200 && response.data != null) {
        if (response.data is List) {
          return response.data as List<dynamic>;
        } else if (response.data is Map && response.data['data'] != null) {
          return response.data['data'] as List<dynamic>;
        }
        return [];
      }
      return [];
    } catch (e) {
      throw Exception("Erro ao listar NFC-e: $e");
    }
  }

  /// Cancela uma NFC-e
  static Future<void> cancelarNfce(String token, String chave, String protocolo,
      String justificativa) async {
    try {
      final dio = await DioClient.createDio(
          baseUrl: _baseUrl,
          extraHeaders: {
            'Authorization': 'Bearer $token',
          });

      final payload = {"protocolo": protocolo, "justificativa": justificativa};

      await dio.post('/v1/nfce/$chave/cancelar', data: payload);
    } catch (e) {
      if (e is DioException && e.response != null) {
        final erro = e.response?.data;
        if (erro is Map && erro.containsKey('message')) {
          throw Exception("Erro: ${erro['message']}");
        }
      }
      throw Exception("Erro ao cancelar a NFC-e: $e");
    }
  }

  /// Obtém o XML da NFC-e (Retorna como String)
  static Future<String> obterXml(String token, String chave) async {
    try {
      final dio = await DioClient.createDio(
          baseUrl: _baseUrl,
          extraHeaders: {
            'Accept': 'application/xml',
            'Authorization': 'Bearer $token',
          });

      final response = await dio.get('/v1/nfce/$chave/xml');
      return response.data.toString();
    } catch (e) {
      throw Exception("Erro ao obter o XML: $e");
    }
  }

  /// Obtém o DANFE da NFC-e em formato PDF (Retorna os bytes)
  static Future<List<int>> obterDanfe(String token, String chave) async {
    try {
      final dio = await DioClient.createDio(
          baseUrl: _baseUrl,
          extraHeaders: {
            'Accept': 'application/pdf',
            'Authorization': 'Bearer $token',
          });

      final response = await dio.get('/v1/nfce/$chave/danfe',
          options: Options(responseType: ResponseType.bytes));
      return response.data;
    } catch (e) {
      throw Exception("Erro ao obter o DANFE: $e");
    }
  }
}
