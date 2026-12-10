import 'package:dio/dio.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Models/grade_produto_model.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class ProdutosService {
  Future<Dio> _buildDio() async {
    return await DioClient.createDio();
  }

  dynamic _extractData(dynamic responseData) {
    if (responseData is Map<String, dynamic>) {
      return responseData['data'] ??
          responseData['items'] ??
          responseData['result'] ??
          responseData;
    }
    return responseData;
  }

  String _formatarErro(dynamic error) {
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Tempo de conexão esgotado.';
      }
      if (error.response != null) {
        final data = error.response?.data;
        if (data is Map) {
          final msg = data['erro'] ?? data['error'] ?? data['message'] ?? data['mensagem'];
          if (msg != null && msg.toString().trim().isNotEmpty) {
            return msg.toString();
          }
        }
        return 'Erro no servidor (HTTP ${error.response?.statusCode})';
      }
      return 'Servidor indisponível. Verifique a conexão.';
    }
    return error.toString();
  }

  // ==========================================
  // ROTAS DE PRODUTOS COM PAGINAÇÃO
  // ==========================================

  Future<List<Produtos>> fetchProdutos(
      {int? grupo,
      int page = 1,
      int limit = 15,
      String? busca,
      String? filtroEstoque,
      CancelToken? cancelToken}) async {
    try {
      final dio = await _buildDio();

      // Monta os parâmetros de paginação e filtros
      final Map<String, dynamic> queryParams = {
        'page': page,
        'limit': limit,
      };

      if (busca != null && busca.trim().isNotEmpty) {
        queryParams['busca'] = busca.trim();
      }

      if (grupo != null && grupo > 0) {
        queryParams['grupo'] = grupo;
      }

      if (filtroEstoque != null &&
          filtroEstoque.trim().isNotEmpty &&
          filtroEstoque != 'todos') {
        queryParams['filtro_estoque'] = filtroEstoque.trim();
      }

      final response = await dio.get(
        '/v1/produtos',
        queryParameters: queryParams,
        cancelToken: cancelToken,
      );

      final payload = _extractData(response.data);
      if (payload is List) {
        return payload
            .map((e) => Produtos.fromJson(e as Map<String, dynamic>))
            .toList();
      } else if (payload is Map<String, dynamic> && payload.isNotEmpty) {
        return [Produtos.fromJson(payload)];
      }
      return [];
    } on DioException catch (e) {
      if (e.type == DioExceptionType.cancel) rethrow;
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao buscar produtos: $e');
    }
  }

  Future<Produtos> fetchProduto(int codigo) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/produtos/$codigo');
      final payload = _extractData(response.data);
      if (payload is Map<String, dynamic>) {
        return Produtos.fromJson(payload);
      }
      throw Exception('Produto não encontrado');
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao buscar produto: $e');
    }
  }

  Future<Map<String, dynamic>?> criarProduto(
      Map<String, dynamic> payload) async {
    try {
      final dio = await _buildDio();
      try {
        final response =
            await dio.post('/v1/produtos/cadastro-rapido', data: payload);
        if (response.statusCode == 200 || response.statusCode == 201) {
          final raw = response.data;
          if (raw is Map<String, dynamic>) return raw;
          if (raw is Map) return Map<String, dynamic>.from(raw);
          return <String, dynamic>{'sucesso': true};
        }
      } catch (_) {}

      final response = await dio.post('/v1/produtos', data: payload);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final raw = response.data;
        if (raw is Map<String, dynamic>) return raw;
        if (raw is Map) return Map<String, dynamic>.from(raw);
        return <String, dynamic>{'sucesso': true};
      }
      return null;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao criar produto: $e');
    }
  }

  Future<bool> atualizarProduto(Map<String, dynamic> payload) async {
    try {
      final dio = await _buildDio();
      try {
        final response =
            await dio.put('/v1/produtos/cadastro-rapido', data: payload);
        if (response.statusCode == 200 || response.statusCode == 204)
          return true;
      } catch (_) {}

      final response = await dio.put('/v1/produtos', data: payload);
      return response.statusCode == 200 || response.statusCode == 204;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao atualizar produto: $e');
    }
  }

  Future<String?> fetchFotoProduto(int codigo) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/produtos/$codigo/foto');
      final payload = _extractData(response.data);
      if (payload is Map) {
        if (payload.containsKey('base64')) return payload['base64']?.toString();
        if (payload.containsKey('foto')) return payload['foto']?.toString();
        if (payload.containsKey('imagem')) return payload['imagem']?.toString();
      } else if (payload is String) {
        return payload;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<bool> enviarFotoProduto(int codigo, String base64Str,
      {String extensao = 'jpg'}) async {
    try {
      final dio = await _buildDio();
      final response = await dio.post(
        '/v1/produtos/$codigo/foto',
        data: {
          'base64': base64Str,
          'extensao': extensao,
        },
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao enviar foto do produto: $e');
    }
  }

  // ==========================================
  // ROTAS DE CATEGORIAS E GRADES
  // ==========================================

  Future<List<Map<String, dynamic>>> obterCategorias() async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/categorias');

      final payload = _extractData(response.data);
      if (payload is List) {
        return List<Map<String, dynamic>>.from(payload);
      }
      return [];
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao buscar categorias: $e');
    }
  }

  Future<List<dynamic>> fetchNiveisProduto(int codigoProduto) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/produtos/$codigoProduto/niveis');
      final payload = _extractData(response.data);
      return payload is List ? payload : [];
    } catch (e) {
      return [];
    }
  }

  Future<List<GradeProduto>> fetchGradesProduto(int codigoProduto) async {
    try {
      final dio = await _buildDio();
      try {
        final response = await dio.get('/v1/grades/produto/$codigoProduto');
        final payload = _extractData(response.data);
        if (payload is List) {
          return payload.map((e) => GradeProduto.fromJson(e)).toList();
        } else if (payload is Map) {
          return [GradeProduto.fromJson(payload)];
        }
      } catch (_) {}

      final response = await dio.get('/v1/produtos/grades/$codigoProduto');
      final payload = _extractData(response.data);
      if (payload is List) {
        return payload.map((e) => GradeProduto.fromJson(e)).toList();
      } else if (payload is Map) {
        return [GradeProduto.fromJson(payload)];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<GradeProduto> fetchGradeProduto(
      int? codigoProduto, String tamanho) async {
    try {
      final dio = await _buildDio();
      final response =
          await dio.get('/v1/produtos/grades/$codigoProduto/$tamanho');
      final payload = _extractData(response.data);
      if (payload != null) {
        return GradeProduto.fromJson(payload);
      }
      throw Exception("Grade não encontrada");
    } on DioException catch (e) {
      throw Exception(_formatarErro(e));
    } catch (e) {
      throw Exception("Erro ao buscar grade: $e");
    }
  }
}
