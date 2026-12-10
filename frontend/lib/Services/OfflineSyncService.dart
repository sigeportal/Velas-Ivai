import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdv_portal/Utils/dio_client.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/Services/ClienteService.dart';
import 'package:pdv_portal/Services/VendaService.dart';

/// Serviço responsável pelo gerenciamento de dados offline e sincronização
/// para o PDV Móvel / PWA (Inspirado no modelo Ganço Vendas Mobile).
class OfflineSyncService {
  static final OfflineSyncService _instance = OfflineSyncService._internal();
  factory OfflineSyncService() => _instance;
  OfflineSyncService._internal();

  static const String _keyProdutos = 'offline_produtos_cache';
  static const String _keyClientes = 'offline_clientes_cache';
  static const String _keyPedidos = 'offline_pedidos_locais';
  static const String _keyUltimaSync = 'offline_ultima_sincronizacao';

  final ValueNotifier<bool> isOnline = ValueNotifier<bool>(true);
  final ValueNotifier<bool> isSyncing = ValueNotifier<bool>(false);
  final ValueNotifier<DateTime?> ultimaSync = ValueNotifier<DateTime?>(null);

  Timer? _connectivityTimer;

  Future<void> inicializar() async {
    final prefs = await SharedPreferences.getInstance();
    final syncStr = prefs.getString(_keyUltimaSync);
    if (syncStr != null && syncStr.isNotEmpty) {
      ultimaSync.value = DateTime.tryParse(syncStr);
    }

    // Monitora a conectividade a cada 15 segundos
    _checarConectividade();
    _connectivityTimer?.cancel();
    _connectivityTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _checarConectividade();
    });
  }

  void dispose() {
    _connectivityTimer?.cancel();
  }

  Future<bool> _checarConectividade() async {
    try {
      final dio = await DioClient.createDio(
        connectTimeout: const Duration(seconds: 4),
        receiveTimeout: const Duration(seconds: 4),
      );
      final res = await dio.get('/v1/usuarios');
      final online = res.statusCode != null && res.statusCode! < 500;
      if (isOnline.value != online) {
        isOnline.value = online;
        // Se voltou a ficar online e tem pedidos pendentes, dispara sincronização inteligente
        if (online) {
          sincronizarPedidosPendentes();
        }
      }
      return online;
    } catch (_) {
      isOnline.value = false;
      return false;
    }
  }

  // ==========================================
  // CACHE LOCAL DE PRODUTOS
  // ==========================================

  Future<List<Map<String, dynamic>>> obterProdutosLocais() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_keyProdutos);
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        return List<Map<String, dynamic>>.from(decoded);
      }
    } catch (e) {
      debugPrint('Erro ao ler produtos locais: $e');
    }
    return [];
  }

  Future<void> salvarProdutosLocais(List<Map<String, dynamic>> produtos) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyProdutos, jsonEncode(produtos));
  }

  // ==========================================
  // CACHE LOCAL DE CLIENTES
  // ==========================================

  Future<List<Map<String, dynamic>>> obterClientesLocais() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_keyClientes);
    if (jsonStr == null || jsonStr.isEmpty) {
      // Consumidor padrão garantido se o cache estiver vazio
      return [
        {
          'codigo': 1,
          'nome': 'CONSUMIDOR',
          'fantasia': 'CONSUMIDOR FINAL',
          'cnpj_cpf': '',
          'cidade': '',
          'situacao': 'Ativo'
        }
      ];
    }
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        return List<Map<String, dynamic>>.from(decoded);
      }
    } catch (e) {
      debugPrint('Erro ao ler clientes locais: $e');
    }
    return [];
  }

  Future<void> salvarClientesLocais(List<Map<String, dynamic>> clientes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyClientes, jsonEncode(clientes));
  }

  // ==========================================
  // PEDIDOS LOCAIS (ORÇAMENTOS / PRÉ-VENDAS)
  // ==========================================

  Future<List<Map<String, dynamic>>> obterPedidosLocais() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_keyPedidos);
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        return List<Map<String, dynamic>>.from(decoded);
      }
    } catch (e) {
      debugPrint('Erro ao ler pedidos locais: $e');
    }
    return [];
  }

  Future<void> salvarPedidoLocal(Map<String, dynamic> pedido) async {
    final pedidos = await obterPedidosLocais();
    final idLocal = pedido['id_local'] ?? DateTime.now().millisecondsSinceEpoch.toString();
    pedido['id_local'] = idLocal;

    final index = pedidos.indexWhere((p) => p['id_local'] == idLocal);
    if (index >= 0) {
      pedidos[index] = pedido;
    } else {
      pedidos.insert(0, pedido);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPedidos, jsonEncode(pedidos));

    // Se estiver online, tenta sincronizar imediatamente no backend
    if (isOnline.value) {
      sincronizarPedidoIndividual(pedido);
    }
  }

  Future<void> excluirPedidoLocal(String idLocal) async {
    final pedidos = await obterPedidosLocais();
    final pedido = pedidos.firstWhere(
      (p) => p['id_local'] == idLocal,
      orElse: () => <String, dynamic>{},
    );

    pedidos.removeWhere((p) => p['id_local'] == idLocal);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPedidos, jsonEncode(pedidos));

    // Se já havia sido sincronizado no servidor (possuía código de venda), tenta remover lá também
    final codigoRemoto = int.tryParse((pedido['id_banco'] ?? pedido['codigo'] ?? 0).toString()) ?? 0;
    if (codigoRemoto > 0 && isOnline.value) {
      try {
        await VendaService().excluirVendaSalva(codigoRemoto);
      } catch (e) {
        debugPrint('Erro ao excluir venda remota #$codigoRemoto: $e');
      }
    }
  }

  // ==========================================
  // FORMAS DE PAGAMENTO
  // ==========================================

  List<String> obterFormasPagamentoPadrao() {
    return [
      'Dinheiro',
      'PIX',
      'Boletos',
      'Cartao',
      'Credito De Devolucao',
      'Promissoria',
      'Bonificacao',
      'Cheque',
    ];
  }

  // ==========================================
  // MOTOR DE SINCRONIZAÇÃO COMPLETA
  // ==========================================

  Future<bool> sincronizarTudo({bool forcarDownload = false}) async {
    if (isSyncing.value) return false;
    isSyncing.value = true;
    try {
      final online = await _checarConectividade();
      if (!online) {
        isSyncing.value = false;
        return false;
      }

      // 1. Sincroniza Pedidos Pendentes locais para o Servidor
      await sincronizarPedidosPendentes();

      // 2. Faz download de orçamentos e pré-vendas salvas no servidor
      try {
        final vendasRemotas = await VendaService().listarVendasSalvas(fun: null);
        final pedidosLocais = await obterPedidosLocais();

        for (var remota in vendasRemotas) {
          final codRemoto = int.tryParse((remota['codigo'] ?? 0).toString()) ?? 0;
          if (codRemoto <= 0) continue;

          final idxLocal = pedidosLocais.indexWhere(
            (p) => (p['id_banco'] ?? p['codigo']) == codRemoto,
          );

          List<dynamic> itensRemotos = remota['itens'] as List? ?? [];
          if (itensRemotos.isEmpty) {
            try {
              final detalhe = await VendaService().buscarVendaSalva(codRemoto);
              itensRemotos = detalhe['itens'] as List? ?? [];
            } catch (_) {}
          }

          final localExistente = idxLocal >= 0 ? pedidosLocais[idxLocal] : null;
          final obsRemota = (remota['observacao'] ?? '').toString().trim();
          final prazoRemoto = (remota['prazo_entrega'] ?? '').toString().trim();
          final formaRemota = (remota['forma_pagamento'] ?? '').toString().trim();
          final tipoRemoto = (remota['tipo'] ?? '').toString().trim().toUpperCase();

          final tipoFinal = tipoRemoto.isNotEmpty
              ? tipoRemoto
              : ((localExistente?['tipo'] ?? 'PEDIDO').toString());
          final obsFinal = obsRemota.isNotEmpty
              ? obsRemota
              : ((localExistente?['observacao'] ?? '').toString());
          final prazoFinal = prazoRemoto.isNotEmpty
              ? prazoRemoto
              : ((localExistente?['prazo_entrega'] ?? '').toString());
          final formaFinal = formaRemota.isNotEmpty
              ? formaRemota
              : ((localExistente?['forma_pagamento'] ?? 'Boletos').toString());

          final pedidoMap = {
            'id_local': localExistente != null ? localExistente['id_local'] : 'remoto_$codRemoto',
            'id_banco': codRemoto,
            'codigo': codRemoto,
            'cliente_nome': remota['cliente'] ?? 'CONSUMIDOR',
            'cliente_codigo': remota['cli'] ?? 1,
            'data': remota['data'] ?? '',
            'hora': remota['hora'] ?? '',
            'total': double.tryParse((remota['valor'] ?? 0).toString()) ?? 0.0,
            'forma_pagamento': formaFinal,
            'observacao': obsFinal,
            'prazo_entrega': prazoFinal,
            'tipo': tipoFinal,
            'status': tipoFinal == 'ORCAMENTO' ? 'ORCAMENTO' : (localExistente?['status'] ?? 'ABERTO'),
            'faturado': localExistente?['faturado'] ?? false,
            'sincronizado': true,
            'itens': itensRemotos,
          };

          if (idxLocal >= 0) {
            pedidosLocais[idxLocal] = pedidoMap;
          } else {
            pedidosLocais.add(pedidoMap);
          }
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_keyPedidos, jsonEncode(pedidosLocais));
      } catch (e) {
        debugPrint('Erro ao baixar pedidos remotos: $e');
      }

      // 3. Atualiza Catálogo de Produtos
      try {
        final produtos = await ProdutosService().fetchProdutos(limit: 1000);
        final listMap = produtos.map((p) => {
          'codigo': p.codigo,
          'nome': p.nome,
          'codbarra': p.codbarra,
          'valor': p.valor,
          'valorc': p.valorc,
          'valor_dinheiro': p.valor_dinheiro > 0 ? p.valor_dinheiro : p.valor,
          'valorv_prazo': p.valorv_prazo > 0 ? p.valorv_prazo : p.valor,
          'embalagem': p.embalagem,
          'categoria': p.categoria,
          'grupo': p.grupo,
          'quantidade': p.quantidade,
          'estado': p.estado,
          'referencia': p.referencia,
        }).toList();

        if (listMap.isNotEmpty) {
          await salvarProdutosLocais(listMap);
        }
      } catch (e) {
        debugPrint('Erro ao atualizar catálogo de produtos offline: $e');
      }

      // 4. Atualiza Catálogo de Clientes
      try {
        final clientes = await ClienteService.obterClientes(limit: 1000);
        final listClientes = clientes.map((c) => {
          'codigo': c.codigo,
          'nome': c.nome,
          'fantasia': c.razao_social.isNotEmpty ? c.razao_social : c.nome,
          'cnpj_cpf': c.cnpj_cpf,
          'telefone': c.fone,
          'celular': c.celular,
          'cidade': c.cidade,
          'situacao': c.situacao.isNotEmpty ? c.situacao : 'Ativo',
        }).toList();

        if (listClientes.isNotEmpty) {
          await salvarClientesLocais(listClientes);
        }
      } catch (e) {
        debugPrint('Erro ao atualizar clientes offline: $e');
      }

      // 5. Registra carimbo de data/hora
      final agora = DateTime.now();
      ultimaSync.value = agora;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyUltimaSync, agora.toIso8601String());

      return true;
    } catch (e) {
      debugPrint('Erro geral na sincronização: $e');
      return false;
    } finally {
      isSyncing.value = false;
    }
  }

  /// Sincroniza apenas os pedidos locais que estão com flag `sincronizado: false`
  Future<void> sincronizarPedidosPendentes() async {
    final pedidos = await obterPedidosLocais();
    bool houveAlteracao = false;

    for (var pedido in pedidos) {
      final sincronizado = pedido['sincronizado'] == true;
      if (!sincronizado) {
        final sucesso = await _enviarPedidoParaBackend(pedido);
        if (sucesso) {
          pedido['sincronizado'] = true;
          houveAlteracao = true;
        }
      }
    }

    if (houveAlteracao) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyPedidos, jsonEncode(pedidos));
    }
  }

  Future<bool> sincronizarPedidoIndividual(Map<String, dynamic> pedido) async {
    final sucesso = await _enviarPedidoParaBackend(pedido);
    if (sucesso) {
      pedido['sincronizado'] = true;
      final pedidos = await obterPedidosLocais();
      final idx = pedidos.indexWhere((p) => p['id_local'] == pedido['id_local']);
      if (idx >= 0) {
        pedidos[idx] = pedido;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_keyPedidos, jsonEncode(pedidos));
      }
    }
    return sucesso;
  }

  Future<bool> _enviarPedidoParaBackend(Map<String, dynamic> pedido) async {
    try {
      final service = VendaService();
      final payload = {
        'codigo': pedido['id_banco'] ?? pedido['codigo'] ?? 0,
        'cli': pedido['cliente_codigo'] ?? 1,
        'cliente': pedido['cliente_nome'] ?? 'CONSUMIDOR',
        'fun': pedido['vendedor_codigo'] ?? 1,
        'valor': pedido['total'] ?? 0.0,
        'forma_pagamento': pedido['forma_pagamento'] ?? 'Boletos',
        'prazo_entrega': pedido['prazo_entrega'] ?? '',
        'observacao': pedido['observacao'] ?? '',
        'tipo': pedido['tipo'] ?? 'PEDIDO',
        'itens': (pedido['itens'] as List? ?? []).map((it) {
          return {
            'produto': it['produto'] ?? it['codigo'] ?? 0,
            'nome': it['nome'] ?? '',
            'embalagem': it['embalagem'] ?? 'UN',
            'quantidade': it['quantidade'] ?? 1.0,
            'valor': it['valor'] ?? 0.0,
            'desconto': it['desconto'] ?? 0.0,
          };
        }).toList(),
      };

      final resposta = await service.salvarVendaPendente(payload);
      final int codigoRetornado = (resposta['codigo'] is num)
          ? (resposta['codigo'] as num).toInt()
          : int.tryParse('${resposta['codigo']}') ?? 0;

      if (codigoRetornado > 0) {
        pedido['id_banco'] = codigoRetornado;
        pedido['codigo'] = codigoRetornado;
        if (pedido['tipo'] == 'ORCAMENTO') {
          pedido['status'] = 'ORCAMENTO';
        } else if (pedido['faturado'] != true) {
          pedido['status'] = 'ABERTO';
        }
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Falha ao enviar pedido #${pedido['id_local']} para o servidor: $e');
      return false;
    }
  }
}
