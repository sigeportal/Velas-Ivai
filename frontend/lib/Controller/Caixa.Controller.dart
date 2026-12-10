import 'package:flutter/foundation.dart';
import 'package:pdv_portal/Services/Local_storage.Service.dart';
import 'package:pdv_portal/Services/CaixaService.dart';

class CaixaController extends ChangeNotifier {
  static final CaixaController instance = CaixaController._();
  CaixaController._();

  bool _isCaixaAberto = false;
  double _saldoAbertura = 0.0;
  DateTime? _dataAbertura;

  bool get isCaixaAberto => _isCaixaAberto;
  double get saldoAbertura => _saldoAbertura;
  DateTime? get dataAbertura => _dataAbertura;

  final LocalStorageService _localStorage = LocalStorageService();

  /// Verifica o status do caixa.
  /// 1º Tenta a Cloud (Nuvem) para manter a verdade absoluta.
  /// 2º Se falhar a internet, usa o Cache Local.
  Future<void> verificarStatusCaixa() async {
    try {
      // 1. Tenta consultar a API na nuvem
      final response = await CaixaService.consultarStatusCaixa();

      if (response['success'] == true && response['data'] != null) {
        final data = response['data'];
        bool isAberto = data['aberto'] == true;

        _isCaixaAberto = isAberto;

        if (isAberto) {
          // Extrai data e hora da API (ex: "2026-06-10" e "10:08:29")
          String dataStr = data['data_abertura'] ?? '';
          String horaStr = data['hora_abertura'] ?? '00:00:00';

          if (dataStr.isNotEmpty) {
            _dataAbertura = DateTime.tryParse("${dataStr}T$horaStr");
          } else {
            _dataAbertura = DateTime.now();
          }

          // Sincroniza (Força) o cache local com a verdade da nuvem
          await _localStorage.put('caixa_status', 'aberto');
          await _localStorage.put(
              'caixa_data_abertura', _dataAbertura!.toIso8601String());
        } else {
          // Nuvem diz que está fechado. Limpamos o estado e o cache.
          _saldoAbertura = 0.0;
          _dataAbertura = null;
          await _localStorage.put('caixa_status', 'fechado');
          await _localStorage.put('caixa_saldo_abertura', '0.0');
          await _localStorage.put('caixa_data_abertura', '');
        }
      }
    } catch (e) {
      print(
          "Aviso: Falha ao validar status do caixa na nuvem. A utilizar cache local. Detalhe: $e");

      // 2. Fallback (Modo Offline) - Tenta recuperar do Cache Local
      final statusStr = await _localStorage.get('caixa_status') ?? 'fechado';
      final saldoStr = await _localStorage.get('caixa_saldo_abertura') ?? '0.0';
      final dataStr = await _localStorage.get('caixa_data_abertura');

      _isCaixaAberto = statusStr == 'aberto';
      _saldoAbertura = double.tryParse(saldoStr) ?? 0.0;

      if (dataStr != null && dataStr.toString().isNotEmpty) {
        _dataAbertura = DateTime.tryParse(dataStr.toString());
      }
    }

    notifyListeners();
  }

  /// Abre o caixa comunicando com a API e guarda no Cache
  Future<bool> abrirCaixa(int idFuncionario) async {
    try {
      // 1. Chama a API para ABRIR O CAIXA (Sessão)
      bool sucessoApi =
          await CaixaService.abrirCaixa(pdv: 1, fun: idFuncionario);

      if (!sucessoApi) return false;

      // 2. Salva no cache local e atualiza estado
      _isCaixaAberto = true;
      _dataAbertura = DateTime.now();

      await _localStorage.put('caixa_status', 'aberto');
      await _localStorage.put(
          'caixa_data_abertura', _dataAbertura!.toIso8601String());

      notifyListeners();
      return true;
    } catch (e) {
      print("Erro ao abrir caixa: $e");
      throw Exception(e.toString());
    }
  }

  /// Fecha o caixa comunicando com a API e limpa o Cache
  Future<bool> fecharCaixa(int idFuncionario) async {
    try {
      // 1. Chama a API para FECHAR O CAIXA
      bool sucessoApi =
          await CaixaService.fecharCaixa(pdv: 1, fun: idFuncionario);

      if (!sucessoApi) return false;

      // 2. Limpa o cache local e atualiza estado
      _isCaixaAberto = false;
      _saldoAbertura = 0.0;
      _dataAbertura = null;

      await _localStorage.put('caixa_status', 'fechado');
      await _localStorage.put('caixa_saldo_abertura', '0.0');
      await _localStorage.put('caixa_data_abertura', '');

      notifyListeners();
      return true;
    } catch (e) {
      print("Erro ao fechar caixa: $e");
      throw Exception(e.toString());
    }
  }
}
