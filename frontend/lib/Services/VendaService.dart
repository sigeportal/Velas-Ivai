import 'package:dio/dio.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class VendaService {
  late Dio dio;

  Future<Dio> _client() async {
    return await DioClient.createDio();
  }

  Future<Map<String, dynamic>> salvarVendaPendente(
      Map<String, dynamic> vendaData) async {
    try {
      dio = await _client();
      final response = await dio.post('/v1/vendas/salvas', data: vendaData);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return Map<String, dynamic>.from(response.data as Map);
      }
      throw Exception('Erro ao salvar venda: ${response.statusCode}');
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    }
  }

  Future<List<Map<String, dynamic>>> listarVendasSalvas({int? fun}) async {
    try {
      dio = await _client();
      final response = await dio.get(
        '/v1/vendas/salvas',
        queryParameters: fun != null && fun > 0 ? {'fun': fun} : null,
      );
      if (response.statusCode == 200) {
        return (response.data as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
      throw Exception('Erro ao listar vendas salvas: ${response.statusCode}');
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    }
  }

  Future<Map<String, dynamic>> buscarVendaSalva(int codigo) async {
    try {
      dio = await _client();
      final response = await dio.get('/v1/vendas/salvas/$codigo');
      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(response.data as Map);
      }
      throw Exception('Erro ao buscar venda salva: ${response.statusCode}');
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    }
  }

  Future<bool> excluirVendaSalva(int codigo) async {
    try {
      dio = await _client();
      final response = await dio.delete('/v1/vendas/salvas/$codigo');
      return response.statusCode == 200 || response.statusCode == 204;
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    }
  }

  // Inserir venda
  Future<Map<String, dynamic>> inserirVenda(
      Map<String, dynamic> vendaData) async {
    try {
      dio = await _client();
      final response = await dio.post(
        '/v1/vendas',
        data: vendaData,
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      } else {
        throw Exception('Erro ao inserir venda: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    } catch (e) {
      throw Exception('Erro inesperado: $e');
    }
  }

  // Buscar venda por ID
  Future<Map<String, dynamic>> buscarVenda(int vendaId) async {
    try {
      dio = await _client();
      final response = await dio.get('/v1/vendas/$vendaId');

      if (response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      } else {
        throw Exception('Erro ao buscar venda: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    } catch (e) {
      throw Exception('Erro inesperado: $e');
    }
  }

  // Listar vendas
  Future<List<Map<String, dynamic>>> listarVendas() async {
    try {
      dio = await _client();
      final response = await dio.get('/v1/vendas');

      if (response.statusCode == 200) {
        List<Map<String, dynamic>> vendas = [];
        for (var venda in response.data as List) {
          vendas.add(venda as Map<String, dynamic>);
        }
        return vendas;
      } else {
        throw Exception('Erro ao listar vendas: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    } catch (e) {
      throw Exception('Erro inesperado: $e');
    }
  }

  // Atualizar venda
  Future<Map<String, dynamic>> atualizarVenda(
    int vendaId,
    Map<String, dynamic> vendaData,
  ) async {
    try {
      dio = await _client();
      final response = await dio.put(
        '/v1/vendas/$vendaId',
        data: vendaData,
      );

      if (response.statusCode == 200) {
        return response.data as Map<String, dynamic>;
      } else {
        throw Exception('Erro ao atualizar venda: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    } catch (e) {
      throw Exception('Erro inesperado: $e');
    }
  }

  // Deletar venda
  Future<bool> deletarVenda(int vendaId) async {
    try {
      dio = await _client();
      final response = await dio.delete('/v1/vendas/$vendaId');

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        throw Exception('Erro ao deletar venda: ${response.statusCode}');
      }
    } on DioException catch (e) {
      throw Exception('Erro na requisição: ${e.message}');
    } catch (e) {
      throw Exception('Erro inesperado: $e');
    }
  }
}
