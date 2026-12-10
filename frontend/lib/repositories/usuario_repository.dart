import '../Models/usuario_model.dart';
import '../Utils/dio_client.dart';

class UsuarioRepository {
  Future<List<UsuarioModel>> fetchUsuario() async {
    try {
      final dio = await DioClient.createDio();
      final response = await dio.get('/v1/usuarios');
      final list = response.data as List;
      return list.map((e) => UsuarioModel.fromMap(e)).toList();
    } catch (e) {
      throw Exception(e);
    }
  }

  Future<List<UsuarioModel>> fetchUsuarios() async {
    return await fetchUsuario();
  }

  Future<UsuarioModel> fetchLogin(String login, String senha) async {
    try {
      final dio = await DioClient.createDio();
      final response = await dio.post('/v1/login', data: {
        'login': login,
        'senha': senha,
      });
      if (response.statusCode == 200) {
        return UsuarioModel.fromMap(response.data as Map<String, dynamic>);
      } else {
        throw Exception('Usuario não autorizado');
      }
    } catch (e) {
      throw Exception(e);
    }
  }

  Future<bool> salvarPermissoesUsuario(int idUsuario, Map<String, dynamic> payload) async {
    try {
      final dio = await DioClient.createDio(
        connectTimeout: const Duration(milliseconds: 15000),
        receiveTimeout: const Duration(milliseconds: 15000),
      );
      final response = await dio.post(
        '/v1/usuarios/$idUsuario/permissoes',
        data: payload,
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }
}
