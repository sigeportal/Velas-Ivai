import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Interfaces/Local_Storage.Interface.dart';
import 'package:pdv_portal/Services/Local_storage.Service.dart';
import 'package:flutter/material.dart';

class ConfigController {
  static final ConfigController instance = ConfigController._();
  final ILocalStorage storage = LocalStorageService();

  final baseURL = ValueNotifier<String>(kDefaultBaseUrl);
  final useTables = ValueNotifier<bool>(false);
  final tableCount = ValueNotifier<int>(0);
  final pdvBackgroundHex = ValueNotifier<String>('C62828');
  final primaryColorHex = ValueNotifier<String>('C62828');
  final secondaryColorHex = ValueNotifier<String>('C62828');
  final pdvLogoPath = ValueNotifier<String>('');
  final loginLogoPath = ValueNotifier<String>('');
  final pdvTitle = ValueNotifier<String>('PDV Portal');
  final pdvNumero = ValueNotifier<int>(1);

  // Propriedades mantidas para retrocompatibilidade sem quebrar chamadas legadas
  final cdApiBaseUrl = ValueNotifier<String>(kDefaultBaseUrl);
  final cdFilialCodigo = ValueNotifier<int>(1);
  bool get isCdConfigurado => true;

  Future<String> getUrlBase() async {
    final current = baseURL.value.trim();
    if (current.isNotEmpty) {
      return current.endsWith('/') ? current.substring(0, current.length - 1) : current;
    }
    await getConfig();
    final loaded = baseURL.value.trim();
    if (loaded.isNotEmpty) {
      return loaded.endsWith('/') ? loaded.substring(0, loaded.length - 1) : loaded;
    }
    return kDefaultBaseUrl;
  }

  // Redireciona chamadas legadas de CD para a Base URL unificada
  Future<String> getCdUrlBase() async => getUrlBase();

  Future<void> saveCdConfig(String url, int filial) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isNotEmpty) {
      baseURL.value = cleanUrl;
      await storage.put('urlBase', cleanUrl);
    }
  }

  ConfigController._() {
    getConfig();
  }

  Future<void> getConfig() async {
    // Busca a URL base salva ou usa a padrão do Cloud Run
    var url = await storage.get('urlBase');
    if (url != null && url.toString().trim().isNotEmpty) {
      baseURL.value = url.toString().trim();
    } else {
      baseURL.value = kDefaultBaseUrl;
    }

    // Título do PDV
    var savedPdvTitle = await storage.get('pdvTitle');
    if (savedPdvTitle != null && savedPdvTitle.toString().trim().isNotEmpty) {
      pdvTitle.value = savedPdvTitle.toString().trim();
    } else {
      pdvTitle.value = 'PDV Portal';
    }

    // Busca a configuração de mesas
    var savedUseTables = await storage.get('useTables');
    if (savedUseTables != null) {
      useTables.value = savedUseTables == true || savedUseTables == 'true';
    }

    // Busca a quantidade de mesas
    var savedTableCount = await storage.get('tableCount');
    if (savedTableCount != null) {
      tableCount.value = int.tryParse(savedTableCount.toString()) ?? 0;
    }

    var savedPdvBackgroundHex = await storage.get('pdvBackgroundHex');
    if (savedPdvBackgroundHex != null) {
      final value = savedPdvBackgroundHex.toString().trim();
      pdvBackgroundHex.value = value.isEmpty ? 'C62828' : value;
    }

    var savedPrimaryColorHex = await storage.get('primaryColorHex');
    if (savedPrimaryColorHex != null) {
      final value = savedPrimaryColorHex.toString().trim();
      primaryColorHex.value = value.isEmpty ? 'C62828' : value;
    }

    var savedSecondaryColorHex = await storage.get('secondaryColorHex');
    if (savedSecondaryColorHex != null) {
      final value = savedSecondaryColorHex.toString().trim();
      secondaryColorHex.value = value.isEmpty ? 'C62828' : value;
    }

    var savedPdvLogoPath = await storage.get('pdvLogoPath');
    if (savedPdvLogoPath != null) {
      pdvLogoPath.value = savedPdvLogoPath.toString();
    }

    var savedLoginLogoPath = await storage.get('loginLogoPath');
    if (savedLoginLogoPath != null) {
      loginLogoPath.value = savedLoginLogoPath.toString();
    }

    var savedPdvNumero = await storage.get('pdvNumero');
    if (savedPdvNumero != null) {
      pdvNumero.value = int.tryParse(savedPdvNumero.toString()) ?? 1;
    }
  }

  Future<void> saveConfig(
    String? url,
    bool useTablesValue,
    int tableCountValue,
    String pdvBackgroundHexValue,
    String primaryColorHexValue,
    String secondaryColorHexValue,
    String pdvLogoPathValue,
    String loginLogoPathValue, {
    String pdvTitleValue = 'PDV Portal',
    int pdvNumeroValue = 1,
    String? cdApiBaseUrlValue,
    int? cdFilialCodigoValue,
  }) async {
    final cleanUrl = (url ?? '').trim();
    baseURL.value = cleanUrl.isEmpty ? kDefaultBaseUrl : cleanUrl;
    useTables.value = useTablesValue;
    tableCount.value = tableCountValue;
    pdvTitle.value = pdvTitleValue.trim().isEmpty ? 'PDV Portal' : pdvTitleValue.trim();
    pdvBackgroundHex.value = pdvBackgroundHexValue.trim().isEmpty
        ? 'C62828'
        : pdvBackgroundHexValue.trim();
    primaryColorHex.value = primaryColorHexValue.trim().isEmpty
        ? 'C62828'
        : primaryColorHexValue.trim();
    secondaryColorHex.value = secondaryColorHexValue.trim().isEmpty
        ? 'C62828'
        : secondaryColorHexValue.trim();
    pdvLogoPath.value = pdvLogoPathValue.trim();
    loginLogoPath.value = loginLogoPathValue.trim();
    pdvNumero.value = pdvNumeroValue > 0 ? pdvNumeroValue : 1;

    // Salva no armazenamento local
    await Future.wait([
      storage.put('urlBase', baseURL.value),
      storage.put('useTables', useTablesValue),
      storage.put('tableCount', tableCountValue),
      storage.put('pdvTitle', pdvTitle.value),
      storage.put('pdvBackgroundHex', pdvBackgroundHex.value),
      storage.put('primaryColorHex', primaryColorHex.value),
      storage.put('secondaryColorHex', secondaryColorHex.value),
      storage.put('pdvLogoPath', pdvLogoPath.value),
      storage.put('loginLogoPath', loginLogoPath.value),
      storage.put('pdvNumero', pdvNumero.value),
      // Limpa chaves obsoletas do CD se existirem
      storage.delete('cdApiBaseUrl'),
      storage.delete('cdFilialCodigo'),
    ]);
  }
}
