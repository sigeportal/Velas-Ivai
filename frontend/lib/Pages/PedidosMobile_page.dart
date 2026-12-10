import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Services/OfflineSyncService.dart';
import 'package:pdv_portal/Pages/PedidoEditor_page.dart';
import 'package:pdv_portal/Pages/ReimpressaoCupom_page.dart';
import 'package:pdv_portal/Models/itens_model.dart';
import 'package:pdv_portal/Services/VendaService.dart';
import 'package:pdv_portal/Utils/search_utils.dart';

class PedidosMobilePage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const PedidosMobilePage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<PedidosMobilePage> createState() => _PedidosMobilePageState();
}

class _PedidosMobilePageState extends State<PedidosMobilePage> {
  final NumberFormat _money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$ ');
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy às HH:mm');
  final _syncService = OfflineSyncService();

  final TextEditingController _buscaController = TextEditingController();
  String _tipoFiltro = 'Nome fantasia';
  List<Map<String, dynamic>> _pedidos = [];
  bool _isLoading = true;

  Color _getPrimaryColor() => Constants.primaryColor;

  @override
  void initState() {
    super.initState();
    _carregarPedidos();
  }

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  Future<void> _carregarPedidos() async {
    setState(() => _isLoading = true);
    final lista = await _syncService.obterPedidosLocais();
    if (mounted) {
      setState(() {
        _pedidos = lista;
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _pedidosFiltrados {
    final q = _buscaController.text.trim().toLowerCase();
    if (q.isEmpty) return _pedidos;

    return _pedidos.where((p) {
      final nome = (p['cliente_nome'] ?? '').toString().toLowerCase();
      final fantasia = (p['cliente_fantasia'] ?? '').toString().toLowerCase();
      final idBanco = (p['id_banco'] ?? p['codigo'] ?? '').toString();
      final idLocal = (p['id_local'] ?? '').toString();

      if (_tipoFiltro == 'Nome fantasia') {
        return fantasia.contains(q) || nome.contains(q);
      } else if (_tipoFiltro == 'Número') {
        return idBanco.contains(q) || idLocal.contains(q);
      }
      return nome.contains(q) || fantasia.contains(q) || idBanco.contains(q);
    }).toList();
  }

  Future<void> _dispararSincronizacao() async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sincronizando dados com o servidor...'),
        duration: Duration(seconds: 2),
      ),
    );
    final ok = await _syncService.sincronizarTudo();
    await _carregarPedidos();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Sincronização concluída com sucesso!'
            : 'Modo Offline: Não foi possível conectar ao servidor.'),
        backgroundColor: ok ? Colors.green[800] : Colors.orange[800],
      ),
    );
  }

  void _abrirNovoPedido() async {
    final salvo = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PedidoEditorPage()),
    );
    if (salvo == true) {
      _carregarPedidos();
    }
  }

  void _abrirEdicaoPedido(Map<String, dynamic> pedido) async {
    final codRemoto = int.tryParse((pedido['id_banco'] ?? pedido['codigo'] ?? 0).toString()) ?? 0;
    final itens = pedido['itens'] as List? ?? [];
    if (itens.isEmpty && codRemoto > 0 && _syncService.isOnline.value) {
      try {
        final detalhe = await VendaService().buscarVendaSalva(codRemoto);
        if (detalhe.containsKey('itens') && (detalhe['itens'] as List).isNotEmpty) {
          pedido['itens'] = detalhe['itens'];
        }
        if ((pedido['observacao'] ?? '').toString().trim().isEmpty &&
            (detalhe['observacao'] ?? '').toString().trim().isNotEmpty) {
          pedido['observacao'] = detalhe['observacao'];
        }
        if ((pedido['forma_pagamento'] ?? '').toString().trim().isEmpty &&
            (detalhe['forma_pagamento'] ?? '').toString().trim().isNotEmpty) {
          pedido['forma_pagamento'] = detalhe['forma_pagamento'];
        }
        if ((pedido['prazo_entrega'] ?? '').toString().trim().isEmpty &&
            (detalhe['prazo_entrega'] ?? '').toString().trim().isNotEmpty) {
          pedido['prazo_entrega'] = detalhe['prazo_entrega'];
        }
        if ((detalhe['tipo'] ?? '').toString().trim().isNotEmpty) {
          pedido['tipo'] = detalhe['tipo'];
        }
        await _syncService.salvarPedidoLocal(pedido);
      } catch (_) {}
    }

    if (!mounted) return;
    final salvo = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PedidoEditorPage(pedidoEdicao: pedido)),
    );
    if (salvo == true) {
      _carregarPedidos();
    }
  }

  Future<void> _compartilharWhatsApp(Map<String, dynamic> pedido) async {
    final cliente = pedido['cliente_nome'] ?? 'CONSUMIDOR';
    final total = double.tryParse((pedido['total'] ?? 0.0).toString()) ?? 0.0;
    final isOrc = pedido['tipo'] == 'ORCAMENTO';
    final numero = pedido['id_banco'] ?? pedido['id_local'];
    final formaPgto = (pedido['forma_pagamento'] ?? '').toString().trim();
    final prazo = (pedido['prazo_entrega'] ?? '').toString().trim();
    final obs = (pedido['observacao'] ?? '').toString().trim();

    final itensTexto = (pedido['itens'] as List? ?? []).map((it) {
      final n = it['nome'] ?? '';
      final q = double.tryParse((it['quantidade'] ?? 1.0).toString()) ?? 1.0;
      final v = double.tryParse((it['valor'] ?? 0.0).toString()) ?? 0.0;
      return '• $n (${formatarQuantidade(q)}x) - ${_money.format(v)}';
    }).join('\n');

    final extras = <String>[
      if (formaPgto.isNotEmpty) 'Forma de Pagamento: $formaPgto',
      if (prazo.isNotEmpty) 'Prazo de Entrega: $prazo',
      if (obs.isNotEmpty) 'Observação: $obs',
    ].join('\n');

    final msg = Uri.encodeComponent(
      '*${isOrc ? "ORÇAMENTO" : "PEDIDO"} DE VENDA #$numero*\n'
      'Cliente: $cliente\n'
      'Data: ${pedido['data'] ?? ""} ${pedido['hora'] ?? ""}\n\n'
      '*Itens:*\n$itensTexto\n\n'
      '${extras.isNotEmpty ? "$extras\n\n" : ""}'
      '*Total: ${_money.format(total)}*\n\n'
      'Obrigado pela preferência!',
    );

    final url = Uri.parse('https://wa.me/?text=$msg');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(url);
      }
    } catch (e) {
      debugPrint('Erro ao abrir WhatsApp: $e');
    }
  }

  void _abrirComprovanteImpressao(Map<String, dynamic> pedido) {
    final rawItens = pedido['itens'] as List? ?? [];
    final itens = rawItens.map((it) {
      final val = double.tryParse((it['valor'] ?? 0.0).toString()) ?? 0.0;
      final qtd = double.tryParse((it['quantidade'] ?? 1.0).toString()) ?? 1.0;
      return Itens(
        produto: it['produto'] ?? it['codigo'] ?? 0,
        nome: it['nome'] ?? '',
        embalagem: (it['embalagem'] ?? 'UN').toString(),
        quantidade: qtd,
        valor: val,
        desconto: double.tryParse((it['desconto'] ?? 0.0).toString()) ?? 0.0,
      );
    }).toList();

    final total = double.tryParse((pedido['total'] ?? 0.0).toString()) ?? 0.0;
    final numero = int.tryParse('${pedido['id_banco'] ?? pedido['codigo'] ?? 1}') ?? 1;
    final formaPgto = (pedido['forma_pagamento'] ?? '').toString().trim();
    final obs = (pedido['observacao'] ?? '').toString().trim();
    final prazo = (pedido['prazo_entrega'] ?? '').toString().trim();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReimpressaoCupomPage(
          itens: itens,
          numeroPedido: numero,
          totalValue: total,
          nomeCliente: pedido['cliente_nome'],
          cpfCliente: pedido['cliente_cpf'],
          pagamentos: formaPgto.isNotEmpty
              ? [
                  {'tipo': formaPgto, 'valor': total}
                ]
              : null,
          observacao: obs.isNotEmpty ? obs : null,
          prazoEntrega: prazo.isNotEmpty ? prazo : null,
          isOrcamento: pedido['tipo'] == 'ORCAMENTO',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primColor = _getPrimaryColor();
    final totalValorGeral = _pedidosFiltrados.fold<double>(
      0.0,
      (sum, p) => sum + (double.tryParse((p['total'] ?? 0.0).toString()) ?? 0.0),
    );
    final totalOrcamentos = _pedidosFiltrados.where((p) => p['tipo'] == 'ORCAMENTO').length;
    final totalVendas = _pedidosFiltrados.length - totalOrcamentos;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Column(
              children: [
                // CABEÇALHO PERSONALIZADO E ELEGANTE DO PDV NOVO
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
                      if (widget.onOpenDrawer != null)
                        IconButton(
                          icon: const Icon(Icons.menu_rounded, color: Color(0xFF1E293B), size: 26),
                          onPressed: widget.onOpenDrawer,
                          tooltip: 'Menu Principal',
                        )
                      else
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF1E293B)),
                          onPressed: () => Navigator.maybePop(context),
                        ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: primColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.receipt_long_rounded, color: primColor, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Gestão de Pedidos & Orçamentos',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                                letterSpacing: 0.2,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Emissão móvel, força de vendas e faturamento',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Sincronizar Pedidos',
                        icon: Icon(Icons.sync_rounded, color: primColor, size: 24),
                        onPressed: _dispararSincronizacao,
                      ),
                      const SizedBox(width: 4),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: _abrirNovoPedido,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text(
                          'Novo',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),

                // CARDS DE RESUMO / INDICADORES GERENCIAIS
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.blue.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(Icons.shopping_bag_outlined, color: Colors.blue.shade700, size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'TOTALIZADOR',
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                                    ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        _money.format(totalValorGeral),
                                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: primColor),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(Icons.assignment_turned_in_outlined, color: Colors.green.shade700, size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'REGISTROS',
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                                    ),
                                    Text(
                                      '$totalVendas ped. • $totalOrcamentos orç.',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // BANNER DE SINCRONIZAÇÃO & STATUS
                ValueListenableBuilder<DateTime?>(
                  valueListenable: _syncService.ultimaSync,
                  builder: (context, dataSync, _) {
                  return Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        ValueListenableBuilder<bool>(
                          valueListenable: _syncService.isOnline,
                          builder: (context, online, _) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: online ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: online ? const Color(0xFFA7F3D0) : const Color(0xFFFECACA),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: online ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    online ? 'ONLINE' : 'OFFLINE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: online ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            dataSync != null
                                ? 'Última sincronização: ${_dateFormat.format(dataSync)}'
                                : 'Aguardando primeira sincronização',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.sync_rounded, size: 20, color: primColor),
                          tooltip: 'Sincronizar agora',
                          onPressed: _dispararSincronizacao,
                          constraints: const BoxConstraints(),
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                  );
                },
              ),

              // BARRA DE PESQUISA E FILTROS MODERNA
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 7,
                      child: TextField(
                        controller: _buscaController,
                        decoration: InputDecoration(
                          hintText: 'Pesquisar pedidos por cliente, fantasia, código...',
                          hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          prefixIcon: Icon(Icons.search_rounded, size: 22, color: primColor),
                          suffixIcon: _buscaController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () {
                                    _buscaController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    Container(height: 28, width: 1, color: Colors.grey.shade200),
                    Expanded(
                      flex: 4,
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _tipoFiltro,
                          isExpanded: true,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          style: const TextStyle(
                            color: Color(0xFF1E293B),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          items: const [
                            DropdownMenuItem(value: 'Nome fantasia', child: Text('Nome / Fantasia')),
                            DropdownMenuItem(value: 'Número', child: Text('Nº Pedido')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _tipoFiltro = v);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // LISTAGEM DE PEDIDOS / ORÇAMENTOS OU ESTADO VAZIO ELEGANTE
              Expanded(
                child: _isLoading
                    ? Center(child: CircularProgressIndicator(color: primColor))
                    : _pedidosFiltrados.isEmpty
                        ? Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 84,
                                    height: 84,
                                    decoration: BoxDecoration(
                                      color: primColor.withValues(alpha: 0.08),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.receipt_long_rounded,
                                      size: 44,
                                      color: primColor,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  const Text(
                                    'Nenhum pedido ou orçamento encontrado',
                                    style: TextStyle(
                                      color: Color(0xFF1E293B),
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _buscaController.text.isNotEmpty
                                        ? 'Nenhum resultado corresponde à sua pesquisa.'
                                        : 'Comece criando um novo pedido ou orçamento abaixo.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primColor,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      elevation: 0,
                                    ),
                                    onPressed: _abrirNovoPedido,
                                    icon: const Icon(Icons.add_rounded, size: 20),
                                    label: const Text(
                                      'Criar Novo Pedido / Orçamento',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            color: primColor,
                            onRefresh: _carregarPedidos,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                              itemCount: _pedidosFiltrados.length,
                              itemBuilder: (context, index) {
                                final p = _pedidosFiltrados[index];
                                final cliente = (p['cliente_nome'] ?? 'CONSUMIDOR').toString().toUpperCase();
                                final fantasia = (p['cliente_fantasia'] ?? cliente).toString().toUpperCase();
                                final data = p['data'] ?? '';
                                final hora = p['hora'] ?? '';
                                final pagamento = p['forma_pagamento'] ?? 'Boletos';
                                final total = double.tryParse((p['total'] ?? 0.0).toString()) ?? 0.0;
                                final isOrc = p['tipo'] == 'ORCAMENTO';
                                final status = p['status'] ?? 'ABERTO';
                                final idBanco = p['id_banco'] ?? p['codigo'];
                                final sincronizado = p['sincronizado'] == true;
                                final numeroExibicao = idBanco ?? p['id_local'] ?? '${index + 1}';

                                final isFaturado = p['faturado'] == true ||
                                    status.toString().toUpperCase() == 'FATURADO' ||
                                    status.toString().toUpperCase() == 'FATURADA' ||
                                    status.toString().toUpperCase() == 'FECHADO' ||
                                    status.toString().toUpperCase() == 'FECHADA';

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: Colors.grey.shade200),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.03),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () => _abrirEdicaoPedido(p),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: IntrinsicHeight(
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                            children: [
                                              // Barra lateral colorida indicadora (Verde para Faturado, Laranja para Orçamento, Primária para Pedido)
                                              Container(
                                                width: 5,
                                                color: isFaturado
                                                    ? const Color(0xFF10B981)
                                                    : (isOrc ? const Color(0xFFF59E0B) : primColor),
                                              ),
                                              Expanded(
                                                child: Padding(
                                                  padding: const EdgeInsets.all(16),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      // Topo: Número do Pedido + Tipo + Status
                                                      Row(
                                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              Container(
                                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                                decoration: BoxDecoration(
                                                                  color: Colors.grey.shade100,
                                                                  borderRadius: BorderRadius.circular(6),
                                                                  border: Border.all(color: Colors.grey.shade300),
                                                                ),
                                                                child: Text(
                                                                  '#$numeroExibicao',
                                                                  style: const TextStyle(
                                                                    fontWeight: FontWeight.bold,
                                                                    fontSize: 12,
                                                                    color: Color(0xFF1E293B),
                                                                  ),
                                                                ),
                                                              ),
                                                              const SizedBox(width: 8),
                                                              Text(
                                                                '$data $hora',
                                                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                                              ),
                                                            ],
                                                          ),
                                                          Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                            decoration: BoxDecoration(
                                                              color: isFaturado
                                                                  ? const Color(0xFFD1FAE5)
                                                                  : (isOrc
                                                                      ? const Color(0xFFFEF3C7)
                                                                      : primColor.withValues(alpha: 0.10)),
                                                              borderRadius: BorderRadius.circular(20),
                                                              border: Border.all(
                                                                color: isFaturado
                                                                    ? const Color(0xFF10B981)
                                                                    : (isOrc
                                                                        ? const Color(0xFFFCD34D)
                                                                        : primColor.withValues(alpha: 0.3)),
                                                              ),
                                                            ),
                                                            child: Text(
                                                              isFaturado
                                                                  ? 'FATURADO'
                                                                  : (isOrc ? 'ORÇAMENTO' : status.toUpperCase()),
                                                              style: TextStyle(
                                                                color: isFaturado
                                                                    ? const Color(0xFF065F46)
                                                                    : (isOrc
                                                                        ? const Color(0xFF92400E)
                                                                        : primColor),
                                                                fontWeight: FontWeight.bold,
                                                                fontSize: 11,
                                                                letterSpacing: 0.3,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 12),

                                                      // Cliente e Fantasia
                                                      Text(
                                                        cliente,
                                                        style: const TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 15,
                                                          color: Color(0xFF0F172A),
                                                        ),
                                                      ),
                                                      if (fantasia.isNotEmpty && fantasia != cliente) ...[
                                                        const SizedBox(height: 2),
                                                        Text(
                                                          fantasia,
                                                          style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                                                        ),
                                                      ],
                                                      const SizedBox(height: 10),

                                                      // Forma de Pagamento e Total
                                                      Row(
                                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              Icon(Icons.payment_rounded, size: 16, color: Colors.grey.shade500),
                                                              const SizedBox(width: 6),
                                                              Text(
                                                                pagamento,
                                                                style: TextStyle(
                                                                  fontSize: 13,
                                                                  fontWeight: FontWeight.w600,
                                                                  color: Colors.grey.shade700,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                          Text(
                                                            _money.format(total),
                                                            style: TextStyle(
                                                              fontWeight: FontWeight.w900,
                                                              fontSize: 19,
                                                              color: primColor,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      const Divider(height: 20),

                                                      // Rodapé do Card: Sincronização + Botões de Ação
                                                      Row(
                                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              Icon(
                                                                sincronizado ? Icons.check_circle_rounded : Icons.cloud_upload_outlined,
                                                                size: 16,
                                                                color: sincronizado ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                                                              ),
                                                              const SizedBox(width: 6),
                                                              Text(
                                                                sincronizado ? 'Sincronizado' : 'Pendente de Envio',
                                                                style: TextStyle(
                                                                  fontSize: 12,
                                                                  fontWeight: FontWeight.w600,
                                                                  color: sincronizado ? const Color(0xFF047857) : const Color(0xFFB45309),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                          Row(
                                                            children: [
                                                              IconButton(
                                                                tooltip: 'Compartilhar no WhatsApp',
                                                                icon: const Icon(Icons.share_rounded, color: Color(0xFF25D366), size: 20),
                                                                onPressed: () => _compartilharWhatsApp(p),
                                                                constraints: const BoxConstraints(),
                                                                padding: const EdgeInsets.all(6),
                                                              ),
                                                              const SizedBox(width: 8),
                                                              IconButton(
                                                                tooltip: 'Imprimir Comprovante / PDF',
                                                                icon: const Icon(Icons.print_outlined, color: Color(0xFF475569), size: 20),
                                                                onPressed: () => _abrirComprovanteImpressao(p),
                                                                constraints: const BoxConstraints(),
                                                                padding: const EdgeInsets.all(6),
                                                              ),
                                                            ],
                                                          ),
                                                        ],
                                                      ),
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
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
}
