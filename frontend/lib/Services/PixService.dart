import 'package:dio/dio.dart';
import '../Controller/Config.Controller.dart';
import '../Utils/dio_client.dart';

class PixCobranca {
  final String txid;
  final String copiaECola;
  final String status;
  final int expiracao;

  PixCobranca({
    required this.txid,
    required this.copiaECola,
    required this.status,
    required this.expiracao,
  });

  factory PixCobranca.fromJson(Map<String, dynamic> json) {
    return PixCobranca(
      txid: json['txid'] ?? '',
      copiaECola: json['copiaECola'] ?? '',
      status: json['status'] ?? 'ATIVA',
      expiracao: json['expiracao'] ?? 3600,
    );
  }
}

class PixStatus {
  final String txid;
  final String status;
  final bool pago;
  final String e2e;

  PixStatus({
    required this.txid,
    required this.status,
    required this.pago,
    required this.e2e,
  });

  factory PixStatus.fromJson(Map<String, dynamic> json) {
    return PixStatus(
      txid: json['txid'] ?? '',
      status: json['status'] ?? '',
      pago: json['pago'] == true,
      e2e: json['e2e'] ?? '',
    );
  }
}

class PixService {
  static PixService? _instance;
  late Dio _dio;

  PixService._internal();

  static PixService get instance {
    _instance ??= PixService._internal();
    return _instance!;
  }

  Future<String> _getBaseUrl() async {
    final url = await ConfigController.instance.getUrlBase();
    return url;
  }

  Future<Dio> _getDio() async {
    _dio = await DioClient.createDio(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
    );
    return _dio;
  }

  /// Gera uma cobrança imediata PIX no PSP configurado via ACBrPIXCD.
  /// Retorna [PixCobranca] com txid, copiaECola e status.
  Future<PixCobranca> gerarCobranca({
    required double valor,
    String? identificador,
    String? nomeDevedor,
    String? cpfCnpj,
    int expiracao = 3600,
  }) async {
    final dio = await _getDio();
    try {
      final response = await dio.post('/v1/pix/cobranca', data: {
        'valor': valor.toStringAsFixed(2).replaceAll(',', '.'),
        'identificador': identificador ?? '',
        'nomeDevedor': nomeDevedor ?? '',
        'cpfCnpj': cpfCnpj ?? '',
        'expiracao': expiracao,
      });

      if (response.statusCode == 201 || response.statusCode == 200) {
        return PixCobranca.fromJson(response.data);
      } else {
        throw Exception('Falha ao gerar cobrança PIX: ${response.statusCode}');
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['erro'] ?? e.message ?? 'Erro de conexão';
      throw Exception('Erro PIX: $msg');
    }
  }

  /// Consulta o status atual de uma cobrança PIX pelo txid.
  /// Retorna [PixStatus] com status = 'ATIVA' | 'CONCLUIDA' | 'CANCELADA'.
  Future<PixStatus> consultarStatus(String txid) async {
    final dio = await _getDio();
    try {
      final response = await dio.get('/v1/pix/cobranca/$txid');
      return PixStatus.fromJson(response.data);
    } on DioException catch (e) {
      final msg = e.response?.data?['erro'] ?? e.message ?? 'Erro de conexão';
      throw Exception('Erro ao consultar PIX: $msg');
    }
  }

  /// Cancela a cobrança PIX no PSP.
  Future<bool> cancelarCobranca(String txid) async {
    final dio = await _getDio();
    try {
      final response = await dio.post('/v1/pix/cancelar/$txid');
      final data = response.data;
      return data['sucesso'] == true;
    } on DioException {
      return false;
    }
  }
}
