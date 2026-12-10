import '../Utils/dio_client.dart';

class DatasetRepository {
  Future<Map<String, dynamic>> fetchData(String sql) async {
    try {
      final dio = await DioClient.createDio();
      final response = await dio.post('/v1/dataset', data: {'sql': sql});
      return response.data as Map<String, dynamic>;
    } catch (e) {
      throw Exception(e);
    }
  }
}
