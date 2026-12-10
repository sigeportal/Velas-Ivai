import 'package:dio/dio.dart';
import 'package:pdv_portal/Models/cliente_model.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class ClienteService {
  static Future<Dio> _buildDio() async {
    return await DioClient.createDio();
  }

  static dynamic _extractData(dynamic responseData) {
    if (responseData is Map<String, dynamic>) {
      return responseData['data'] ??
          responseData['clientes'] ??
          responseData['items'] ??
          responseData['result'] ??
          responseData;
    }
    return responseData;
  }

  static String formatarErro(dynamic error) {
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Tempo de conexão esgotado. Tente novamente.';
      }
      if (error.type == DioExceptionType.connectionError) {
        return 'Servidor indisponível. Verifique a conexão e a URL configurada.';
      }

      final status = error.response?.statusCode;
      final responseData = error.response?.data;
      final parsed = _extractData(responseData);

      if (parsed is Map<String, dynamic>) {
        final msg = parsed['message'] ?? parsed['error'] ?? parsed['msg'];
        if (msg is String && msg.trim().isNotEmpty) {
          return msg;
        }
      }

      if (status != null) {
        return 'Erro de comunicação com servidor (HTTP $status).';
      }

      return 'Falha na comunicação com o servidor.';
    }
    return error.toString();
  }

  /// Método auxiliar para processar a resposta do servidor e converter para Lista de Clientes
  static List<Cliente> _parseResponseToList(dynamic responseData) {
    final payload = _extractData(responseData);

    if (payload is List) {
      return payload
          .map((json) => Cliente.fromJson(json as Map<String, dynamic>))
          .toList();
    } else if (payload is Map<String, dynamic>) {
      if (payload.isNotEmpty) {
        return [Cliente.fromJson(payload)];
      }
    } else if (responseData is Map<String, dynamic>) {
      final dynamic data = _extractData(responseData);
      if (data is List) {
        return data
            .map((item) => Cliente.fromJson(item as Map<String, dynamic>))
            .toList();
      }
    }
    return [];
  }

  /// GET /v1/clientes
  /// Busca os clientes da API suportando paginação e faz a busca pelo FRONTEND
  static Future<List<Cliente>> obterClientes({
    int page = 1,
    int limit = 20,
    String busca = '',
  }) async {
    try {
      final dio = await _buildDio();

      // SE NÃO HOUVER BUSCA, FAZ A PAGINAÇÃO NORMAL NO SERVIDOR
      if (busca.isEmpty) {
        final queryParams = <String, dynamic>{
          'page': page,
          'limit': limit,
        };

        final response =
            await dio.get('/v1/clientes', queryParameters: queryParams);

        if (response.statusCode == 200) {
          return _parseResponseToList(response.data);
        } else {
          throw Exception('Erro ao buscar clientes: ${response.statusCode}');
        }
      }
      // SE HOUVER BUSCA, FAZEMOS O PROCESSAMENTO NO FRONTEND (Contorno para o Erro 206)
      else {
        // Pedimos "todos" os clientes ao servidor (Limitamos a um número bem grande para não travar o backend)
        // E NÃO passamos a variável 'busca' para não causar erro no SQL do Delphi.
        final queryParams = <String, dynamic>{
          'page': 1,
          'limit': 99999,
        };

        final response =
            await dio.get('/v1/clientes', queryParameters: queryParams);

        if (response.statusCode == 200) {
          List<Cliente> todosClientes = _parseResponseToList(response.data);

          final termo = busca.toLowerCase();

          // Filtra a lista inteira comparando nomes, cpf e telefones
          List<Cliente> clientesFiltrados = todosClientes.where((c) {
            return c.nome.toLowerCase().contains(termo) ||
                c.cnpj_cpf.toLowerCase().contains(termo) ||
                c.fone.toLowerCase().contains(termo);
          }).toList();

          // Simula a paginação (Infinite Scroll) manualmente no frontend
          final int startIndex = (page - 1) * limit;

          if (startIndex >= clientesFiltrados.length) {
            return []; // Retorna vazio se a página solicitada for maior que o resultado
          }

          int endIndex = startIndex + limit;
          if (endIndex > clientesFiltrados.length) {
            endIndex = clientesFiltrados.length;
          }

          // Retorna apenas o "pedaço" correspondente à página atual
          return clientesFiltrados.sublist(startIndex, endIndex);
        } else {
          throw Exception('Erro ao buscar clientes: ${response.statusCode}');
        }
      }
    } on DioException catch (e) {
      throw Exception(formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao buscar clientes: $e');
    }
  }

  /// GET /v1/clientes/{id}
  /// Busca um cliente específico pelo código
  static Future<Cliente?> obterClientePorCodigo(int codigo) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get('/v1/clientes/$codigo');

      if (response.statusCode == 200) {
        final payload = _extractData(response.data);
        if (payload is Map<String, dynamic>) {
          return Cliente.fromJson(payload);
        }
        return null;
      } else if (response.statusCode == 404) {
        return null;
      } else {
        throw Exception('Erro ao buscar cliente: ${response.statusCode}');
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null;
      }
      throw Exception(formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao buscar cliente: $e');
    }
  }

  static Map<String, dynamic> montarPayloadClienteBasico({
    required String nome,
    String cpfCnpj = '',
    String telefone = '',
    String celular = '',
    String dataNascimento = '',
    int datanascInt = 0,
    String email = '',
    String cidade = '',
    int codigo = 0,
  }) {
    final now = DateTime.now().toIso8601String();
    final telFinal = celular.isNotEmpty ? celular : telefone;
    return {
      'codigo': codigo,
      'nome': nome.trim(),
      'razao_social': nome.trim(),
      'endereco': '',
      'bairro': '',
      'cidade': cidade,
      'cep': '',
      'uf': '',
      'fone': telFinal,
      'email': email,
      'datac': now,
      'datau': now,
      'tipo': 'FISICA',
      'celular': telFinal,
      'endcorresp': '',
      'obs': dataNascimento.isNotEmpty ? 'Nasc: $dataNascimento' : '',
      'cnpj_cpf': cpfCnpj,
      'situacao': 'ATIVO',
      'plano': 0,
      'limite': 0,
      'datanasc': datanascInt,
      'rg': '',
      'pai': '',
      'mae': '',
      'fidelidade': 'N',
      'desconto': 0,
      'conjuge': '',
      'inadimplencia': 0,
      'insc_estadual': '',
      'insc_municipal': '',
      'cod_pais': 0,
      'suframa': '',
      'numero': '',
      'complemento': '',
      'classificacao': 0,
      'nota': '',
      'classificacao2': 0,
      'descontar': 'N',
      'cadastro': 'ATIVO',
      'data_u_a': 0,
      'bairroc': '',
      'cidadec': cidade,
      'limite_tit': 0,
      'tipo_entr': 0,
      'abc': '',
      'ordena_abc': 0,
      'vencimento': 0,
      'cid': 0,
      'indic_ie': '',
      'pmr': 0,
    };
  }

  /// POST /v1/clientes
  /// Cria um cliente online
  static Future<Cliente> criarCliente(Map<String, dynamic> payload) async {
    try {
      final dio = await _buildDio();
      final response = await dio.post('/v1/clientes', data: payload);
      final data = _extractData(response.data);
      if (data is Map<String, dynamic>) {
        return Cliente.fromJson(data);
      }
      throw Exception('Resposta inválida ao criar cliente');
    } on DioException catch (e) {
      throw Exception(formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao criar cliente: $e');
    }
  }

  /// PUT /v1/clientes
  /// Atualiza um cliente online
  static Future<Cliente> atualizarCliente(Map<String, dynamic> payload) async {
    try {
      final dio = await _buildDio();
      final response = await dio.put('/v1/clientes', data: payload);
      final data = _extractData(response.data);
      if (data is Map<String, dynamic>) {
        return Cliente.fromJson(data);
      }
      throw Exception('Resposta inválida ao atualizar cliente');
    } on DioException catch (e) {
      throw Exception(formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao atualizar cliente: $e');
    }
  }

  /// DELETE /v1/clientes/{id}
  /// Remove um cliente online
  static Future<void> deletarCliente(int codigo) async {
    try {
      final dio = await _buildDio();
      await dio.delete('/v1/clientes/$codigo');
    } on DioException catch (e) {
      throw Exception(formatarErro(e));
    } catch (e) {
      throw Exception('Erro ao deletar cliente: $e');
    }
  }
}
