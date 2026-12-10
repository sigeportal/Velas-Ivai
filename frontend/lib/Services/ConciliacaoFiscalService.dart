import 'package:dio/dio.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

class ComparativoEstoqueItem {
  final int codigo;
  final String nome;
  final double estoqueFisico;
  final double estoqueContabil;
  final double diferenca;
  final String gerar; // 'S' / 'N'

  ComparativoEstoqueItem({
    required this.codigo,
    required this.nome,
    required this.estoqueFisico,
    required this.estoqueContabil,
    required this.diferenca,
    required this.gerar,
  });

  factory ComparativoEstoqueItem.fromJson(Map<String, dynamic> json) {
    dynamic getValue(String k1, String k2) => json[k1] ?? json[k2];
    double toDbl(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString().replaceAll(',', '.')) ?? 0.0;
    }

    int toInt(dynamic val) {
      if (val == null) return 0;
      if (val is int) return val;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString()) ?? 0;
    }

    return ComparativoEstoqueItem(
      codigo: toInt(getValue('codigo', 'Codigo')),
      nome: (getValue('nome', 'Nome') ?? '').toString(),
      estoqueFisico:
          toDbl(getValue('estoqueFisico', 'quantidade') ?? json['fisico']),
      estoqueContabil: toDbl(getValue('estoqueContabil', 'contabil')),
      diferenca: toDbl(getValue('diferenca', 'Diferenca')),
      gerar: (getValue('gerar', 'proFiscalGerar') ?? 'S').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'codigo': codigo,
      'nome': nome,
      'estoqueFisico': estoqueFisico,
      'estoqueContabil': estoqueContabil,
      'diferenca': diferenca,
      'gerar': gerar,
    };
  }
}

class ComparativoEstoqueGroup {
  final int codigoFiscal;
  final String descFiscal;
  final double estoqueFisicoTotal;
  final double estoqueContabil;
  final double diferencaTotal;
  final List<ComparativoEstoqueItem> itens;

  ComparativoEstoqueGroup({
    required this.codigoFiscal,
    required this.descFiscal,
    required this.estoqueFisicoTotal,
    required this.estoqueContabil,
    required this.diferencaTotal,
    required this.itens,
  });

  factory ComparativoEstoqueGroup.fromJson(Map<String, dynamic> json) {
    dynamic getValue(String k1, String k2) => json[k1] ?? json[k2];
    double toDbl(dynamic val) {
      if (val == null) return 0.0;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString().replaceAll(',', '.')) ?? 0.0;
    }

    int toInt(dynamic val) {
      if (val == null) return 0;
      if (val is int) return val;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString()) ?? 0;
    }

    List<ComparativoEstoqueItem> parsedItens = [];
    final rawItens = getValue('itens', 'Itens');
    if (rawItens is List) {
      parsedItens = rawItens
          .map((i) =>
              ComparativoEstoqueItem.fromJson(i as Map<String, dynamic>))
          .toList();
    }

    return ComparativoEstoqueGroup(
      codigoFiscal:
          toInt(getValue('codigoFiscal', 'codigo_fiscal') ?? json['codigo']),
      descFiscal: (getValue('descFiscal', 'desc_fiscal') ??
              getValue('nome', 'Nome') ??
              '')
          .toString(),
      estoqueFisicoTotal:
          toDbl(getValue('estoqueFisicoTotal', 'fisicoTotal') ?? json['fisico']),
      estoqueContabil: toDbl(
          getValue('estoqueContabil', 'contabilTotal') ?? json['contabil']),
      diferencaTotal:
          toDbl(getValue('diferencaTotal', 'diferencaTotal') ?? json['diferenca']),
      itens: parsedItens,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'codigoFiscal': codigoFiscal,
      'descFiscal': descFiscal,
      'estoqueFisicoTotal': estoqueFisicoTotal,
      'estoqueContabil': estoqueContabil,
      'diferencaTotal': diferencaTotal,
      'itens': itens.map((i) => i.toJson()).toList(),
    };
  }
}

class ComparativoPaginado {
  final int pagina;
  final int limite;
  final int totalRegistros;
  final int totalPaginas;
  final List<ComparativoEstoqueGroup> dados;

  ComparativoPaginado({
    required this.pagina,
    required this.limite,
    required this.totalRegistros,
    required this.totalPaginas,
    required this.dados,
  });
}

class ConciliacaoFiscalService {
  Future<Dio> _buildDio() async {
    return await DioClient.createDio(
      connectTimeout: const Duration(milliseconds: 10000),
      receiveTimeout: const Duration(milliseconds: 10000),
    );
  }

  dynamic _extractData(dynamic responseData) {
    if (responseData is Map<String, dynamic>) {
      return responseData['data'] ??
          responseData['items'] ??
          responseData['result'] ??
          responseData;
    }
    return responseData;
  }

  /// GET /v1/conciliacao/comparativo com suporte a paginação e filtro
  Future<ComparativoPaginado> fetchComparativoEstoque({
    int page = 1,
    int limit = 50,
    String? filtro,
  }) async {
    try {
      final dio = await _buildDio();
      final response = await dio.get(
        '/v1/conciliacao/comparativo',
        queryParameters: {
          'page': page,
          'limit': limit,
          if (filtro != null && filtro.trim().isNotEmpty) 'filtro': filtro.trim(),
        },
      );

      final data = response.data;
      if (data is Map<String, dynamic>) {
        final rawDados = data['dados'] ?? data['items'] ?? data['data'];
        List<ComparativoEstoqueGroup> lista = [];
        if (rawDados is List) {
          lista = rawDados
              .map((e) =>
                  ComparativoEstoqueGroup.fromJson(e as Map<String, dynamic>))
              .toList();
        }
        return ComparativoPaginado(
          pagina: (data['pagina'] is num)
              ? (data['pagina'] as num).toInt()
              : int.tryParse(data['pagina']?.toString() ?? '') ?? page,
          limite: (data['limite'] is num)
              ? (data['limite'] as num).toInt()
              : int.tryParse(data['limite']?.toString() ?? '') ?? limit,
          totalRegistros: (data['totalRegistros'] is num)
              ? (data['totalRegistros'] as num).toInt()
              : int.tryParse(data['totalRegistros']?.toString() ?? '') ?? lista.length,
          totalPaginas: (data['totalPaginas'] is num)
              ? (data['totalPaginas'] as num).toInt()
              : int.tryParse(data['totalPaginas']?.toString() ?? '') ?? 1,
          dados: lista,
        );
      } else if (data is List) {
        final lista = data
            .map((e) =>
                ComparativoEstoqueGroup.fromJson(e as Map<String, dynamic>))
            .toList();
        return ComparativoPaginado(
          pagina: page,
          limite: limit,
          totalRegistros: lista.length,
          totalPaginas: 1,
          dados: lista,
        );
      }
    } catch (_) {
      // Fallback local se a API falhar ou estiver offline
    }

    final localList = await _calcularComparativoLocal(filtro: filtro);
    final total = localList.length;
    final totalPag = (total / limit).ceil().clamp(1, 999999);
    final start = (page - 1) * limit;
    final end = (start + limit).clamp(0, total);
    final paged = (start < total) ? localList.sublist(start, end) : <ComparativoEstoqueGroup>[];

    return ComparativoPaginado(
      pagina: page,
      limite: limit,
      totalRegistros: total,
      totalPaginas: totalPag,
      dados: paged,
    );
  }

  Future<List<ComparativoEstoqueGroup>> _calcularComparativoLocal({String? filtro}) async {
    try {
      final produtosService = ProdutosService();
      final produtos = await produtosService.fetchProdutos(limit: 10000);

      final Map<int, List<Produtos>> agrupados = {};
      final Map<int, Produtos> produtosPorCodigo = {
        for (var p in produtos) p.codigo: p
      };

      for (var p in produtos) {
        final codFiscal = (p.proCodFiscal != null && p.proCodFiscal! > 0)
            ? p.proCodFiscal!
            : p.codigo;
        agrupados.putIfAbsent(codFiscal, () => []).add(p);
      }

      final List<ComparativoEstoqueGroup> resultado = [];

      agrupados.forEach((codFiscal, listaSkus) {
        final masterProd = produtosPorCodigo[codFiscal];
        String descFiscal = masterProd?.descFiscal ?? masterProd?.nome ?? '';
        if (descFiscal.isEmpty && listaSkus.isNotEmpty) {
          descFiscal = listaSkus.first.descFiscal ?? listaSkus.first.nome;
        }

        double fisicoTotal = 0.0;
        for (var sku in listaSkus) {
          fisicoTotal += sku.quantidade;
        }

        double contabil =
            masterProd != null ? masterProd.quantidade : fisicoTotal;
        double diferencaTotal = contabil - fisicoTotal;

        final List<ComparativoEstoqueItem> itemsGroup = listaSkus.map((sku) {
          double skuContabil =
              (sku.codigo == codFiscal) ? sku.quantidade : 0.0;
          double diff = skuContabil - sku.quantidade;
          return ComparativoEstoqueItem(
            codigo: sku.codigo,
            nome: sku.nome,
            estoqueFisico: sku.quantidade,
            estoqueContabil: skuContabil,
            diferenca: diff,
            gerar: sku.proFiscalGerar ?? 'S',
          );
        }).toList();

        resultado.add(ComparativoEstoqueGroup(
          codigoFiscal: codFiscal,
          descFiscal: descFiscal,
          estoqueFisicoTotal: fisicoTotal,
          estoqueContabil: contabil,
          diferencaTotal: diferencaTotal,
          itens: itemsGroup,
        ));
      });

      resultado.sort((a, b) => a.codigoFiscal.compareTo(b.codigoFiscal));
      return resultado;
    } catch (e) {
      return [];
    }
  }

  /// POST /v1/conciliacao/vincular
  Future<bool> vincularCodigoFiscal(
      int codigoProduto, int codigoFiscal) async {
    try {
      final dio = await _buildDio();
      final response = await dio.post('/v1/conciliacao/vincular', data: {
        'codigoProduto': codigoProduto,
        'codigoFiscal': codigoFiscal,
        'proCodFiscal': codigoFiscal,
        'codigo': codigoProduto,
      });

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      // Tenta fallback via atualização direta de produto se offline
      try {
        final prodService = ProdutosService();
        final prod = await prodService.fetchProduto(codigoProduto);
        final master = await prodService.fetchProduto(codigoFiscal);
        final updated = prod.copyWith(
          proCodFiscal: codigoFiscal,
          descFiscal: master.descFiscal ?? master.nome,
        );
        return await prodService.atualizarProduto(updated.toJson());
      } catch (_) {
        return false;
      }
    }
  }

  /// POST /v1/conciliacao/mapear-dav
  Future<List<Map<String, dynamic>>> mapearItensFiscais(
      List<Map<String, dynamic>> itensOperacionais) async {
    try {
      final dio = await _buildDio();
      final response = await dio.post('/v1/conciliacao/mapear-dav', data: {
        'itens': itensOperacionais,
      });

      final payload = _extractData(response.data);
      if (payload is List) {
        return List<Map<String, dynamic>>.from(payload);
      } else if (payload is Map &&
          payload.containsKey('itens') &&
          payload['itens'] is List) {
        return List<Map<String, dynamic>>.from(payload['itens']);
      }
    } catch (_) {
      // Fallback local se a API falhar ou estiver offline
    }

    return _mapearItensFiscaisLocal(itensOperacionais);
  }

  Future<List<Map<String, dynamic>>> _mapearItensFiscaisLocal(
      List<Map<String, dynamic>> itensOperacionais) async {
    final List<Map<String, dynamic>> resultado = [];
    final produtosService = ProdutosService();

    for (var item in itensOperacionais) {
      final Map<String, dynamic> itemClonado = Map<String, dynamic>.from(item);
      final rawCod = item['codigo'] ??
          item['pro_codigo'] ??
          item['produto'] ??
          item['codigoProduto'];
      final codInt = int.tryParse(rawCod?.toString() ?? '');

      if (codInt != null && codInt > 0) {
        try {
          final prod = await produtosService.fetchProduto(codInt);
          if (prod.proCodFiscal != null && prod.proCodFiscal! > 0) {
            itemClonado['codigo'] = prod.proCodFiscal.toString();
            itemClonado['codigo_original'] = prod.codigo.toString();
            if (prod.descFiscal != null && prod.descFiscal!.isNotEmpty) {
              itemClonado['descricao'] = prod.descFiscal;
            }
          }
        } catch (_) {}
      }
      resultado.add(itemClonado);
    }
    return resultado;
  }
}
