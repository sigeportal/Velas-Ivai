import '../Utils/dio_client.dart';

class FunctionsRepository {
  Future<int> fetchIncrementaGenerator(String generator) async {
    try {
      final dio = await DioClient.createDio();
      final response = await dio
          .post('/v1/incrementa_generator', data: {'generator': generator});
      final data = response.data as Map<String, dynamic>;
      return data['codigo'] as int;
    } catch (e) {
      throw Exception(e);
    }
  }
}
