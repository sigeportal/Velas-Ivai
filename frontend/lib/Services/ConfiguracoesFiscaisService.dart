import 'dart:io';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class ConfiguracoesFiscaisService {
  static String defaultBaseUrl = 'https://servidor-nota-fiscal-fboxwqyjfq-rj.a.run.app';

  static Future<Dio> _buildDio() async {
    final prefs = await SharedPreferences.getInstance();
    final cnpjRaw = prefs.getString('fiscal_api_cnpj') ?? '';
    final cnpjLimpo = cnpjRaw.replaceAll(RegExp(r'[^0-9]'), '');
    final cnpjFinal = cnpjLimpo.isNotEmpty ? cnpjLimpo : '31797325000251';
    final senhaApi = prefs.getString('fiscal_api_senha') ?? 'portal3694';
    final customUrl = prefs.getString('fiscal_api_url') ?? defaultBaseUrl;
    final baseUrl = customUrl.trim().isEmpty ? defaultBaseUrl : customUrl.trim();

    String token = '';
    try {
      final loginDio = await DioClient.createDio(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      );
      final loginRes = await loginDio.post('/v1/auth/login', data: {
        'username': cnpjFinal,
        'password': senhaApi.isNotEmpty ? senhaApi : 'portal3694',
      });
      if (loginRes.statusCode == 200 && loginRes.data != null) {
        final data = loginRes.data['data'];
        if (data != null && data['token'] != null) {
          token = data['token'].toString();
        }
      }
    } catch (_) {}

    final dio = await DioClient.createDio(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 25),
      extraHeaders: {
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        'X-CNPJ': cnpjFinal,
        'X-Senha': senhaApi,
        'cnpj': cnpjFinal,
        'senha': senhaApi,
      },
    );
    return dio;
  }

  /// Busca as configurações fiscais cadastradas no servidor
  static Future<Map<String, dynamic>> buscarConfiguracoes() async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/configuracoes');
      if (response.data is Map<String, dynamic>) {
        final Map<String, dynamic> body = response.data;
        if (body.containsKey('data') && body['data'] is Map<String, dynamic>) {
          return body['data'] as Map<String, dynamic>;
        }
        return body;
      }
      return {};
    } catch (e) {
      rethrow;
    }
  }

  /// Salva ou atualiza as configurações fiscais no servidor
  static Future<bool> salvarConfiguracoes(Map<String, dynamic> payload) async {
    final dio = await _buildDio();
    try {
      final response = await dio.put('/v1/configuracoes', data: payload);
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      final response = await dio.post('/v1/configuracoes', data: payload);
      return response.statusCode == 200 || response.statusCode == 201;
    }
  }

  /// Envia o arquivo do certificado digital A1 (.pfx) com a senha
  static Future<bool> enviarCertificado(File arquivoPfx, String senhaCertificado) async {
    final dio = await _buildDio();
    final formData = FormData.fromMap({
      'arquivo': await MultipartFile.fromFile(arquivoPfx.path, filename: 'certificado.pfx'),
      'senha': senhaCertificado,
    });
    final response = await dio.post(
      '/v1/configuracoes/certificado',
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    return response.statusCode == 200 || response.statusCode == 201;
  }
}
