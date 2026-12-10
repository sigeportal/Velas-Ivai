import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/fluxo_caixa_model.dart';
import 'package:pdv_portal/Services/FluxoCaixaService.dart';

class FluxoCaixaPage extends StatefulWidget {
  final VoidCallback?
      onOpenDrawer; // Permite abrir o menu lateral se necessário

  const FluxoCaixaPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<FluxoCaixaPage> createState() => _FluxoCaixaPageState();
}

class _FluxoCaixaPageState extends State<FluxoCaixaPage> {
  final NumberFormat _money =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final DateFormat _date = DateFormat('dd/MM/yyyy');

  DateTime _dataInicio = DateTime.now().subtract(const Duration(days: 7));
  DateTime _dataFim = DateTime.now();
  int? _movCon;

  bool _carregando = false;
  FluxoCaixaResumo _resumo = FluxoCaixaResumo(
    totalCredito: 0,
    totalDebito: 0,
    saldo: 0,
    itens: <FluxoCaixaLancamento>[],
  );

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

  List<Map<String, dynamic>> _listaContas = [
    {'codigo': 0, 'descricao': 'Caixa Físico (MOV_CON = 0)'},
    {'codigo': 1, 'descricao': 'Contas Bancárias (MOV_CON > 0)'},
  ];

  @override
  void initState() {
    super.initState();
    _carregarContas();
    _carregar();
  }

  Future<void> _carregarContas() async {
    try {
      final contas = await FluxoCaixaService.listarContas();
      if (mounted && contas.isNotEmpty) {
        setState(() {
          _listaContas = contas;
        });
      }
    } catch (_) {}
  }

  Future<void> _carregar() async {
    setState(() => _carregando = true);
    try {
      final resumo = await FluxoCaixaService.listar(
        dataInicio: _dataInicio,
        dataFim: _dataFim,
        movCon: _movCon,
      );
      if (!mounted) return;
      setState(() => _resumo = resumo);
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

  Future<void> _novoLancamento(String tipo) async {
    final valorController = TextEditingController();
    final descricaoController = TextEditingController(
        text: tipo == 'SUPRIMENTO' ? 'SUPRIMENTO PDV 1' : 'SANGRIA PDV 1');
    final isSuprimento = tipo == 'SUPRIMENTO';
    final corModal = isSuprimento ? Colors.green[700] : Colors.red[700];

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade400, width: 2)),
        contentPadding: EdgeInsets.zero,
        content: SizedBox(
          width: 450,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: corModal,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(14)),
                ),
                child: Row(
                  children: [
                    Icon(
                        isSuprimento
                            ? Icons.add_circle_outline
                            : Icons.remove_circle_outline,
                        color: Colors.white,
                        size: 32),
                    const SizedBox(width: 12),
                    Text(
                      isSuprimento
                          ? 'Novo Suprimento (Entrada)'
                          : 'Nova Sangria (Saída)',
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Colors.white),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    TextField(
                      controller: valorController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Valor *',
                        labelStyle: TextStyle(
                            color: Colors.grey[800],
                            fontWeight: FontWeight.bold,
                            fontSize: 16),
                        prefixText: 'R\$ ',
                        prefixStyle: const TextStyle(
                            fontSize: 24,
                            color: Colors.black54,
                            fontWeight: FontWeight.bold),
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: Colors.black87, width: 2)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: Colors.black87, width: 2)),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: corModal!, width: 3)),
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: descricaoController,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Descrição',
                        labelStyle: TextStyle(
                            color: Colors.grey[800],
                            fontWeight: FontWeight.bold),
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: Colors.black87, width: 1.5)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: Colors.black87, width: 1.5)),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: corModal, width: 2)),
                      ),
                    ),
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, false),
                            style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                side: const BorderSide(
                                    color: Colors.black87, width: 2),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10))),
                            child: const Text('Cancelar',
                                style: TextStyle(
                                    color: Colors.black87,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900)),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: corModal,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () async {
                              final valor = double.tryParse(valorController.text
                                  .trim()
                                  .replaceAll(',', '.'));
                              if (valor == null || valor <= 0) {
                                _erro('Informe um valor válido.');
                                return;
                              }

                              try {
                                await FluxoCaixaService.lancar(
                                  tipo: tipo,
                                  valor: valor,
                                  descricao: descricaoController.text.trim(),
                                  pdv: 1,
                                );
                                if (!mounted) return;
                                Navigator.pop(context, true);
                              } catch (e) {
                                _erro(e.toString());
                              }
                            },
                            child: const Text('Confirmar Lançamento',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w900)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    valorController.dispose();
    descricaoController.dispose();

    if (confirmado == true) {
      _sucesso('Lançamento realizado com sucesso.');
      _carregar();
    }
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

  void _sucesso(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.green[800],
        content: Text(msg,
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: Colors.white)),
      ),
    );
  }

  // CABEÇALHO PADRÃO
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
                Icon(Icons.account_balance_wallet,
                    color: primaryColor, size: 28),
                const SizedBox(width: 12),
                const Text(
                  "Fluxo de Caixa",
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
  List<DropdownMenuItem<int?>> _buildDropdownItensContas() {
    final Map<int, String> uniqueContas = {};
    for (var c in _listaContas) {
      final dynamic codRaw = c['codigo'];
      final int cod = (codRaw is int)
          ? codRaw
          : (codRaw is num)
              ? codRaw.toInt()
              : int.tryParse(codRaw?.toString() ?? '0') ?? 0;
      final String desc = (c['descricao'] ?? 'Conta $cod').toString();
      uniqueContas[cod] = desc;
    }
    return uniqueContas.entries.map((entry) {
      final cod = entry.key;
      final desc = entry.value;
      final Color color =
          cod == 0 ? Colors.green.shade800 : Colors.blue.shade800;
      return DropdownMenuItem<int?>(
        value: cod,
        child: Text(
          desc,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
        ),
      );
    }).toList();
  }

  // BARRA DE FILTROS DE DATA ALTO CONTRASTE (RESPONSIVO MOBILE/DESKTOP)
  Widget _buildDateFilters() {
    return LayoutBuilder(builder: (context, constraints) {
      final isMobile = constraints.maxWidth < 650;

      if (isMobile) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2))
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                        side: BorderSide(color: Colors.grey.shade300, width: 1.2),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        backgroundColor: Colors.grey.shade50,
                      ),
                      onPressed: () => _selecionarData(inicio: true),
                      icon: Icon(Icons.calendar_today, size: 15, color: Colors.blue[800]),
                      label: Text('De: ${_date.format(_dataInicio)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black87)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                        side: BorderSide(color: Colors.grey.shade300, width: 1.2),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        backgroundColor: Colors.grey.shade50,
                      ),
                      onPressed: () => _selecionarData(inicio: false),
                      icon: Icon(Icons.calendar_today, size: 15, color: Colors.red[800]),
                      label: Text('Até: ${_date.format(_dataFim)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black87)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300, width: 1.2),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int?>(
                    value: _movCon,
                    isExpanded: true,
                    icon: const Icon(Icons.account_balance, color: Colors.black87, size: 18),
                    onChanged: (novoVal) {
                      setState(() {
                        _movCon = novoVal;
                      });
                      _carregar();
                    },
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Todas as Contas (Consolidado)',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black87)),
                      ),
                      ..._buildDropdownItensContas(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }

      // Desktop / Web
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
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
          spacing: 16,
          runSpacing: 16,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text("Período:",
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
              label: Text('De: ${_date.format(_dataInicio)}',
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
              label: Text('Até: ${_date.format(_dataFim)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.black87)),
            ),
            const SizedBox(width: 8),
            const Text("Tipo de Conta:",
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: Colors.black87)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade400, width: 2),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int?>(
                  value: _movCon,
                  icon: const Icon(Icons.account_balance, color: Colors.black87),
                  onChanged: (novoVal) {
                    setState(() {
                      _movCon = novoVal;
                    });
                    _carregar();
                  },
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Todas as Contas',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, color: Colors.black87)),
                    ),
                    ..._buildDropdownItensContas(),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  // BOTÕES DE SUPRIMENTO, SANGRIA E MALOTE MATRIZ (RESPONSIVO MOBILE/WEB)
  Widget _buildBotoesAcao() {
    return LayoutBuilder(builder: (context, constraints) {
      final isMobile = constraints.maxWidth < 650;

      if (isMobile) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      foregroundColor: Colors.white,
                      elevation: 1,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => _novoLancamento('SUPRIMENTO'),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_circle_outline, size: 16),
                        SizedBox(width: 4),
                        Flexible(
                          child: Text('Suprimento',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red[700],
                      foregroundColor: Colors.white,
                      elevation: 1,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => _novoLancamento('SANGRIA'),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.remove_circle_outline, size: 16),
                        SizedBox(width: 4),
                        Flexible(
                          child: Text('Sangria',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E88E5),
                      foregroundColor: Colors.white,
                      elevation: 1,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: _novoMaloteMatriz,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.local_shipping_outlined, size: 16),
                        SizedBox(width: 4),
                        Flexible(
                          child: Text('Malote',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }

      final btnSuprimento = SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green[700],
            foregroundColor: Colors.white,
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: () => _novoLancamento('SUPRIMENTO'),
          icon: const Icon(Icons.add_circle_outline, size: 22),
          label: const Text('SUPRIMENTO',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
        ),
      );

      final btnSangria = SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red[700],
            foregroundColor: Colors.white,
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: () => _novoLancamento('SANGRIA'),
          icon: const Icon(Icons.remove_circle_outline, size: 22),
          label: const Text('SANGRIA',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
        ),
      );

      final btnMalote = SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1E88E5),
            foregroundColor: Colors.white,
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: _novoMaloteMatriz,
          icon: const Icon(Icons.local_shipping_outlined, size: 22),
          label: const Text('MALOTE MATRIZ',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
        ),
      );

      return Padding(
        padding: const EdgeInsets.only(bottom: 20.0),
        child: Row(
          children: [
            Expanded(child: btnSuprimento),
            const SizedBox(width: 14),
            Expanded(child: btnSangria),
            const SizedBox(width: 14),
            Expanded(child: btnMalote),
          ],
        ),
      );
    });
  }

  Future<void> _novoMaloteMatriz() async {
    final valorController = TextEditingController();
    final descricaoController =
        TextEditingController(text: 'MALOTE MATRIZ - CD 5 DOURADINA');

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade400, width: 2)),
        contentPadding: EdgeInsets.zero,
        content: SizedBox(
          width: 450,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Color(0xFF1E88E5),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.local_shipping_outlined,
                        color: Colors.white, size: 32),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Malote Matriz (CD 5 Douradina)',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    TextField(
                      controller: valorController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Valor do Malote *',
                        labelStyle: TextStyle(
                            color: Colors.grey[800],
                            fontWeight: FontWeight.bold,
                            fontSize: 16),
                        prefixText: 'R\$ ',
                        prefixStyle: const TextStyle(
                            fontSize: 24,
                            color: Colors.black54,
                            fontWeight: FontWeight.bold),
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Colors.black87, width: 2)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: Colors.black87, width: 2)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: descricaoController,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Descrição / Histórico',
                        labelStyle: TextStyle(
                            color: Colors.grey[800],
                            fontWeight: FontWeight.bold),
                        filled: true,
                        fillColor: Colors.grey[100],
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: Colors.black87, width: 1.5)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.blue, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Caixa: Físico (MOV_CON = 0)\nPlano de Contas: 2.15 (Transferências CD Matriz)',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, false),
                            style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                side: const BorderSide(
                                    color: Colors.black87, width: 2),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10))),
                            child: const Text('Cancelar',
                                style: TextStyle(
                                    color: Colors.black87,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900)),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E88E5),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () async {
                              final valor = double.tryParse(valorController.text
                                  .trim()
                                  .replaceAll(',', '.'));
                              if (valor == null || valor <= 0) {
                                _erro('Informe um valor válido para o malote.');
                                return;
                              }

                              try {
                                await FluxoCaixaService.lancar(
                                  tipo: 'SANGRIA',
                                  valor: valor,
                                  descricao: descricaoController.text.trim(),
                                  pdv: ConfigController.instance.pdvNumero.value,
                                  movCon: 0,
                                  planoContas: '2.15',
                                );
                                if (!mounted) return;
                                Navigator.pop(context, true);
                              } catch (e) {
                                _erro(e.toString());
                              }
                            },
                            child: const Text('Enviar Malote',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w900)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmado == true) {
      _sucesso('Saída de Malote para Matriz (CD 5) registrada com sucesso.');
      _carregar();
    }
  }

  // CARTÃO DE INDICADOR (KPI) - TOTALMENTE COMPATÍVEL COM WEB & MOBILE
  Widget _buildKpiCard(
      String titulo, double valor, Color corTema, IconData icone,
      {double? width}) {
    return Container(
      width: width,
      constraints: const BoxConstraints(minWidth: 260),
      margin: const EdgeInsets.all(4),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: corTema.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icone, color: corTema, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titulo.toUpperCase(),
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _money.format(valor),
                    style: TextStyle(
                      color: corTema,
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardsTotais() {
    return LayoutBuilder(builder: (context, constraints) {
      final isMobile = constraints.maxWidth < 700;

      if (isMobile) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: [
              Expanded(
                child: _buildCompactKpiCard(
                  'Entradas',
                  _resumo.totalCredito,
                  Colors.green.shade700,
                  Icons.trending_up,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildCompactKpiCard(
                  'Saídas',
                  _resumo.totalDebito,
                  Colors.red.shade700,
                  Icons.trending_down,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildCompactKpiCard(
                  'Saldo',
                  _resumo.saldo,
                  Colors.blue.shade800,
                  Icons.account_balance,
                ),
              ),
            ],
          ),
        );
      }

      final cardWidth = (constraints.maxWidth - 40) / 3;

      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            _buildKpiCard('Total Entradas', _resumo.totalCredito,
                Colors.green.shade700, Icons.trending_up,
                width: cardWidth),
            _buildKpiCard('Total Saídas', _resumo.totalDebito,
                Colors.red.shade700, Icons.trending_down,
                width: cardWidth),
            _buildKpiCard('SALDO FINAL', _resumo.saldo, Colors.blue.shade800,
                Icons.account_balance,
                width: cardWidth),
          ],
        ),
      );
    });
  }

  Widget _buildCompactKpiCard(
      String titulo, double valor, Color corTema, IconData icone) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icone, color: corTema, size: 14),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  titulo.toUpperCase(),
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                    letterSpacing: 0.3,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _money.format(valor),
              style: TextStyle(
                color: corTema,
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLista() {
    if (_carregando) {
      return Center(
          child: CircularProgressIndicator(color: _getPrimaryColor()));
    }

    if (_resumo.itens.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long, size: 72, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'Nenhum lançamento no período selecionado.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[600],
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _resumo.itens.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, index) {
            final item = _resumo.itens[index];
            final entrada = item.credito > 0;
            final valor = entrada ? item.credito : item.debito;

            return ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: entrada ? Colors.green.shade50 : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(entrada ? Icons.add : Icons.remove,
                    color:
                        entrada ? Colors.green.shade700 : Colors.red.shade700),
              ),
              title: Text(item.descricao,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: Colors.black87)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                    '${item.data} ${item.dataHora.length >= 16 ? item.dataHora.substring(11, 16) : ''} | ${item.nome}',
                    style: TextStyle(
                        color: Colors.grey[700], fontWeight: FontWeight.w600)),
              ),
              trailing: Text(
                _money.format(valor),
                style: TextStyle(
                    color:
                        entrada ? Colors.green.shade700 : Colors.red.shade700,
                    fontWeight: FontWeight.w900,
                    fontSize: 18),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  _buildCustomHeader(primaryColor),
                  _buildDateFilters(),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _carregar,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: Column(
                          children: [
                            _buildBotoesAcao(),
                            _buildCardsTotais(),
                            const SizedBox(height: 8),
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: EdgeInsets.only(bottom: 12.0, left: 4),
                                child: Text('Histórico de Movimentações',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.black87)),
                              ),
                            ),
                            _buildLista(),
                          ],
                        ),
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
  }
}
