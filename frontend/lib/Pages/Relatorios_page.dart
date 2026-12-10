import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/relatorio_resumo_model.dart';
import 'package:pdv_portal/Services/RelatoriosService.dart';

class RelatoriosPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const RelatoriosPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<RelatoriosPage> createState() => _RelatoriosPageState();
}

class _RelatoriosPageState extends State<RelatoriosPage> {
  final NumberFormat _money =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final DateFormat _date = DateFormat('dd/MM/yyyy');

  DateTime _dataInicio = DateTime.now().subtract(const Duration(days: 7));
  DateTime _dataFim = DateTime.now();
  bool _carregando = false;

  // Estados dos relatórios
  RelatorioResumoModel _resumo = RelatorioResumoModel.empty();
  Map<String, dynamic>? _dadosAnaliticos;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  Color _getTextColorForBackground(Color bg) {
    return bg.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    try {
      final results = await Future.wait([
        RelatoriosService.carregarResumo(
            dataInicio: _dataInicio, dataFim: _dataFim),
        RelatoriosService.carregarVendasAnalitico(
            dataInicio: _dataInicio, dataFim: _dataFim),
      ]);

      if (!mounted) return;

      setState(() {
        _resumo = results[0] as RelatorioResumoModel;
        _dadosAnaliticos = results[1] as Map<String, dynamic>;
      });
    } catch (e) {
      _erro(e.toString());
    } finally {
      if (mounted) {
        setState(() => _carregando = false);
      }
    }
  }

  Future<void> _selecionarData({required bool inicio}) async {
    final atual = inicio ? _dataInicio : _dataFim;
    final picked = await showDatePicker(
      context: context,
      initialDate: atual,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: _getPrimaryColor(),
              onPrimary: _getTextColorForBackground(_getPrimaryColor()),
              onSurface: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null) return;

    setState(() {
      if (inicio) {
        _dataInicio = picked;
      } else {
        _dataFim = picked;
      }
    });

    _carregar();
  }

  void _erro(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.red[800],
        content: Text(msg.replaceFirst('Exception: ', ''),
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: Colors.white)),
      ),
    );
  }

  // CABEÇALHO PADRÃO DO MERCADO
  Widget _buildCustomHeader(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.menu, color: Colors.black87, size: 28),
            tooltip: 'Menu Principal',
            onPressed: () {
              FocusScope.of(context).unfocus();
              if (widget.onOpenDrawer != null) {
                widget.onOpenDrawer!();
              } else {
                try {
                  Scaffold.of(context).openDrawer();
                } catch (_) {}
              }
            },
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              children: [
                Icon(Icons.analytics_rounded, color: primaryColor, size: 28),
                const SizedBox(width: 12),
                const Text(
                  "Dashboard de Relatórios",
                  style: TextStyle(
                      color: Colors.black87,
                      fontWeight: FontWeight.w900,
                      fontSize: 20),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.grey[800], size: 28),
            tooltip: 'Atualizar Dados',
            onPressed: _carregar,
          ),
        ],
      ),
    );
  }

  // BARRA DE FILTROS DE DATA ALTO CONTRASTE
  Widget _buildDateFilters() {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 650;

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Wrap(
        spacing: isMobile ? 8 : 16,
        runSpacing: isMobile ? 8 : 16,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text("Período de Apuração:",
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: isMobile ? 14 : 16,
                  color: Colors.black87)),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                padding:
                    EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20, vertical: isMobile ? 10 : 14),
                side: BorderSide(color: Colors.grey.shade400, width: 1.5),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
            onPressed: () => _selecionarData(inicio: true),
            icon: Icon(Icons.calendar_today, size: isMobile ? 16 : 20, color: Colors.blue[800]),
            label: Text('Início: ${_date.format(_dataInicio)}',
                style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: isMobile ? 12 : 14, color: Colors.black87)),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                padding:
                    EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20, vertical: isMobile ? 10 : 14),
                side: BorderSide(color: Colors.grey.shade400, width: 1.5),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
            onPressed: () => _selecionarData(inicio: false),
            icon: Icon(Icons.calendar_today, size: isMobile ? 16 : 20, color: Colors.red[800]),
            label: Text('Término: ${_date.format(_dataFim)}',
                style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: isMobile ? 12 : 14, color: Colors.black87)),
          ),
        ],
      ),
    );
  }

  // CARTÃO DE INDICADOR (KPI)
  Widget _buildKpiCard(
      String titulo, String valor, Color corFundo, IconData icone) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 650;
    final cardWidth = isMobile ? ((screenWidth - 48) / 2).clamp(135.0, 190.0) : 200.0;

    return Container(
      width: cardWidth,
      margin: EdgeInsets.all(isMobile ? 4 : 8),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: corFundo,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: corFundo.withOpacity(0.4),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                  child: Text(titulo,
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: isMobile ? 12 : 14))),
              Icon(icone, color: Colors.white.withOpacity(0.8), size: isMobile ? 22 : 30),
            ],
          ),
          SizedBox(height: isMobile ? 10 : 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(valor,
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: isMobile ? 20 : 26)),
          ),
        ],
      ),
    );
  }

  // RELATÓRIO DIÁRIO (VENDAS POR DIA)
  Widget _buildRelatorioDiario() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(14))),
            child: Row(
              children: [
                Icon(Icons.calendar_month, color: Colors.blue[800]),
                const SizedBox(width: 8),
                const Text('Evolução Diária de Vendas',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: Colors.black87)),
              ],
            ),
          ),
          if (_resumo.vendasPorDia.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(
                  child: Text('Sem entradas no período selecionado.',
                      style: TextStyle(
                          fontSize: 16,
                          color: Colors.black54,
                          fontWeight: FontWeight.bold))),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _resumo.vendasPorDia.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, index) {
                final v = _resumo.vendasPorDia[index];
                return ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(10)),
                    child:
                        Icon(Icons.point_of_sale, color: Colors.blue.shade700),
                  ),
                  title: Text(v.data,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.black87)),
                  subtitle: Text('Cupões / Vendas: ${v.quantidade}',
                      style: TextStyle(
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w600)),
                  trailing: Text(
                    _money.format(v.total),
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: Colors.green[800]),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // RELATÓRIO ANALÍTICO (RANKING DE PRODUTOS)
  Widget _buildRelatorioAnalitico() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(14))),
            child: Row(
              children: [
                Icon(Icons.emoji_events, color: Colors.orange[800]),
                const SizedBox(width: 8),
                const Text('Ranking de Vendas (Top Produtos)',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: Colors.black87)),
              ],
            ),
          ),
          if (_resumo.topProdutos.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(
                  child: Text('Nenhuma movimentação de produto.',
                      style: TextStyle(
                          fontSize: 16,
                          color: Colors.black54,
                          fontWeight: FontWeight.bold))),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _resumo.topProdutos.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, index) {
                final p = _resumo.topProdutos[index];
                return ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor: Colors.orange.shade100,
                    child: Text('${index + 1}º',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.orange.shade900)),
                  ),
                  title: Text(p.descricao.toUpperCase(),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.black87)),
                  subtitle: Text(
                      'Código: ${p.codigo}  •  Vendidos: ${p.quantidade.toStringAsFixed(0)} un',
                      style: TextStyle(
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w600)),
                  trailing: Text(
                    _money.format(p.total),
                    style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: Colors.black87),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildResumoPagamentos(List<dynamic> pagamentos) {
    if (pagamentos.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(14))),
            child: Row(
              children: [
                Icon(Icons.account_balance_wallet,
                    color: Colors.deepPurple[800]),
                const SizedBox(width: 8),
                const Text('Resumo por Forma de Pagamento',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: Colors.black87)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              children: pagamentos.map((pag) {
                final tipo = pag['tipo']?.toString() ?? 'DESCONHECIDO';
                final valor = double.tryParse(pag['valor'].toString()) ?? 0.0;

                return Container(
                  width: 200,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.deepPurple.shade100),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tipo,
                          style: TextStyle(
                              color: Colors.deepPurple.shade800,
                              fontWeight: FontWeight.bold,
                              fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(_money.format(valor),
                          style: TextStyle(
                              color: Colors.deepPurple.shade900,
                              fontWeight: FontWeight.w900,
                              fontSize: 18)),
                    ],
                  ),
                );
              }).toList(),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildListaVendas(List<dynamic> vendas) {
    if (vendas.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300, width: 1.5),
        ),
        child: const Center(
          child: Text('Nenhuma venda detalhada encontrada neste período.',
              style: TextStyle(
                  fontSize: 18,
                  color: Colors.black54,
                  fontWeight: FontWeight.bold)),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(14))),
            child: Row(
              children: [
                Icon(Icons.list_alt, color: Colors.blue[800]),
                const SizedBox(width: 8),
                const Text('Detalhamento de Vendas (Histórico)',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: Colors.black87)),
              ],
            ),
          ),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: vendas.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final venda = vendas[index];
              final fat = venda['faturamento'] ?? '';
              final valor = double.tryParse(venda['valor'].toString()) ?? 0.0;
              final data = venda['data'] ?? '';
              final hora = venda['hora'] ?? '';
              final cliente = venda['cliente'] ?? 'CONSUMIDOR';

              final condicao =
                  venda['condicao_pgto'] == 'V' ? 'À Vista' : 'A Prazo';
              final colorCondicao =
                  venda['condicao_pgto'] == 'V' ? Colors.green : Colors.orange;

              final itens = venda['itens'] as List<dynamic>? ?? [];
              final pagamentos = venda['pagamentos'] as List<dynamic>? ?? [];

              return Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    collapsedBackgroundColor: Colors.white,
                    backgroundColor: Colors.blue.shade50.withOpacity(0.3),
                    tilePadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: CircleAvatar(
                      backgroundColor: Colors.blue.shade100,
                      child: const Icon(Icons.receipt_long, color: Colors.blue),
                    ),
                    title: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Venda #$fat",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: Colors.black87)),
                              const SizedBox(height: 4),
                              Text("$data às $hora • Cliente: $cliente",
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey.shade700,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                              color: colorCondicao.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: colorCondicao.withOpacity(0.5))),
                          child: Text(condicao,
                              style: TextStyle(
                                  color: colorCondicao.shade800,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12)),
                        ),
                        const SizedBox(width: 16),
                        Text(_money.format(valor),
                            style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                color: Colors.black87)),
                      ],
                    ),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border(
                                top: BorderSide(color: Colors.grey.shade200))),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Coluna de Itens
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text("ITENS DA VENDA",
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black54,
                                          fontSize: 12)),
                                  const SizedBox(height: 8),
                                  ...itens.map((item) {
                                    final desc = item['descricao'] ?? '';
                                    final qtd = item['quantidade'] ?? 1;
                                    final vlUnit = double.tryParse(
                                            item['valor_unitario']
                                                .toString()) ??
                                        0.0;
                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 6.0),
                                      child: Row(
                                        children: [
                                          Text("${qtd}x",
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.black87)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                              child: Text(desc,
                                                  style: TextStyle(
                                                      color: Colors
                                                          .grey.shade800))),
                                          Text(_money.format(vlUnit * qtd),
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    );
                                  }).toList()
                                ],
                              ),
                            ),
                            Container(
                                width: 1,
                                height: 100,
                                color: Colors.grey.shade300,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 16)),
                            // Coluna de Pagamentos
                            Expanded(
                              flex: 4,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text("PAGAMENTOS",
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black54,
                                          fontSize: 12)),
                                  const SizedBox(height: 8),
                                  ...pagamentos.map((pag) {
                                    final tipo =
                                        pag['tipo']?.toString().isNotEmpty ==
                                                true
                                            ? pag['tipo']
                                            : 'N/A';
                                    final vlPag = double.tryParse(
                                            pag['valor'].toString()) ??
                                        0.0;
                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 6.0),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                              child: Text(tipo,
                                                  style: TextStyle(
                                                      color:
                                                          Colors.grey.shade800,
                                                      fontSize: 13))),
                                          Text(_money.format(vlPag),
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.green)),
                                        ],
                                      ),
                                    );
                                  }).toList()
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    ],
                  ));
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();
    final bool isWideScreen = MediaQuery.of(context).size.width > 900;

    // Resgata os dados dos relatórios paralelos
    Map<String, dynamic> totais = _dadosAnaliticos?['totais'] ?? {};
    List<dynamic> vendas = _dadosAnaliticos?['vendas'] ?? [];
    List<dynamic> resumoPagtos = _dadosAnaliticos?['resumo_pagamentos'] ?? [];

    // Prioriza as informações do /resumo e extrai as detalhadas do /analitico
    double valTotal = _resumo.totalVendas;
    int qtdVendas = _resumo.quantidadeVendas;
    double ticketMedio = _resumo.ticketMedio;
    double saldoCaixa = _resumo.saldo;

    double valVista =
        double.tryParse(totais['venda_vista']?.toString() ?? '0') ?? 0.0;
    double valPrazo =
        double.tryParse(totais['venda_prazo']?.toString() ?? '0') ?? 0.0;
    double valLucro =
        double.tryParse(totais['lucro']?.toString() ?? '0') ?? 0.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              _buildCustomHeader(primaryColor),
              _buildDateFilters(),
              Expanded(
                child: _carregando
                    ? Center(
                        child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CircularProgressIndicator(
                              color: Colors.black87),
                          const SizedBox(height: 24),
                          Text("A processar e organizar dados de relatórios...",
                              style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16))
                        ],
                      ))
                    : RefreshIndicator(
                        onRefresh: _carregar,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // RESUMO GERAL - KPIs COMPLETOS
                              Wrap(
                                alignment: WrapAlignment.start,
                                children: [
                                  _buildKpiCard(
                                      'Faturamento',
                                      _money.format(valTotal),
                                      Colors.blue.shade700,
                                      Icons.monetization_on),
                                  _buildKpiCard(
                                      'Operações',
                                      qtdVendas.toString(),
                                      Colors.indigo.shade600,
                                      Icons.receipt_long),
                                  _buildKpiCard(
                                      'Ticket Médio',
                                      _money.format(ticketMedio),
                                      Colors.teal.shade600,
                                      Icons.local_activity),
                                  _buildKpiCard(
                                      'Caixa (Saldo)',
                                      _money.format(saldoCaixa),
                                      Colors.deepPurple.shade600,
                                      Icons.account_balance_wallet),
                                  _buildKpiCard(
                                      'À Vista',
                                      _money.format(valVista),
                                      Colors.green.shade700,
                                      Icons.point_of_sale),
                                  _buildKpiCard(
                                      'A Prazo',
                                      _money.format(valPrazo),
                                      Colors.orange.shade800,
                                      Icons.access_time_filled),
                                  _buildKpiCard(
                                      'Lucro Bruto',
                                      _money.format(valLucro),
                                      Colors.blueGrey.shade800,
                                      Icons.trending_up),
                                ],
                              ),
                              const SizedBox(height: 24),

                              // RELATÓRIOS DO "RESUMO" (Evolução Diária e Top Produtos)
                              isWideScreen
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                            child: _buildRelatorioDiario()),
                                        const SizedBox(width: 16),
                                        Expanded(
                                            child: _buildRelatorioAnalitico()),
                                      ],
                                    )
                                  : Column(
                                      children: [
                                        _buildRelatorioDiario(),
                                        const SizedBox(height: 16),
                                        _buildRelatorioAnalitico(),
                                      ],
                                    ),
                              const SizedBox(height: 24),

                              // RESUMO DE PAGAMENTOS E LISTA DE VENDAS
                              if (_dadosAnaliticos != null) ...[
                                _buildResumoPagamentos(resumoPagtos),
                                _buildListaVendas(vendas),
                              ] else
                                Center(
                                    child: Padding(
                                  padding: const EdgeInsets.all(32.0),
                                  child: Text(
                                      "Selecione um período para visualizar os dados detalhados.",
                                      style: TextStyle(
                                          color: Colors.grey.shade500,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold)),
                                )),

                              const SizedBox(height: 40),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
