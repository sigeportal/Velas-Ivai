import 'package:pdv_portal/Models/categoria_model.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

Future<List<Categoria>> fetchCategorias() async {
  final dio = await DioClient.createDio();
  final response = await dio.get<List>('/v1/categorias');
  final resultado =
      response.data!.map((json) => Categoria.fromJson(json)).toList();
  return resultado;
}

Future<String?> fetchFotoCategoria(int? codigo) async {
  final dio = await DioClient.createDio();
  final response = await dio.get('/v1/categorias/$codigo/foto');
  final resultado = Map<String, dynamic>.from(response.data);
  return resultado['base64'];
}
