import 'package:pdv_portal/Models/empresa_model.dart';
import 'package:pdv_portal/Utils/dio_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EmpresaService {
  /// Busca dados da empresa na API
  /// Se der erro (sem internet), tenta buscar do cache local (SharedPreferences)
  static Future<Empresa> fetchDadosEmpresa() async {
    try {
      final dio = await DioClient.createDio(
        connectTimeout: const Duration(
            milliseconds: 5000), // Timeout curto para não travar impressão
        receiveTimeout: const Duration(milliseconds: 5000),
      );

      // Busca dados da empresa na rota principal (retorna uma lista)
      final response = await dio.get('/v1/empresa');

      Empresa empresa;

      // Verifica se a resposta é uma lista e pega o primeiro item
      if (response.data is List && (response.data as List).isNotEmpty) {
        empresa = Empresa.fromJson(response.data[0]);
      }
      // Fallback por segurança: caso a rota seja alterada para retornar um objeto direto futuramente
      else if (response.data is Map<String, dynamic>) {
        empresa = Empresa.fromJson(response.data);
      } else {
        throw Exception("Formato de resposta inesperado.");
      }

      // SALVA NO CACHE PARA USAR SE FICAR OFFLINE (Incluindo os novos dados de endereço do Mercado)
      final prefs = await SharedPreferences.getInstance();

      if (empresa.titulo1 != null) {
        await prefs.setString('empresa_titulo1', empresa.titulo1!);
      }
      if (empresa.titulo2 != null) {
        await prefs.setString('empresa_titulo2', empresa.titulo2!);
      }
      if (empresa.cnpj != null) {
        await prefs.setString('empresa_cnpj', empresa.cnpj!);
      }
      if (empresa.ie != null) {
        await prefs.setString('empresa_ie', empresa.ie!);
      }

      // Cache dos dados de endereço essenciais para a NFC-e
      if (empresa.logradouro != null)
        await prefs.setString('empresa_logradouro', empresa.logradouro!);
      if (empresa.numero != null)
        await prefs.setString('empresa_numero', empresa.numero!);
      if (empresa.bairro != null)
        await prefs.setString('empresa_bairro', empresa.bairro!);
      if (empresa.municipio != null)
        await prefs.setString('empresa_municipio', empresa.municipio!);
      if (empresa.uf != null) await prefs.setString('empresa_uf', empresa.uf!);
      if (empresa.cep != null)
        await prefs.setString('empresa_cep', empresa.cep!);
      if (empresa.fone != null)
        await prefs.setString('empresa_fone', empresa.fone!);

      return empresa;
    } catch (e) {
      print("Erro ao buscar empresa na API (usando cache): $e");

      // FALHA NA API: Tenta recuperar do cache local
      final prefs = await SharedPreferences.getInstance();
      return Empresa(
        titulo1: prefs.getString('empresa_titulo1') ?? 'MERCADO',
        titulo2:
            prefs.getString('empresa_titulo2') ?? 'Endereço não configurado',
        cnpj: prefs.getString('empresa_cnpj') ?? '',
        ie: prefs.getString('empresa_ie') ?? '',
        logradouro: prefs.getString('empresa_logradouro') ?? '',
        numero: prefs.getString('empresa_numero') ?? '',
        bairro: prefs.getString('empresa_bairro') ?? '',
        municipio: prefs.getString('empresa_municipio') ?? '',
        uf: prefs.getString('empresa_uf') ?? '',
        cep: prefs.getString('empresa_cep') ?? '',
        fone: prefs.getString('empresa_fone') ?? '',
      );
    }
  }
}
