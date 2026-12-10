import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/relatorio_nfce_model.dart';
import 'package:pdv_portal/Services/RelatoriosService.dart';

class RelatoriosNfcePage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const RelatoriosNfcePage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<RelatoriosNfcePage> createState() => _RelatoriosNfcePageState();
}

class _RelatoriosNfcePageState extends State<RelatoriosNfcePage> {
  final NumberFormat _money =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final DateFormat _date = DateFormat('dd/MM/yyyy');

  DateTime _dataInicio = DateTime.now().subtract(const Duration(days: 7));
  DateTime _dataFim = DateTime.now();
  bool _carregando = false;

  List<NfceEmitidaItem> _nfceEmitidas = <NfceEmitidaItem>[];
  List<NfceCfopTotal> _nfceCfopTotais = <NfceCfopTotal>[];
  NfceEmitidasResumo _nfceResumo = NfceEmitidasResumo(soma: 0, total: 0);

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
      final nfceData = await RelatoriosService.carregarNfceEmitidas(
        dataInicio: _dataInicio,
        dataFim: _dataFim,
      );

      final dados =
          (nfceData['dados'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      final resumoJson =
          (dados['resumo'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      final nfceList = (dados['nfces'] ?? <dynamic>[]) as List<dynamic>;
      final cfopList = (dados['cfop_totais'] ?? <dynamic>[]) as List<dynamic>;

      if (!mounted) return;
      setState(() {
        _nfceResumo = NfceEmitidasResumo.fromJson(resumoJson);
        _nfceEmitidas = nfceList
            .map((e) => NfceEmitidaItem.fromJson(e as Map<String, dynamic>))
            .toList();
        _nfceCfopTotais = cfopList
            .map((e) => NfceCfopTotal.fromJson(e as Map<String, dynamic>))
            .toList();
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
              offset: const Offset(0, 4)),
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
                Icon(Icons.receipt_long, color: primaryColor, size: 28),
                const SizedBox(width: 12),
                const Text(
                  'Relatório NFC-e',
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

  Widget _buildDateFilters() {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 16,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('Período de Apuração:',
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: Colors.black87)),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                side: BorderSide(color: Colors.grey.shade400, width: 2),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
            onPressed: () => _selecionarData(inicio: true),
            icon: Icon(Icons.calendar_today, color: Colors.blue[800]),
            label: Text('Início: ${_date.format(_dataInicio)}',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.black87)),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                side: BorderSide(color: Colors.grey.shade400, width: 2),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
            onPressed: () => _selecionarData(inicio: false),
            icon: Icon(Icons.calendar_today, color: Colors.red[800]),
            label: Text('Término: ${_date.format(_dataFim)}',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.black87)),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiCard(
      String title, String value, Color bgColor, IconData icon) {
    return Container(
      width: 160,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          color: Colors.white70, fontWeight: FontWeight.bold))),
            ],
          ),
          const SizedBox(height: 18),
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _buildRelatorioNfceResumo() {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Row(
              children: [
                Icon(Icons.receipt_long, color: Colors.green[800]),
                const SizedBox(width: 8),
                const Text('NFC-e Emitidas',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: Colors.black87)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _buildKpiCard('Total NFC-e', _nfceResumo.total.toString(),
                  Colors.green.shade700, Icons.receipt),
              _buildKpiCard('Vendas NFC-e', _money.format(_nfceResumo.soma),
                  Colors.blue.shade700, Icons.attach_money),
            ],
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _agruparPorDia() {
    final Map<String, Map<String, dynamic>> acc = {};

    for (final item in _nfceEmitidas) {
      DateTime? dt;
      try {
        dt = DateTime.parse(item.data);
      } catch (_) {
        continue;
      }
      final key = DateFormat('yyyy-MM-dd').format(dt);
      if (!acc.containsKey(key)) {
        acc[key] = {
          'date': dt,
          'total': 0.0,
          'count': 0,
        };
      }
      acc[key]!['total'] = (acc[key]!['total'] as double) + item.valorTotal;
      acc[key]!['count'] = (acc[key]!['count'] as int) + 1;
    }

    final list = acc.values.toList();
    list.sort(
        (a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime));
    return list
        .map((e) => {
              'label': DateFormat('dd/MM/yyyy').format(e['date'] as DateTime),
              'total': e['total'],
              'count': e['count']
            })
        .toList();
  }

  Widget _buildRelatorioNfcePorDia() {
    final agrupado = _agruparPorDia();
    if (agrupado.isEmpty) return const SizedBox.shrink();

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
                  const BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today, color: Colors.teal[800]),
                const SizedBox(width: 8),
                const Text('Agrupamento por Dia',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: Colors.black87)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            child: Column(
              children: agrupado.map((row) {
                return ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 0),
                  title: Text(row['label'],
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  trailing: Text(_money.format(row['total']),
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                  subtitle: Text('${row['count']} NFC-e',
                      style: TextStyle(color: Colors.grey.shade700)),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRelatorioNfceTotaisCfop() {
    if (_nfceCfopTotais.isEmpty) {
      return const SizedBox.shrink();
    }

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
                  const BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Row(
              children: [
                Icon(Icons.category, color: Colors.deepPurple[800]),
                const SizedBox(width: 8),
                const Text('Totais por CFOP',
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
            itemCount: _nfceCfopTotais.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = _nfceCfopTotais[index];
              return ListTile(
                title: Text(item.cfop,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(item.natureza,
                    style: TextStyle(color: Colors.grey.shade700)),
                trailing: Text(_money.format(item.total),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.black87)),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRelatorioNfceEmitidas() {
    if (_nfceEmitidas.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(bottom: 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300, width: 1.5),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.info_outline, size: 40, color: Colors.black54),
            const SizedBox(height: 16),
            const Text('Nenhuma NFC-e encontrada no período selecionado.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text(
                'Ajuste o filtro de datas para visualizar notas em outro intervalo.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.black45)),
          ],
        ),
      );
    }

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
                  const BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Row(
              children: [
                Icon(Icons.receipt_long, color: Colors.blue[800]),
                const SizedBox(width: 8),
                const Text('Detalhes de NFC-e Emitidas',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: Colors.black87)),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
              columns: const [
                DataColumn(label: Text('Data')),
                DataColumn(label: Text('NFC')),
                DataColumn(label: Text('Cliente')),
                DataColumn(label: Text('CFOP')),
                DataColumn(label: Text('Valor Total')),
                DataColumn(label: Text('ICMS')),
              ],
              rows: _nfceEmitidas.map((item) {
                return DataRow(cells: [
                  DataCell(Text(
                    () {
                      try {
                        final dt = DateTime.parse(item.data);
                        return DateFormat('dd/MM/yyyy').format(dt);
                      } catch (_) {
                        return item.data;
                      }
                    }(),
                  )),
                  DataCell(Text(item.nf.toString())),
                  DataCell(Text(item.cliente)),
                  DataCell(Text(item.cfop)),
                  DataCell(Text(_money.format(item.valorTotal))),
                  DataCell(Text(_money.format(item.valorIcms))),
                ]);
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F5F7),
      body: SafeArea(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Column(
                children: [
                  _buildCustomHeader(primaryColor),
                  _buildDateFilters(),
                  Expanded(
                    child: _carregando
                        ? const Center(child: CircularProgressIndicator())
                        : SingleChildScrollView(
                            child: Column(
                              children: [
                                _buildRelatorioNfceResumo(),
                                _buildRelatorioNfcePorDia(),
                                _buildRelatorioNfceTotaisCfop(),
                                _buildRelatorioNfceEmitidas(),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
