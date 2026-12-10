import 'package:pdv_portal/Models/complementos_model.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

Future<List<Complementos>> fetchComplementos(int grupo) async {
  final dio = await DioClient.createDio();
  final response = await dio.get<List>('/v1/complementos/$grupo');
  final resultado =
      response.data!.map((json) => Complementos.fromJson(json)).toList();
  return resultado;
}
