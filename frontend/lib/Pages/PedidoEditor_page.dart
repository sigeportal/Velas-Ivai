import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Controller/usuario_controller.dart';
import 'package:pdv_portal/Services/OfflineSyncService.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/Components/ItemDescontoDialog.dart';
import 'package:pdv_portal/Pages/ReimpressaoCupom_page.dart';
import 'package:pdv_portal/Models/itens_model.dart';
import 'package:pdv_portal/Pages/Payment_mode_page.dart';
import 'package:pdv_portal/Models/cliente_model.dart';
import 'package:pdv_portal/Services/VendaService.dart';
import 'package:pdv_portal/Utils/search_utils.dart';

class PedidoEditorPage extends StatefulWidget {
  final Map<String, dynamic>? pedidoEdicao;

  const PedidoEditorPage({Key? key, this.pedidoEdicao}) : super(key: key);

  @override
  State<PedidoEditorPage> createState() => _PedidoEditorPageState();
}

class _PedidoEditorPageState extends State<PedidoEditorPage> {
  final NumberFormat _money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$ ');
  final _syncService = OfflineSyncService();

  late final TextEditingController _prazoEntregaController;
  late final TextEditingController _observacaoController;
  late final TextEditingController _buscaItemController;

  Map<String, dynamic> _clienteSelecionado = {
    'codigo': 1,
    'nome': 'CONSUMIDOR',
    'fantasia': 'CONSUMIDOR FINAL',
    'cnpj_cpf': '',
  };

  DateTime _dataPedido = DateTime.now();
  TimeOfDay _horaPedido = TimeOfDay.now();
  String _formaPagamento = 'Boletos';

  List<Map<String, dynamic>> _itens = [];
  List<Map<String, dynamic>> _catalogoProdutos = [];
  List<Map<String, dynamic>> _produtosFiltrados = [];
  bool _isBuscandoProdutos = false;
  bool _isSaving = false;

  Color _getPrimaryColor() => Constants.primaryColor;

  @override
  void initState() {
    super.initState();
    _prazoEntregaController = TextEditingController();
    _observacaoController = TextEditingController();
    _buscaItemController = TextEditingController();

    _carregarDados();
  }

  @override
  void dispose() {
    _prazoEntregaController.dispose();
    _observacaoController.dispose();
    _buscaItemController.dispose();
    super.dispose();
  }

  Future<void> _carregarDados() async {
    _catalogoProdutos = await _syncService.obterProdutosLocais();

    // Se estiver editando um pedido existente
    if (widget.pedidoEdicao != null) {
      final p = Map<String, dynamic>.from(widget.pedidoEdicao!);
      _clienteSelecionado = {
        'codigo': p['cliente_codigo'] ?? p['cli'] ?? 1,
        'nome': p['cliente_nome'] ?? p['cliente'] ?? 'CONSUMIDOR',
        'fantasia': p['cliente_fantasia'] ?? p['cliente_nome'] ?? p['cliente'] ?? 'CONSUMIDOR FINAL',
        'cnpj_cpf': p['cliente_cpf'] ?? '',
      };
      _formaPagamento = p['forma_pagamento'] ?? 'Boletos';
      _prazoEntregaController.text = p['prazo_entrega'] ?? '';
      _observacaoController.text = p['observacao'] ?? '';

      var rawItens = p['itens'] as List? ?? [];
      final codRemoto = int.tryParse((p['id_banco'] ?? p['codigo'] ?? 0).toString()) ?? 0;

      // Se a listagem não trouxe os itens ou o cache estava vazio, busca do backend
      if (rawItens.isEmpty && codRemoto > 0 && _syncService.isOnline.value) {
        try {
          final detalhe = await VendaService().buscarVendaSalva(codRemoto);
          if (detalhe.containsKey('itens') && (detalhe['itens'] as List).isNotEmpty) {
            rawItens = detalhe['itens'] as List;
            p['itens'] = rawItens;
          }
          if (_observacaoController.text.trim().isEmpty &&
              (detalhe['observacao'] ?? '').toString().trim().isNotEmpty) {
            _observacaoController.text = detalhe['observacao'].toString();
            p['observacao'] = _observacaoController.text;
          }
          if (_prazoEntregaController.text.trim().isEmpty &&
              (detalhe['prazo_entrega'] ?? '').toString().trim().isNotEmpty) {
            _prazoEntregaController.text = detalhe['prazo_entrega'].toString();
            p['prazo_entrega'] = _prazoEntregaController.text;
          }
          if ((detalhe['forma_pagamento'] ?? '').toString().trim().isNotEmpty &&
              (p['forma_pagamento'] ?? '').toString().trim().isEmpty) {
            _formaPagamento = detalhe['forma_pagamento'].toString();
            p['forma_pagamento'] = _formaPagamento;
          }
          _syncService.salvarPedidoLocal(p);
        } catch (e) {
          debugPrint('Erro ao carregar itens da venda remota: $e');
        }
      }

      _itens = rawItens.map((it) {
        final qtd = double.tryParse((it['quantidade'] ?? 1.0).toString()) ?? 1.0;
        final val = double.tryParse((it['valor'] ?? 0.0).toString()) ?? 0.0;
        final desc = double.tryParse((it['desconto'] ?? 0.0).toString()) ?? 0.0;
        return {
          'produto': it['produto'] ?? it['codigo'] ?? 0,
          'codigo': it['produto'] ?? it['codigo'] ?? 0,
          'nome': it['nome'] ?? '',
          'embalagem': it['embalagem'] ?? 'UN',
          'quantidade': qtd,
          'valor': val,
          'desconto': desc,
          'total': (qtd * val) - desc,
        };
      }).toList();
    }

    setState(() {});
  }

  double get _totalGeral {
    double sum = 0.0;
    for (var it in _itens) {
      final qtd = (it['quantidade'] as num?)?.toDouble() ?? 1.0;
      final val = (it['valor'] as num?)?.toDouble() ?? 0.0;
      final desc = (it['desconto'] as num?)?.toDouble() ?? 0.0;
      sum += (qtd * val) - desc;
    }
    return sum < 0 ? 0.0 : sum;
  }

  bool get _isFaturado {
    final p = widget.pedidoEdicao;
    if (p == null) return false;
    final status = (p['status'] ?? '').toString().toUpperCase();
    return p['faturado'] == true ||
        status == 'FATURADO' ||
        status == 'FATURADA' ||
        status == 'FECHADO' ||
        status == 'FECHADA' ||
        p['ven_status'] == 'F';
  }

  // ==========================================
  // SELETOR DE CLIENTES (MODAL ÁGIL)
  // ==========================================
  Future<void> _abrirProcurarCliente() async {
    final clientes = await _syncService.obterClientesLocais();
    String filtro = '';

    if (!mounted) return;
    final selecionado = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final lista = clientes.where((c) {
              final nome = (c['nome'] ?? '').toString().toLowerCase();
              final fantasia = (c['fantasia'] ?? '').toString().toLowerCase();
              final doc = (c['cnpj_cpf'] ?? '').toString();
              final q = filtro.toLowerCase();
              return nome.contains(q) || fantasia.contains(q) || doc.contains(q);
            }).toList();

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Selecionar Cliente', style: TextStyle(fontWeight: FontWeight.bold)),
              content: SizedBox(
                width: 500,
                height: 400,
                child: Column(
                  children: [
                    TextField(
                      autofocus: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Buscar por nome, fantasia ou CPF/CNPJ...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        isDense: true,
                      ),
                      onChanged: (v) => setDialogState(() => filtro = v),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: lista.isEmpty
                          ? const Center(child: Text('Nenhum cliente encontrado.'))
                          : ListView.separated(
                              itemCount: lista.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final cli = lista[index];
                                final nome = cli['nome'] ?? '';
                                final fantasia = cli['fantasia'] ?? '';
                                final doc = cli['cnpj_cpf'] ?? '';

                                return ListTile(
                                  dense: true,
                                  title: Text(
                                    nome,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  subtitle: Text(
                                    '$fantasia ${doc.isNotEmpty ? " • $doc" : ""}',
                                    style: TextStyle(color: Colors.grey.shade600),
                                  ),
                                  onTap: () => Navigator.pop(ctx, cli),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, null),
                  child: const Text('Cancelar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (selecionado != null) {
      setState(() {
        _clienteSelecionado = selecionado;
      });
    }
  }

  // ==========================================
  // SELETOR DE FORMA DE PAGAMENTO (BOTTOM SHEET)
  // ==========================================
  void _abrirSeletorFormaPagamento() {
    final formas = _syncService.obterFormasPagamentoPadrao();

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Forma de pagamento',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: formas.length,
                  itemBuilder: (context, index) {
                    final f = formas[index];
                    final selecionado = f == _formaPagamento;

                    return RadioListTile<String>(
                      title: Text(
                        f,
                        style: TextStyle(
                          fontWeight: selecionado ? FontWeight.bold : FontWeight.normal,
                          fontSize: 16,
                        ),
                      ),
                      value: f,
                      groupValue: _formaPagamento,
                      activeColor: const Color(0xFF00796B),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _formaPagamento = val);
                          Navigator.pop(ctx);
                        }
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // BUSCAR E ADICIONAR PRODUTOS (COM BUSCA ONLINE/OFFLINE, PAGINAÇÃO E MODAL DE DESCONTO)
  // ==========================================
  Future<void> _abrirCatalogoProdutos() async {
    final filtroInicial = _buscaItemController.text.trim();
    final produtosService = ProdutosService();
    final searchCtrl = TextEditingController(text: filtroInicial);
    final scrollCtrl = ScrollController();
    Timer? debounce;

    const int pageSize = 15;
    List<Map<String, dynamic>> listaAtual = [];
    int currentPage = 1;
    bool isLoading = true;
    bool isLoadingMore = false;
    bool hasMore = true;
    int searchToken = 0;
    CancelToken? activeCancelToken;
    bool initialized = false;

    List<Map<String, dynamic>> filtrarLocal(String q) {
      return _catalogoProdutos.where((p) {
        return matchBuscaMultiTermo(q, [
          (p['nome'] ?? '').toString(),
          (p['codigo'] ?? '').toString(),
          (p['codbarra'] ?? '').toString(),
          (p['referencia'] ?? '').toString(),
          (p['marca'] ?? '').toString(),
          (p['g1_nome'] ?? '').toString(),
        ]);
      }).toList();
    }

    Map<String, dynamic> produtoToMap(dynamic p) {
      return {
        'codigo': p.codigo,
        'nome': p.nome,
        'codbarra': p.codbarra,
        'valor': p.valor,
        'valorc': p.valorc,
        'valor_dinheiro': p.valor_dinheiro > 0 ? p.valor_dinheiro : p.valor,
        'valorv_prazo': p.valorv_prazo > 0 ? p.valorv_prazo : p.valor,
        'embalagem': p.embalagem.isNotEmpty ? p.embalagem : 'UN',
        'categoria': p.categoria,
        'grupo': p.grupo,
        'g1_nome': p.g1_nome,
        'quantidade': p.quantidade,
        'estado': p.estado,
        'referencia': p.referencia,
        'marca': p.marca,
      };
    }

    Future<void> carregarCatalogo(
      StateSetter setDialogState, {
      bool isLoadMore = false,
      required bool Function() isDialogMounted,
    }) async {
      final termo = searchCtrl.text.trim();

      if (!_syncService.isOnline.value) {
        if (!isDialogMounted()) return;
        setDialogState(() {
          listaAtual = filtrarLocal(termo);
          isLoading = false;
          isLoadingMore = false;
          hasMore = false;
        });
        return;
      }

      if (isLoadMore) {
        if (isLoading || isLoadingMore || !hasMore) return;
        setDialogState(() => isLoadingMore = true);
        currentPage++;
      } else {
        searchToken++;
        activeCancelToken?.cancel();
        activeCancelToken = CancelToken();
        currentPage = 1;
        hasMore = true;
        setDialogState(() {
          isLoading = true;
          isLoadingMore = false;
        });
      }

      final token = searchToken;
      final reqCancelToken = activeCancelToken;
      try {
        final prods = await produtosService.fetchProdutos(
          busca: termo.isNotEmpty ? termo : null,
          page: currentPage,
          limit: pageSize,
          cancelToken: reqCancelToken,
        );
        final mapped = prods.map(produtoToMap).toList();
        if (!isDialogMounted() || token != searchToken) return;
        setDialogState(() {
          if (isLoadMore) {
            final existentes = listaAtual.map((e) => e['codigo']).toSet();
            for (final item in mapped) {
              if (!existentes.contains(item['codigo'])) {
                listaAtual.add(item);
              }
            }
          } else {
            listaAtual = mapped;
          }
          hasMore = mapped.length >= pageSize;
          isLoading = false;
          isLoadingMore = false;
        });
      } on DioException catch (e) {
        if (e.type == DioExceptionType.cancel) return;
        if (!isDialogMounted() || token != searchToken) return;
        if (isLoadMore && currentPage > 1) currentPage--;
        setDialogState(() {
          if (!isLoadMore) {
            listaAtual = filtrarLocal(termo);
          }
          hasMore = false;
          isLoading = false;
          isLoadingMore = false;
        });
      } catch (_) {
        if (!isDialogMounted() || token != searchToken) return;
        if (isLoadMore && currentPage > 1) currentPage--;
        setDialogState(() {
          if (!isLoadMore) {
            listaAtual = filtrarLocal(termo);
          }
          hasMore = false;
          isLoading = false;
          isLoadingMore = false;
        });
      }
    }

    final itemSelecionado = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) {
        bool dialogActive = true;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            if (!initialized) {
              initialized = true;
              scrollCtrl.addListener(() {
                if (scrollCtrl.hasClients &&
                    scrollCtrl.position.pixels >=
                        scrollCtrl.position.maxScrollExtent - 200) {
                  carregarCatalogo(
                    setDialogState,
                    isLoadMore: true,
                    isDialogMounted: () => dialogActive && ctx.mounted,
                  );
                }
              });
              WidgetsBinding.instance.addPostFrameCallback((_) {
                carregarCatalogo(
                  setDialogState,
                  isDialogMounted: () => dialogActive && ctx.mounted,
                );
              });
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Catálogo de Produtos', style: TextStyle(fontWeight: FontWeight.bold)),
              content: SizedBox(
                width: 560,
                height: 460,
                child: Column(
                  children: [
                    TextField(
                      controller: searchCtrl,
                      autofocus: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Buscar por palavras-chave, código, barras ou referência...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        isDense: true,
                        suffixIcon: searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  searchCtrl.clear();
                                  debounce?.cancel();
                                  carregarCatalogo(
                                    setDialogState,
                                    isDialogMounted: () => dialogActive && ctx.mounted,
                                  );
                                },
                              )
                            : null,
                      ),
                      onChanged: (_) {
                        setDialogState(() {});
                        debounce?.cancel();
                        debounce = Timer(const Duration(milliseconds: 400), () {
                          carregarCatalogo(
                            setDialogState,
                            isDialogMounted: () => dialogActive && ctx.mounted,
                          );
                        });
                      },
                      onSubmitted: (_) {
                        debounce?.cancel();
                        carregarCatalogo(
                          setDialogState,
                          isDialogMounted: () => dialogActive && ctx.mounted,
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: isLoading
                          ? const Center(child: CircularProgressIndicator())
                          : listaAtual.isEmpty
                              ? const Center(child: Text('Nenhum produto encontrado no catálogo.'))
                              : Scrollbar(
                                  controller: scrollCtrl,
                                  thumbVisibility: true,
                                  child: ListView.separated(
                                    controller: scrollCtrl,
                                    itemCount: listaAtual.length + (hasMore ? 1 : 0),
                                    separatorBuilder: (_, __) => const Divider(height: 1),
                                    itemBuilder: (context, index) {
                                      if (index == listaAtual.length) {
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                          child: Center(
                                            child: isLoadingMore
                                                ? const CircularProgressIndicator()
                                                : TextButton(
                                                    onPressed: () => carregarCatalogo(
                                                      setDialogState,
                                                      isLoadMore: true,
                                                      isDialogMounted: () => dialogActive && ctx.mounted,
                                                    ),
                                                    child: const Text('Carregar mais produtos'),
                                                  ),
                                          ),
                                        );
                                      }

                                      final p = listaAtual[index];
                                      final nome = p['nome'] ?? '';
                                      final cod = p['codigo'] ?? 0;
                                      final embalagem = p['embalagem'] ?? 'UN';
                                      final ref = (p['referencia'] ?? '').toString().trim();
                                      final val = double.tryParse((p['valor'] ?? p['valorv'] ?? 0.0).toString()) ?? 0.0;
                                      final est = double.tryParse((p['quantidade'] ?? 0.0).toString()) ?? 0.0;

                                      return ListTile(
                                        dense: true,
                                        title: Text(
                                          '$nome - ($cod) $embalagem',
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        subtitle: Text(
                                          'Estoque: ${formatarQuantidade(est)} $embalagem${ref.isNotEmpty ? " • Ref: $ref" : ""}',
                                          style: TextStyle(color: est > 0 ? Colors.grey.shade700 : Colors.red),
                                        ),
                                        trailing: Text(
                                          _money.format(val),
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                        ),
                                        onTap: () {
                                          dialogActive = false;
                                          Navigator.pop(ctx, p);
                                        },
                                      );
                                    },
                                  ),
                                ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    dialogActive = false;
                    Navigator.pop(ctx, null);
                  },
                  child: const Text('Fechar'),
                ),
              ],
            );
          },
        );
      },
    );

    debounce?.cancel();
    activeCancelToken?.cancel();
    searchCtrl.dispose();
    scrollCtrl.dispose();

    if (itemSelecionado != null) {
      final itemConfigurado = await ItemDescontoDialog.exibir(
        context,
        produto: itemSelecionado,
        primaryColor: _getPrimaryColor(),
      );

      if (itemConfigurado != null) {
        setState(() {
          _itens.add(itemConfigurado);
          _buscaItemController.clear();
        });
      }
    }
  }

  void _editarItem(int index) async {
    final itemAtual = _itens[index];
    final itemModificado = await ItemDescontoDialog.exibir(
      context,
      produto: itemAtual,
      primaryColor: _getPrimaryColor(),
      itemExistente: itemAtual,
    );

    if (itemModificado != null) {
      setState(() {
        _itens[index] = itemModificado;
      });
    }
  }

  void _removerItem(int index) {
    setState(() {
      _itens.removeAt(index);
    });
  }

  // ==========================================
  // AÇÕES DE FINALIZAÇÃO: ORÇAMENTO / PEDIDO / FATURAR
  // ==========================================

  Future<void> _salvar({required bool isOrcamento, bool irParaFaturamento = false}) async {
    if (_itens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Insira pelo menos um item no pedido antes de salvar.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_isFaturado && irParaFaturamento) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Este pedido já foi FATURADO anteriormente e não pode ser faturado novamente.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final usuarioCtrl = Provider.of<UsuarioController>(context, listen: false);
      final agora = DateTime.now();
      final dataStr = DateFormat('dd/MM/yyyy').format(_dataPedido);
      final horaStr = '${_horaPedido.hour.toString().padLeft(2, '0')}:${_horaPedido.minute.toString().padLeft(2, '0')}';

      final pedidoPayload = {
        'id_local': widget.pedidoEdicao?['id_local'] ?? agora.millisecondsSinceEpoch.toString(),
        'id_banco': widget.pedidoEdicao?['id_banco'],
        'codigo': widget.pedidoEdicao?['codigo'],
        'cliente_codigo': _clienteSelecionado['codigo'] ?? 1,
        'cliente_nome': _clienteSelecionado['nome'] ?? 'CONSUMIDOR',
        'cliente_fantasia': _clienteSelecionado['fantasia'] ?? _clienteSelecionado['nome'],
        'cliente_cpf': _clienteSelecionado['cnpj_cpf'] ?? '',
        'vendedor_codigo': usuarioCtrl.usuarioLogado.codigo,
        'vendedor_nome': usuarioCtrl.nomeOuLogin,
        'data': dataStr,
        'hora': horaStr,
        'forma_pagamento': _formaPagamento,
        'prazo_entrega': _prazoEntregaController.text.trim(),
        'observacao': _observacaoController.text.trim(),
        'tipo': isOrcamento ? 'ORCAMENTO' : 'PEDIDO',
        'status': isOrcamento ? 'ORCAMENTO' : (_isFaturado ? 'FATURADO' : 'ABERTO'),
        'faturado': _isFaturado,
        'total': _totalGeral,
        'sincronizado': false,
        'itens': _itens,
      };

      await _syncService.salvarPedidoLocal(pedidoPayload);

      if (!mounted) return;

      // Se o operador escolheu faturar e receber na hora
      if (irParaFaturamento) {
        final clienteModel = Cliente.fromJson({
          'codigo': int.tryParse('${_clienteSelecionado['codigo']}') ?? 1,
          'nome': _clienteSelecionado['nome'] ?? 'CONSUMIDOR',
          'razao_social': _clienteSelecionado['fantasia'] ?? _clienteSelecionado['nome'] ?? '',
          'cnpj_cpf': _clienteSelecionado['cnpj_cpf'] ?? '',
        });

        final int idVendaRemota = int.tryParse('${pedidoPayload['id_banco'] ?? 0}') ?? 0;

        final itensParaFaturamento = _itens.map((it) {
          final val = (it['valor'] as num?)?.toDouble() ?? 0.0;
          final qtd = (it['quantidade'] as num?)?.toDouble() ?? 1.0;
          return Itens(
            produto: it['produto'] ?? it['codigo'] ?? 0,
            nome: it['nome'] ?? '',
            embalagem: (it['embalagem'] ?? 'UN').toString(),
            quantidade: qtd,
            valor: val,
            desconto: (it['desconto'] as num?)?.toDouble() ?? 0.0,
          );
        }).toList();

        final finalizou = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => PaymentModePage(
              valorPagamento: _totalGeral,
              cliente: clienteModel,
              vendaSalvaCodigo: idVendaRemota > 0 ? idVendaRemota : null,
              itens: itensParaFaturamento,
              condicaoPagamentoInicial: _formaPagamento,
              observacao: _observacaoController.text.trim(),
              prazoEntrega: _prazoEntregaController.text.trim(),
            ),
          ),
        );
        if (mounted && (finalizou == true)) {
          pedidoPayload['status'] = 'FATURADO';
          pedidoPayload['faturado'] = true;
          await _syncService.salvarPedidoLocal(pedidoPayload);

          if (Navigator.canPop(context)) {
            Navigator.pop(context, true);
          }
        }
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isOrcamento ? 'Orçamento salvo com sucesso!' : 'Pedido salvo com sucesso!',
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          backgroundColor: Colors.green[800],
        ),
      );

      // Abre a tela de comprovante/impressão formatada do orçamento/pedido
      final itensParaImpressao = _itens.map((it) {
        final val = (it['valor'] as num?)?.toDouble() ?? 0.0;
        final qtd = (it['quantidade'] as num?)?.toDouble() ?? 1.0;
        return Itens(
          produto: it['produto'] ?? it['codigo'] ?? 0,
          nome: it['nome'] ?? '',
          embalagem: (it['embalagem'] ?? 'UN').toString(),
          quantidade: qtd,
          valor: val,
          desconto: (it['desconto'] as num?)?.toDouble() ?? 0.0,
        );
      }).toList();

      final numeroComprovante = int.tryParse('${pedidoPayload['id_banco'] ?? pedidoPayload['id_local']}') ?? 1;
      final obsTexto = _observacaoController.text.trim();
      final prazoTexto = _prazoEntregaController.text.trim();
      final pagamentosImpressao = _formaPagamento.trim().isNotEmpty
          ? [
              {'tipo': _formaPagamento.trim(), 'valor': _totalGeral}
            ]
          : null;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ReimpressaoCupomPage(
            itens: itensParaImpressao,
            numeroPedido: numeroComprovante,
            totalValue: _totalGeral,
            nomeCliente: _clienteSelecionado['nome'],
            cpfCliente: _clienteSelecionado['cnpj_cpf'],
            pagamentos: pagamentosImpressao,
            observacao: obsTexto.isNotEmpty ? obsTexto : null,
            prazoEntrega: prazoTexto.isNotEmpty ? prazoTexto : null,
            isOrcamento: isOrcamento,
          ),
        ),
      );

      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar pedido: $e'), backgroundColor: Colors.red[800]),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primColor = _getPrimaryColor();
    final isOrcamento = widget.pedidoEdicao?['tipo'] == 'ORCAMENTO';

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: WillPopScope(
          onWillPop: () async {
            if (Navigator.canPop(context)) {
              return true;
            }
            return false;
          },
          child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(
                children: [
                  // CABEÇALHO PERSONALIZADO DO EDITOR DE PEDIDO
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF1E293B)),
                          onPressed: () {
                            if (Navigator.canPop(context)) {
                              Navigator.pop(context);
                            }
                          },
                          tooltip: 'Voltar',
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: primColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            isOrcamento ? Icons.description_outlined : Icons.edit_note_rounded,
                            color: primColor,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.pedidoEdicao != null
                                    ? (isOrcamento ? 'Edição de Orçamento' : 'Edição de Pedido')
                                    : 'Novo Pedido / Orçamento',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                  letterSpacing: 0.2,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Preencha os itens e condições comerciais',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (_isFaturado)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD1FAE5),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF10B981)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle_rounded, color: Color(0xFF059669), size: 18),
                                SizedBox(width: 6),
                                Text(
                                  'FATURADO',
                                  style: TextStyle(
                                    color: Color(0xFF065F46),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF059669),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: _isSaving ? null : () => _salvar(isOrcamento: false, irParaFaturamento: true),
                            icon: const Icon(Icons.point_of_sale_rounded, size: 18),
                            label: const Text(
                              'Faturar',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // AVISO VISUAL DE PEDIDO JÁ FATURADO
                  if (_isFaturado)
                    Container(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.verified_rounded, color: Color(0xFF059669), size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Este pedido já se encontra FATURADO e finalizado no caixa.',
                              style: TextStyle(
                                color: Color(0xFF065F46),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                // CORPO DO FORMULÁRIO COM ROLAGEM
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // CARD SUPERIOR: DADOS DO CLIENTE & CONDIÇÕES
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade200),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.02),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Linha Cliente + Botão de Busca
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.shade50,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(Icons.person_rounded, color: Colors.blue.shade700, size: 22),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'CLIENTE',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.grey.shade600,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _clienteSelecionado['nome'] ?? 'CONSUMIDOR',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: primColor,
                                      side: BorderSide(color: primColor.withValues(alpha: 0.4)),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    onPressed: _abrirProcurarCliente,
                                    icon: const Icon(Icons.search_rounded, size: 16),
                                    label: const Text('Alterar', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                              const Divider(height: 28),

                              // Data, Hora e Forma de Pagamento em Cards / Campos Elegantes
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade50,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: Colors.grey.shade200),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.calendar_today_rounded, size: 18, color: Colors.grey.shade700),
                                          const SizedBox(width: 10),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('DATA EMISSÃO', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
                                              const SizedBox(height: 2),
                                              Text(DateFormat('dd/MM/yyyy').format(_dataPedido), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade50,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: Colors.grey.shade200),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.access_time_rounded, size: 18, color: Colors.grey.shade700),
                                          const SizedBox(width: 10),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('HORÁRIO', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${_horaPedido.hour.toString().padLeft(2, '0')}:${_horaPedido.minute.toString().padLeft(2, '0')}',
                                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // Seletor de Pagamento Moderno
                              InkWell(
                                onTap: _abrirSeletorFormaPagamento,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.grey.shade200),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.payment_rounded, size: 20, color: primColor),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'CONDIÇÃO DE PAGAMENTO',
                                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _formaPagamento,
                                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade600),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Prazo e Observação
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _prazoEntregaController,
                                      decoration: InputDecoration(
                                        labelText: 'Prazo de entrega',
                                        isDense: true,
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _observacaoController,
                                      decoration: InputDecoration(
                                        labelText: 'Observação do pedido',
                                        isDense: true,
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

            // CARD DO MEIO: ITENS DO PEDIDO
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.format_list_bulleted_rounded, color: primColor, size: 20),
                          const SizedBox(width: 8),
                          const Text(
                            'Itens do Pedido',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
                          ),
                        ],
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: _abrirCatalogoProdutos,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Adicionar Item', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Input de busca de produto rápido
                  TextField(
                    controller: _buscaItemController,
                    decoration: InputDecoration(
                      hintText: 'Buscar e inserir produtos no pedido...',
                      isDense: true,
                      prefixIcon: Icon(Icons.search_rounded, size: 20, color: primColor),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    onSubmitted: (_) => _abrirCatalogoProdutos(),
                  ),
                  const SizedBox(height: 16),

                  if (_itens.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.inventory_2_outlined, size: 54, color: Colors.grey.shade300),
                          const SizedBox(height: 12),
                          const Text(
                            'Nenhum item adicionado',
                            style: TextStyle(color: Color(0xFF1E293B), fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Clique em "Adicionar Item" ou busque pelo nome/código acima.',
                            style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _itens.length,
                      separatorBuilder: (_, __) => const Divider(height: 16),
                      itemBuilder: (context, index) {
                        final it = _itens[index];
                        final nome = it['nome'] ?? '';
                        final embalagem = it['embalagem'] ?? 'UN';
                        final qtd = (it['quantidade'] as num?)?.toDouble() ?? 1.0;
                        final val = (it['valor'] as num?)?.toDouble() ?? 0.0;
                        final desc = (it['desconto'] as num?)?.toDouble() ?? 0.0;
                        final total = (qtd * val) - desc;

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: InkWell(
                            onTap: () => _editarItem(index),
                            borderRadius: BorderRadius.circular(8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: primColor.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${index + 1}º',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: primColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$nome ($embalagem)',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Text(
                                            '${formatarQuantidade(qtd)}x ${_money.format(val)}',
                                            style: TextStyle(color: Colors.grey.shade700, fontSize: 12, fontWeight: FontWeight.w600),
                                          ),
                                          if (desc > 0) ...[
                                            const SizedBox(width: 6),
                                            Text(
                                              '(-${_money.format(desc)})',
                                              style: const TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.bold),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      _money.format(total),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                        color: primColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 6),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                                  onPressed: () => _removerItem(index),
                                  tooltip: 'Remover Item',
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // TOTALIZADOR ELEGANTE DO PDV NOVO
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2))
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: primColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.calculate_outlined, color: primColor, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'VALOR TOTAL',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                          ),
                          Text(
                            '${_itens.length} ${_itens.length == 1 ? "produto" : "produtos"} listados',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Text(
                    _money.format(_totalGeral),
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: primColor),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // BOTÕES DE AÇÃO: SALVAR ORÇAMENTO / SALVAR PEDIDO
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFD97706),
                      side: const BorderSide(color: Color(0xFFFBBF24), width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _isSaving ? null : () => _salvar(isOrcamento: true),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: const Text(
                      'SALVAR ORÇAMENTO',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _isSaving ? null : () => _salvar(isOrcamento: false),
                    icon: _isSaving
                        ? const SizedBox.shrink()
                        : const Icon(Icons.check_circle_outline, size: 18),
                    label: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text(
                            'SALVAR PEDIDO',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
  ),
  );
  }
}
