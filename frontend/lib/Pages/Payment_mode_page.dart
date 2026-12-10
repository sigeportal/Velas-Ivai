import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:pdv_portal/Components/payment_option_tile.dart';
import 'package:pdv_portal/Components/shortcut_widgets.dart';
import 'package:pdv_portal/Controller/Caixa.Controller.dart';
import 'package:pdv_portal/Controller/Comanda.Controller.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/cliente_model.dart';
import 'package:pdv_portal/Models/itens_model.dart';
import 'package:pdv_portal/Models/venda_model.dart';
import 'package:pdv_portal/Pages/Principal_page.dart';
import 'package:pdv_portal/Pages/ReimpressaoCupom_page.dart';
import 'package:pdv_portal/Pages/Tela_carregamento_page.dart';
import 'package:pdv_portal/Services/ClienteService.dart';
import 'package:pdv_portal/Services/ComandaService.dart';
import 'package:pdv_portal/Services/ConciliacaoFiscalService.dart';
import 'package:pdv_portal/Services/DavService.dart';
import 'package:pdv_portal/Services/EmpresaService.dart';
import 'package:pdv_portal/Services/NfceService.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/Services/VendaService.dart';
import 'package:pdv_portal/Utils/shortcut_web_guard.dart';
import 'package:pdv_portal/Components/PixQrCodeDialog.dart';

const _paymentShortcutKeys = <String>[
  'F3',
  'F4',
  'F5',
  'F6',
  'F7',
  'F8',
  'F12',
  'ESCAPE',
];

/// Formatador de CPF para o campo da Nota Fiscal
class CpfFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    String text = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (text.length > 11) text = text.substring(0, 11);
    String formatted = '';
    for (int i = 0; i < text.length; i++) {
      if (i == 3 || i == 6)
        formatted += '.';
      else if (i == 9) formatted += '-';
      formatted += text[i];
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class PaymentModePage extends StatefulWidget {
  final double valorPagamento;
  final int? mesaId;
  final Cliente? cliente; // Recebe o cliente do PDV
  final int? vendaSalvaCodigo;
  final List<Itens>? itens;
  final String? condicaoPagamentoInicial;
  final String? observacao;
  final String? prazoEntrega;

  const PaymentModePage({
    Key? key,
    required this.valorPagamento,
    this.mesaId,
    this.cliente,
    this.vendaSalvaCodigo,
    this.itens,
    this.condicaoPagamentoInicial,
    this.observacao,
    this.prazoEntrega,
  }) : super(key: key);

  @override
  _PaymentModePageState createState() => _PaymentModePageState();
}

class _PaymentModePageState extends State<PaymentModePage> {
  final NumberFormat _currencyFormat =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final TextEditingController _cpfNfceController = TextEditingController();

  List<PFParcela> _pagamentos = [];
  Cliente? _clienteSelecionado;

  // Interruptor para emissão da NFC-e
  bool _emitirNfceToggle = false;

  double get _totalPago => _pagamentos.fold(0, (sum, p) => sum + p.valor);
  double get _valorRestante =>
      (widget.valorPagamento - _totalPago).clamp(0, double.infinity);
  bool get _podeFinalizar => _valorRestante <= 0.01;

  String _formatPayment(double val) {
    return _currencyFormat.format(val);
  }

  final FocusNode _pageFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Inicia com o cliente passado pelo PDV (caso exista)
    _clienteSelecionado = widget.cliente;

    // Se veio uma condição comercial/forma de pagamento pré-selecionada no pedido
    if (widget.condicaoPagamentoInicial != null &&
        widget.condicaoPagamentoInicial!.trim().isNotEmpty &&
        widget.valorPagamento > 0) {
      final cond = widget.condicaoPagamentoInicial!.trim().toLowerCase();
      String tipoKey = 'dinheiro';
      if (cond.contains('pix')) {
        tipoKey = 'pix';
      } else if (cond.contains('debito') || cond.contains('débito')) {
        tipoKey = 'debito';
      } else if (cond.contains('cartao') ||
          cond.contains('cartão') ||
          cond.contains('credito') ||
          cond.contains('crédito')) {
        tipoKey = 'credito';
      } else if (cond.contains('boleto') ||
          cond.contains('promissoria') ||
          cond.contains('promissória') ||
          cond.contains('prazo') ||
          cond.contains('convenio') ||
          cond.contains('convênio') ||
          cond.contains('credito de devolucao') ||
          cond.contains('crédito de devolução') ||
          cond.contains('pedido')) {
        tipoKey = 'pedido';
      } else if (cond.contains('voucher') || cond.contains('vale')) {
        tipoKey = 'voucher';
      } else {
        tipoKey = 'dinheiro';
      }

      int tp = _getFormaPagtoId(tipoKey);
      _pagamentos.add(PFParcela(
        codigo: 0,
        duplicata: "1-1/1",
        pf: 0,
        valor: widget.valorPagamento,
        valorpg: widget.valorPagamento,
        vencimento: DateTime.now(),
        juros: 0,
        tp: tp,
        descontos: 0,
        estado: 1,
        tipoPagamento: null,
      ));

      if ((tipoKey == 'pix' || tipoKey == 'credito' || tipoKey == 'debito') &&
          !_emitirNfceToggle) {
        _emitirNfceToggle = true;
      }
    }

    enableShortcutWebGuard(_paymentShortcutKeys);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pageFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    disableShortcutWebGuard(_paymentShortcutKeys);
    _pageFocusNode.dispose();
    _cpfNfceController.dispose();
    super.dispose();
  }

  void _finalizarPorAtalho() {
    if (_podeFinalizar) {
      _prepararFinalizacao();
    }
  }

  @override
  Widget build(BuildContext context) {
    final orientation = MediaQuery.of(context).orientation;
    final isHorizontal = orientation == Orientation.landscape;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 750;

    return WillPopScope(
      onWillPop: () async {
        return true;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF0F2F5),
        appBar: AppBar(
          title: Text(
            isMobile ? "PAGAMENTO" : "PAGAMENTO E FINALIZAÇÃO",
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.black87),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: navegarParaTelaAnterior,
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1.0),
            child: Container(color: Colors.grey.shade300, height: 1.0),
          ),
        ),
        body: CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.f3):
                _adicionarPagamentoDinheiro,
            const SingleActivator(LogicalKeyboardKey.f4): () =>
                _adicionarPagamentoGenerico("Débito", 'debito'),
            const SingleActivator(LogicalKeyboardKey.f5): () =>
                _adicionarPagamentoGenerico("Crédito", 'credito'),
            const SingleActivator(LogicalKeyboardKey.f6): () =>
                _adicionarPagamentoPix(),
            const SingleActivator(LogicalKeyboardKey.f7): () =>
                _adicionarPagamentoGenerico("Voucher", 'voucher'),
            const SingleActivator(LogicalKeyboardKey.f8):
                _adicionarPagamentoPedido,
            const SingleActivator(LogicalKeyboardKey.f12): _finalizarPorAtalho,
            const SingleActivator(LogicalKeyboardKey.escape):
                navegarParaTelaAnterior,
          },
          child: Focus(
            focusNode: _pageFocusNode,
            autofocus: true,
            child: SafeArea(
              child: Column(
                children: [
                  if (!isMobile)
                    Container(
                      width: double.infinity,
                      color: Colors.white,
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          const ShortcutBadge(
                              label: 'F3 Dinheiro', color: Colors.blue),
                          const ShortcutBadge(
                              label: 'F4 Débito', color: Colors.blueAccent),
                          const ShortcutBadge(
                              label: 'F5 Crédito', color: Colors.green),
                          const ShortcutBadge(
                              label: 'F6 PIX', color: Colors.indigo),
                          const ShortcutBadge(
                              label: 'F7 Voucher', color: Colors.orange),
                          const ShortcutBadge(
                              label: 'F8 A Prazo', color: Colors.red),
                          ShortcutBadge(
                              label: 'F12 Concluir', color: Colors.green[700]!),
                          const ShortcutBadge(
                              label: 'Esc Cancelar', color: Colors.red),
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12.0, vertical: 10),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border(
                            bottom: BorderSide(
                                color: Colors.grey.shade300, width: 1.5))),
                    child: Row(
                      children: [
                        Expanded(
                            child: _buildInfoCard("Total Venda",
                                widget.valorPagamento, Colors.black87)),
                        const SizedBox(width: 8),
                        Expanded(
                            child: _buildInfoCard(
                                "Valor Pago", _totalPago, Colors.green[700]!)),
                        const SizedBox(width: 8),
                        Expanded(
                            child: _buildInfoCard(
                                "Falta Pagar", _valorRestante, Colors.red[700]!)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: isMobile
                        ? DefaultTabController(
                            length: 2,
                            child: Column(
                              children: [
                                Container(
                                  color: Colors.white,
                                  child: TabBar(
                                    indicatorColor: Colors.blue.shade700,
                                    labelColor: Colors.blue.shade800,
                                    unselectedLabelColor: Colors.grey.shade600,
                                    labelStyle: const TextStyle(
                                        fontWeight: FontWeight.bold, fontSize: 13),
                                    tabs: [
                                      const Tab(
                                        icon: Icon(Icons.payment, size: 20),
                                        text: "Formas de Pgto",
                                      ),
                                      Tab(
                                        icon: Badge(
                                          label: Text('${_pagamentos.length}'),
                                          isLabelVisible: _pagamentos.isNotEmpty,
                                          child: const Icon(Icons.receipt_long, size: 20),
                                        ),
                                        text: "Lançamentos / Concluir",
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: TabBarView(
                                    children: [
                                      Container(
                                        color: const Color(0xFFF5F5F7),
                                        padding: const EdgeInsets.all(12),
                                        child: Column(
                                          children: [
                                            Expanded(
                                                child: _buildPaymentOptionsGrid(isHorizontal)),
                                            if (_podeFinalizar) ...[
                                              const SizedBox(height: 8),
                                              SizedBox(
                                                width: double.infinity,
                                                height: 50,
                                                child: ElevatedButton.icon(
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: Colors.green[700],
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                  ),
                                                  onPressed: _prepararFinalizacao,
                                                  icon: const Icon(Icons.check_circle,
                                                      color: Colors.white),
                                                  label: const Text(
                                                    "TOTAL PAGO! CONCLUIR (F12)",
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      color: Colors.white,
                                                      fontSize: 15,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      _buildPainelLancamentosEFinalizacao(isMobile: true),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 6,
                                child: Container(
                                  color: const Color(0xFFF5F5F7),
                                  padding: const EdgeInsets.all(12),
                                  child: _buildPaymentOptionsGrid(isHorizontal),
                                ),
                              ),
                              Expanded(
                                flex: 4,
                                child: _buildPainelLancamentosEFinalizacao(isMobile: false),
                              ),
                            ],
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

  Widget _buildPainelLancamentosEFinalizacao({bool isMobile = false}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: isMobile
            ? null
            : Border(left: BorderSide(color: Colors.grey[300]!, width: 2)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.grey[100],
            width: double.infinity,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Lançamentos Recebidos",
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.black54,
                        fontSize: 14)),
                if (_pagamentos.isNotEmpty)
                  Text("${_pagamentos.length} parcela(s)",
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[600],
                          fontSize: 12)),
              ],
            ),
          ),
          Expanded(
            child: _pagamentos.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.touch_app, size: 50, color: Colors.grey[300]),
                        const SizedBox(height: 8),
                        Text("Nenhum pagamento inserido",
                            style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: 14,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: _pagamentos.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final p = _pagamentos[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8)),
                            child: Icon(_getIconForType(p.tp),
                                color: Colors.blue[700], size: 24)),
                        title: Text(_getNomePagamento(p.tp),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15)),
                        subtitle: p.tp == 1 && _clienteSelecionado != null
                            ? Text(_clienteSelecionado!.nome,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w600))
                            : null,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatPayment(p.valor),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: Colors.green),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline,
                                  color: Colors.red, size: 24),
                              onPressed: () {
                                setState(() {
                                  _pagamentos.removeAt(index);
                                  if (!_pagamentos.any((item) => item.tp == 1)) {
                                    _clienteSelecionado = null;
                                  }
                                });
                              },
                            )
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      offset: const Offset(0, -4),
                      blurRadius: 10)
                ]),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // --- WIDGET FISCAL NFC-E ---
                Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                        color: _emitirNfceToggle
                            ? Colors.blue.shade50
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: _emitirNfceToggle
                                ? Colors.blue.shade300
                                : Colors.grey.shade300,
                            width: 1.5)),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.receipt_long,
                                    color: _emitirNfceToggle
                                        ? Colors.blue[800]
                                        : Colors.grey[600],
                                    size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  "Emitir NFC-e Fiscal",
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: _emitirNfceToggle
                                          ? Colors.blue[900]
                                          : Colors.grey[700]),
                                ),
                              ],
                            ),
                            Switch(
                              value: _emitirNfceToggle,
                              activeColor: Colors.blue[700],
                              onChanged: (val) => setState(() {
                                _emitirNfceToggle = val;
                                if (!val) _cpfNfceController.clear();
                              }),
                            )
                          ],
                        ),
                        if (_emitirNfceToggle) ...[
                          const SizedBox(height: 8),
                          TextField(
                            controller: _cpfNfceController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [CpfFormatter()],
                            decoration: InputDecoration(
                              labelText: 'CPF na Nota (Opcional)',
                              prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                              filled: true,
                              fillColor: Colors.white,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                  vertical: 10, horizontal: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide:
                                    BorderSide(color: Colors.blue.shade200),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide:
                                    BorderSide(color: Colors.blue.shade200),
                              ),
                            ),
                          ),
                        ]
                      ],
                    )),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _podeFinalizar ? _prepararFinalizacao : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      disabledBackgroundColor: Colors.grey[300],
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 4,
                    ),
                    child: _podeFinalizar
                        ? const ShortcutButtonLabel(
                            text: 'FINALIZAR VENDA',
                            shortcut: 'F12',
                            badgeColor: Colors.white,
                            textStyle: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: Colors.white),
                          )
                        : Text(
                            "FALTA ${_formatPayment(_valorRestante)}",
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: Colors.grey[600]),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: navegarParaTelaAnterior,
                    style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.red.shade700, width: 1.5),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    child: const ShortcutButtonLabel(
                      text: 'Cancelar Pagamento',
                      shortcut: 'Esc',
                      badgeColor: Colors.red,
                      textStyle: TextStyle(
                          color: Colors.red,
                          fontSize: 15,
                          fontWeight: FontWeight.bold),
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

  Widget _buildInfoCard(String title, double value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.3), width: 1.5),
      ),
      child: Column(
        children: [
          Text(title.toUpperCase(),
              maxLines: 1,
              style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                  letterSpacing: 1.0)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(_formatPayment(value),
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w900, fontSize: 20)),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentOptionsGrid(bool isHorizontal) {
    final options = [
      PaymentOptionTile(
        icon: Icons.monetization_on_sharp,
        title: "Dinheiro",
        subtitle: "À Vista",
        shortcutLabel: 'F3',
        color: Colors.blue,
        onPressed: () => _adicionarPagamentoDinheiro(),
      ),
      PaymentOptionTile(
        icon: Icons.credit_card,
        title: "Débito",
        subtitle: "Cartão",
        shortcutLabel: 'F4',
        color: Colors.blueAccent,
        onPressed: () => _adicionarPagamentoGenerico("Débito", 'debito'),
      ),
      PaymentOptionTile(
        icon: Icons.credit_card,
        title: "Crédito",
        subtitle: "Cartão",
        shortcutLabel: 'F5',
        color: Colors.green,
        onPressed: () => _adicionarPagamentoGenerico("Crédito", 'credito'),
      ),
      PaymentOptionTile(
        icon: Icons.qr_code,
        title: "PIX",
        subtitle: "Digital",
        shortcutLabel: 'F6',
        color: Colors.indigo,
        onPressed: () => _adicionarPagamentoPix(),
      ),
      PaymentOptionTile(
        icon: Icons.card_giftcard,
        title: "Voucher",
        subtitle: "Vale Alimentação",
        shortcutLabel: 'F7',
        color: Colors.orange,
        onPressed: () => _adicionarPagamentoGenerico("Voucher", 'voucher'),
      ),
      PaymentOptionTile(
        icon: Icons.person_search,
        title: "A Prazo",
        subtitle: "Fiado / Conta",
        shortcutLabel: 'F8',
        color: Colors.red,
        onPressed: () => _adicionarPagamentoPedido(),
      ),
    ];

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 160,
        childAspectRatio: 1.1,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: options.length,
      itemBuilder: (context, index) => options[index],
    );
  }

  // --- LÓGICA DE PAGAMENTO ---

  Future<void> _adicionarPagamentoDinheiro() async {
    if (_valorRestante <= 0.01) {
      Fluttertoast.showToast(
          msg: "Total já atingido!", backgroundColor: Colors.orange);
      return;
    }
    await _exibirCalculadoraTroco();
  }

  Future<void> _adicionarPagamentoPedido() async {
    if (_valorRestante <= 0.01) {
      Fluttertoast.showToast(
          msg: "Total já atingido!", backgroundColor: Colors.orange);
      return;
    }
    if (_clienteSelecionado == null) {
      final cli = await showDialog<Cliente?>(
        context: context,
        builder: (_) => const _ClienteSelectionDialog(),
      );
      if (cli == null) return;
      setState(() => _clienteSelecionado = cli);
    }
    double? valor = await _solicitarValorManual(
        "Valor para ${_clienteSelecionado!.nome}?", _valorRestante);
    if (valor != null && valor > 0) {
      _adicionarParcela('pedido', valor);
    }
  }

  Future<void> _adicionarPagamentoGenerico(
      String titulo, String tipoKey) async {
    if (_valorRestante <= 0.01) {
      Fluttertoast.showToast(
          msg: "Total já atingido!", backgroundColor: Colors.orange);
      return;
    }
    double? valor = await _solicitarValorManual(titulo, _valorRestante);
    if (valor != null && valor > 0) {
      _adicionarParcela(tipoKey, valor);
      // Auto-habilita NFC-e para pagamentos com cartão (crédito/débito)
      if ((tipoKey == 'credito' || tipoKey == 'debito') && !_emitirNfceToggle) {
        setState(() => _emitirNfceToggle = true);
      }
    }
  }

  /// Adiciona pagamento via PIX — abre o modal de QR Code dinâmico.
  /// O polling automático detecta o pagamento no PSP e confirma.
  Future<void> _adicionarPagamentoPix() async {
    if (_valorRestante <= 0.01) {
      Fluttertoast.showToast(
          msg: "Total já atingido!", backgroundColor: Colors.orange);
      return;
    }
    final result = await PixQrCodeDialog.show(
      context,
      valor: _valorRestante,
      nomeCliente: _clienteSelecionado?.nome,
      cpfCnpj: _clienteSelecionado?.cnpj_cpf,
      identificadorVenda: widget.vendaSalvaCodigo?.toString(),
    );
    if (result != null && result.pago) {
      _adicionarParcela('pix', _valorRestante);
      // Auto-habilita NFC-e quando usuário paga com PIX
      if (!_emitirNfceToggle) {
        setState(() => _emitirNfceToggle = true);
      }
    }
  }

  void _adicionarParcela(String tipoString, double valor) {
    int tp = _getFormaPagtoId(tipoString);
    setState(() {
      _pagamentos.add(PFParcela(
        codigo: 0,
        duplicata: "1-1/1",
        pf: 0,
        valor: valor,
        valorpg: valor,
        vencimento: DateTime.now(),
        juros: 0,
        tp: tp,
        descontos: 0,
        estado: 1,
        tipoPagamento: null,
      ));
    });
  }

  Future<double?> _solicitarValorManual(
      String titulo, double valorSugerido) async {
    TextEditingController controller = TextEditingController(
        text: valorSugerido.toStringAsFixed(2).replaceAll('.', ','));

    return showDialog<double>(
      context: context,
      builder: (context) {
        void _confirmarValor() {
          String text =
              controller.text.replaceAll('.', '').replaceAll(',', '.');
          double? val = double.tryParse(text);
          if (val != null) {
            if (val > _valorRestante + 0.05) {
              Fluttertoast.showToast(
                  msg: "O valor excede o restante da conta!",
                  backgroundColor: Colors.red);
              return;
            }
            Navigator.pop(context, val);
          }
        }

        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title:
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w900)),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.black87),
            decoration: InputDecoration(
              labelText: "Valor a Pagar",
              prefixText: "R\$ ",
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      BorderSide(color: Colors.blue.shade700, width: 2)),
            ),
            onSubmitted: (_) => _confirmarValor(),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancelar",
                    style: TextStyle(
                        color: Colors.red, fontWeight: FontWeight.bold))),
            ElevatedButton(
              onPressed: _confirmarValor,
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[700],
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10))),
              child: const Text("Confirmar Lançamento",
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            )
          ],
        );
      },
    );
  }

  Future<void> _exibirCalculadoraTroco() async {
    final TextEditingController _valorRecebidoController =
        TextEditingController();
    double troco = 0.0;
    List<String> sugestaoCedulas = [];

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        final screenWidth = MediaQuery.of(context).size.width;
        final isMobile = screenWidth < 600;

        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            width: isMobile ? screenWidth * 0.94 : screenWidth * 0.7,
            constraints: BoxConstraints(
              maxHeight: isMobile ? 650 : 600,
              maxWidth: 800,
            ),
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: StatefulBuilder(
              builder: (context, setState) {
                void _calcularTroco(String value) {
                  if (value.isEmpty) {
                    setState(() {
                      troco = 0.0;
                      sugestaoCedulas = [];
                    });
                    return;
                  }
                  String cleanValue =
                      value.replaceAll('.', '').replaceAll(',', '.');
                  double? recebido = double.tryParse(cleanValue);

                  if (recebido != null) {
                    setState(() {
                      troco = recebido - _valorRestante;
                      if (troco > 0) {
                        sugestaoCedulas = _gerarSugestaoCedulas(troco);
                      } else {
                        sugestaoCedulas = [];
                      }
                    });
                  }
                }

                bool podeConfirmar = false;
                String cleanText = _valorRecebidoController.text
                    .replaceAll('.', '')
                    .replaceAll(',', '.');
                double? valorDigitado = double.tryParse(cleanText);
                if (valorDigitado != null && valorDigitado > 0) {
                  podeConfirmar = true;
                }

                Widget colValorRecebido = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "Falta Pagar: ${_formatPayment(_valorRestante)}",
                      style: TextStyle(
                        fontSize: isMobile ? 17 : 20,
                        fontWeight: FontWeight.w900,
                        color: Colors.red[800],
                      ),
                    ),
                    SizedBox(height: isMobile ? 12 : 20),
                    Text(
                      "Valor Recebido do Cliente:",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade700,
                        fontSize: isMobile ? 13 : 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _valorRecebidoController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      autofocus: true,
                      style: TextStyle(
                        fontSize: isMobile ? 24 : 32,
                        fontWeight: FontWeight.w900,
                        color: Colors.black87,
                      ),
                      decoration: InputDecoration(
                        prefixText: "R\$ ",
                        prefixStyle: TextStyle(
                          fontSize: isMobile ? 24 : 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.black54,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Colors.black87, width: 2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.green.shade700, width: 3),
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: isMobile ? 12 : 16,
                        ),
                      ),
                      onChanged: _calcularTroco,
                    ),
                  ],
                );

                Widget colTroco = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(isMobile ? 12 : 16),
                      decoration: BoxDecoration(
                        color: troco >= 0 ? Colors.green.shade50 : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: troco >= 0 ? Colors.green.shade200 : Colors.red.shade200,
                        ),
                      ),
                      child: Text(
                        "Troco a Devolver:\n${_formatPayment(troco < 0 ? 0 : troco)}",
                        style: TextStyle(
                          fontSize: isMobile ? 18 : 22,
                          fontWeight: FontWeight.w900,
                          color: troco >= 0 ? Colors.green.shade800 : Colors.red.shade800,
                        ),
                      ),
                    ),
                    if (sugestaoCedulas.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text(
                        "Sugestão de Cédulas:",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: isMobile ? 80 : 120,
                        child: ListView(
                          children: sugestaoCedulas
                              .map((e) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4.0),
                                    child: Row(
                                      children: [
                                        Icon(Icons.payments, color: Colors.green[600], size: 18),
                                        const SizedBox(width: 6),
                                        Text(
                                          e,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ))
                              .toList(),
                        ),
                      ),
                    ],
                  ],
                );

                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "Pagamento em Dinheiro (Troco)",
                        style: TextStyle(
                          fontSize: isMobile ? 18 : 22,
                          fontWeight: FontWeight.w900,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Divider(thickness: 1.5),
                      const SizedBox(height: 8),
                      if (isMobile) ...[
                        colValorRecebido,
                        const SizedBox(height: 14),
                        colTroco,
                      ] else ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: colValorRecebido),
                            Container(
                              width: 2,
                              height: 180,
                              color: Colors.grey[300],
                              margin: const EdgeInsets.symmetric(horizontal: 20),
                            ),
                            Expanded(child: colTroco),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (isMobile) ...[
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: podeConfirmar
                                ? () {
                                    Navigator.pop(context);
                                    double recebido = double.tryParse(
                                            _valorRecebidoController.text
                                                .replaceAll('.', '')
                                                .replaceAll(',', '.')) ??
                                        0;
                                    double valorAPagar =
                                        recebido >= _valorRestante
                                            ? _valorRestante
                                            : recebido;
                                    _adicionarParcela('dinheiro', valorAPagar);
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green[700],
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.check_circle, color: Colors.white, size: 20),
                            label: const Text(
                              "CONFIRMAR RECEBIMENTO",
                              style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text(
                            "Cancelar",
                            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                        ),
                      ] else ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text("Cancelar",
                                  style: TextStyle(
                                      color: Colors.red,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16)),
                            ),
                            const SizedBox(width: 16),
                            SizedBox(
                              height: 50,
                              child: ElevatedButton.icon(
                                onPressed: podeConfirmar
                                    ? () {
                                        Navigator.pop(context);
                                        double recebido = double.tryParse(
                                                _valorRecebidoController.text
                                                    .replaceAll('.', '')
                                                    .replaceAll(',', '.')) ??
                                            0;
                                        double valorAPagar =
                                            recebido >= _valorRestante
                                                ? _valorRestante
                                                : recebido;
                                        _adicionarParcela('dinheiro', valorAPagar);
                                      }
                                    : null,
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green[700],
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10))),
                                icon: const Icon(Icons.check_circle,
                                    color: Colors.white),
                                label: const Text("CONFIRMAR RECEBIMENTO",
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // =================== LÓGICA FINALIZAÇÃO + NFC-e ============================
  // ===========================================================================

  void _prepararFinalizacao() {
    if (!CaixaController.instance.isCaixaAberto) {
      Fluttertoast.showToast(
          msg: "Caixa FECHADO! Abra o caixa antes de finalizar a venda.",
          backgroundColor: Colors.red,
          textColor: Colors.white,
          timeInSecForIosWeb: 3);
      return;
    }

    String nomeCliente = 'CONSUMIDOR';
    int codCli = 1;

    if (_clienteSelecionado != null) {
      nomeCliente = _clienteSelecionado!.nome;
      codCli = _clienteSelecionado!.codigo;
    }

    final comandaController =
        Provider.of<ComandaController>(context, listen: false);

    final double valorVendaTotal = widget.valorPagamento > 0
        ? widget.valorPagamento
        : (comandaController.valorComanda > 0 ? comandaController.valorComanda : _totalPago);

    final pedFatFinal = PedFat(
      codigo: 0,
      ficha: 0,
      cod_ped: 0,
      desconto: comandaController.totalDescontos,
      valor: valorVendaTotal,
      datac: DateTime.parse('1990-01-01'),
      valorpg: _totalPago,
      cliente: nomeCliente,
      tabela: 'VENDAS',
      valorb: valorVendaTotal,
      fun: 1,
      campo_datac: 'VEN_DATAC',
      fat: 0,
      parcelas: _pagamentos.length,
      campo_fat: 'VEN_FAT',
      tipo: 1,
      cod_cli: codCli,
      campo_ped: 'VEN_CODIGO',
      data: DateTime.now(),
      pFParcelas: _pagamentos,
    );

    _enviarVendaParaAPI(pedFatFinal);
  }

  Future<void> _enviarVendaParaAPI(PedFat pedFatFinal) async {
    try {
      final comandaController =
          Provider.of<ComandaController>(context, listen: false);
      final now = DateTime.now();

      // Cópia exata dos dados (seja de widget.itens ou comandaController.itens)
      final List<Itens> baseItens = (widget.itens != null && widget.itens!.isNotEmpty)
          ? List<Itens>.from(widget.itens!)
          : List<Itens>.from(comandaController.itens);

      final List<Itens> itensParaNfce = List<Itens>.from(baseItens);
      final double totalVenda = pedFatFinal.valor;
      final List<PFParcela> pagamentosNfce = List<PFParcela>.from(_pagamentos);
      final Cliente? clienteNfce = _clienteSelecionado;

      List<ItemVenda> itensVenda = baseItens.map((item) {
        final valorUnitario = item.valor ?? 0.0;
        final quantidade = (item.quantidade ?? 1.0).toInt();
        return ItemVenda(
          codigo: 0,
          valor: valorUnitario * quantidade,
          quantidade: quantidade,
          ven: 0,
          pro: item.produto ?? 0,
          lucro: 10,
          valorr: valorUnitario * 0.8,
          valorl: valorUnitario * 0.9,
          valorf: valorUnitario,
          diferenca: 0,
          liquido: 0,
          valor2: valorUnitario * quantidade,
          valorcm: 0,
          aliquota: 0,
          gtin: "",
          embalagem: "PC",
          valorb: valorUnitario * quantidade,
          desconto: (item.desconto ?? 0).toDouble(),
          valorc: valorUnitario * 0.7,
          obs: item.obs ?? "",
          gra: item.grade ?? 0,
          semente_tratada: "N",
          valor_partida: 0,
          variacao: 0,
          usu: 1,
          complementos: [],
          opcoesNivel: item.opcoesNiveis,
        );
      }).toList();

      final venda = Venda(
        codigo: 0,
        data: now,
        valor: totalVenda,
        hora: now.hour + (now.minute / 60) + (now.second / 3600),
        fun: 1,
        nf: 0,
        diferenca: 0,
        datac: now.day,
        fat: 0,
        dav: 0,
        cli: pedFatFinal.cod_cli,
        devolucao_p: "N",
        tipo_pedido: "VENDA",
        taxa_entrega: 0,
        forma_pgto: 0,
        nome_cliente: pedFatFinal.cliente,
        id_pedido: '',
        itens: itensVenda,
        pedFat: pedFatFinal,
      );

      Map<String, dynamic> vendaData = venda.toJson();
      int codigoVendaFinalizada = 0;

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) {
          return TelaCarregamento(
            messageAwait: 'A Salvar Venda...',
            messageSuccess: 'Venda Concluída com Sucesso!',
            messageError: 'Erro de comunicação.',
            finalization: true,
            onFinalization: () async {
              final success = await comandaController.inserirVenda(vendaData);

              if (success['codigo'] != 0) {
                codigoVendaFinalizada = (success['codigo'] is num)
                    ? (success['codigo'] as num).toInt()
                    : int.tryParse((success['codigo'] ?? '0').toString()) ?? 0;

                // 1. FECHAR MESA/CARRINHO E COMANDA SE EXISTIR
                if (widget.mesaId != null) {
                  final cService = ComandaService();
                  try {
                    final comandaDb =
                        await cService.fetchComanda(widget.mesaId!);
                    if (comandaDb.codigo != null && comandaDb.codigo! > 0) {
                      String dataStr =
                          DateFormat('yyyy-MM-dd').format(DateTime.now());
                      String horaStr =
                          DateFormat('HH:mm:ss').format(DateTime.now());
                      await cService.fecharComanda(
                          comandaDb.codigo!, dataStr, horaStr);
                    }
                    await cService.encerrarComanda(widget.mesaId!);
                  } catch (e) {
                    print("Erro ao encerrar mesa/comanda: $e");
                  }
                }

                // 2. EMISSÃO DA NFC-e SE ATIVADO NO SWITCH
                if (_emitirNfceToggle) {
                  final davCodigo = (success['davCodigo'] is num)
                      ? (success['davCodigo'] as num).toInt()
                      : int.tryParse((success['davCodigo'] ?? '').toString());
                  await _processarEmissaoNfce(
                      itensParaNfce,
                      totalVenda,
                      pagamentosNfce,
                      clienteNfce,
                      davCodigo: davCodigo);
                }

                // 3. REMOVE A VENDA SALVA SOMENTE APOS A FATURA BEM-SUCEDIDA
                if (widget.vendaSalvaCodigo != null) {
                  try {
                    await VendaService()
                        .excluirVendaSalva(widget.vendaSalvaCodigo!);
                  } catch (e) {
                    print("Erro ao excluir venda salva faturada: $e");
                    Fluttertoast.showToast(
                      msg:
                          "Venda finalizada, mas não foi possível remover a venda salva.",
                      backgroundColor: Colors.orange[800],
                      textColor: Colors.white,
                      timeInSecForIosWeb: 4,
                    );
                  }
                }

                // 4. LIMPAR CARRINHO
                comandaController.clear();
              }
            },
            nextPageBuilder: () {
              return ReimpressaoCupomPage(
                itens: itensParaNfce,
                numeroPedido: codigoVendaFinalizada > 0 ? codigoVendaFinalizada : 1,
                totalValue: totalVenda,
                cpfCliente: _cpfNfceController.text.trim().isNotEmpty
                    ? _cpfNfceController.text.trim()
                    : clienteNfce?.cnpj_cpf,
                nomeCliente: clienteNfce?.nome,
                pagamentos: pagamentosNfce.map((p) => {
                  'tipo': _getNomePagamento(p.tp),
                  'valor': p.valor,
                  'tp': p.tp,
                  'duplicata': p.duplicata,
                  'vencimento': p.vencimento.toIso8601String(),
                }).toList(),
                observacao: widget.observacao,
                prazoEntrega: widget.prazoEntrega,
              );
            },
          );
        }),
      );
    } catch (e) {
      Fluttertoast.showToast(msg: "Erro grave: $e");
    }
  }

  // --- MOTOR DE EMISSÃO DA NFC-e ---
  Future<bool> _processarEmissaoNfce(
      List<Itens> itensVendidos,
      double totalComanda,
      List<PFParcela> pagamentosFeitos,
      Cliente? clienteVenda,
      {int? davCodigo}) async {
    try {
      // 1. Obter CNPJ e Dados da Empresa local
      final empresa = await EmpresaService.fetchDadosEmpresa();
      if (empresa.cnpj == null || empresa.cnpj!.isEmpty) {
        throw Exception(
            "CNPJ da Empresa não está configurado. Verifique os dados da empresa.");
      }

      // 2. Autenticar no Servidor Sefaz da Cloud
      final token = await NfceService.login(empresa.cnpj!);

      // 3. Consultar NCM/CFOP/GTIN dos produtos que estão na comanda
      final prodService = ProdutosService();
      List<Map<String, dynamic>> nfceItens = [];

      for (var item in itensVendidos) {
        if (item.produto == null || item.produto == 0) continue;

        final prodCompleto = await prodService.fetchProduto(item.produto!);

        double valorBase = item.valor ?? 0.0;
        double valorAdicionais = 0.0;

        if (item.complementos != null) {
          for (var c in item.complementos!) {
            valorAdicionais += (c.valor * c.quantidade);
          }
        }
        if (item.opcoesNiveis != null) {
          for (var o in item.opcoesNiveis!) {
            valorAdicionais += (o.valorAdicional * o.quantidade);
          }
        }

        double valorFinalUnitario = valorBase + valorAdicionais;
        double qtde = item.quantidade ?? 1.0;

        // Normaliza o NCM: remove espaços, zeros à esquerda excessivos
        // e garante 8 dígitos (padrão SEFAZ NFC-e)
        String ncmRaw = prodCompleto.ncm.trim().replaceAll(RegExp(r'[^0-9]'), '');
        // Se o NCM só tem zeros ou está vazio, usa 00000000 (8 zeros)
        if (ncmRaw.isEmpty || int.tryParse(ncmRaw) == 0) {
          ncmRaw = '00000000';
        }
        // Trunca para 8 dígitos se for maior (ex: 0000000000 de 10 dígitos)
        if (ncmRaw.length > 8) ncmRaw = ncmRaw.substring(ncmRaw.length - 8);
        // Preenche com zeros à esquerda se menor que 8 dígitos
        if (ncmRaw.length < 8) ncmRaw = ncmRaw.padLeft(8, '0');

        // Normaliza CST ICMS (deve ser string de 2 ou 3 dígitos, padrão 102 para Simples)
        const String cstIcms = '102';

        nfceItens.add({
          "codigo": prodCompleto.codigo.toString(),
          "descricao": prodCompleto.nome,
          "ean": prodCompleto.gtin.isEmpty ? "SEM GTIN" : prodCompleto.gtin,
          "ncm": ncmRaw,
          "cfop": prodCompleto.cfop.isEmpty ? "5102" : prodCompleto.cfop,
          "unidade":
              prodCompleto.embalagem.isEmpty ? "UN" : prodCompleto.embalagem,
          "quantidade": qtde,
          "valor_unitario": valorFinalUnitario,
          "valor_total": valorFinalUnitario * qtde,
          "cest": prodCompleto.cest,
          "cst_icms": cstIcms,
          "aliq_icms": 0,
          "cst_pis": "07",
          "aliq_pis": 0,
          "cst_cofins": "07",
          "aliq_cofins": 0,
          "desconto": item.desconto ?? 0.0
        });
      }

      // Mapeamento automático de itens operacionais -> itens fiscais via ConciliacaoFiscalService
      nfceItens = await ConciliacaoFiscalService().mapearItensFiscais(nfceItens);

      // 4. Mapear Formas de Pagamento para Sefaz
      List<Map<String, dynamic>> nfcePagamentos = pagamentosFeitos.map((p) {
        int forma;
        switch (p.tp) {
          case 0:  forma = 1;  break; // Dinheiro (01)
          case 1:  forma = 1;  break; // A Prazo / Boleto - usa dinheiro como fallback
          case 2:  forma = 3;  break; // Cartão Crédito (03)
          case 3:  forma = 4;  break; // Cartão Débito (04)
          case 4:  forma = 17; break; // PIX (17 - código SEFAZ oficial)
          case 5:  forma = 99; break; // Outros / Voucher (99)
          default: forma = 1;  break; // Default Dinheiro
        }
        return {"forma": forma, "valor": p.valor};
      }).toList();

      // TRATAMENTO DO CPF INSERIDO PELO ATENDENTE:
      String cpfParaNota = "";
      if (_cpfNfceController.text.isNotEmpty) {
        cpfParaNota = _cpfNfceController.text.replaceAll(RegExp(r'[^0-9]'), '');
      } else if (clienteVenda != null && clienteVenda.cnpj_cpf.isNotEmpty) {
        cpfParaNota = clienteVenda.cnpj_cpf.replaceAll(RegExp(r'[^0-9]'), '');
      }

      // 5. Montar o Payload para o Mercado
      final payload = {
        "cnpj_emitente": empresa.cnpj!.replaceAll(RegExp(r'[^0-9]'), ''),
        "natureza_operacao": "VENDA A CONSUMIDOR",
        "serie": 1,
        "ambiente":
            2, // Homologação. Altere no painel para 1 quando for produção
        "emit_razao_social": empresa.titulo1 ?? "MERCADO",
        "emit_nome_fantasia": empresa.titulo1 ?? "MERCADO",
        "emit_ie": empresa.ie ?? "",
        "emit_crt": 1,
        "emit_cod_uf": 50,
        "emit_cod_mun_ibge": 5003801,
        "emit_endereco": {
          "logradouro": empresa.logradouro ?? "Sede",
          "numero": empresa.numero ?? "S/N",
          "bairro": empresa.bairro ?? "Centro",
          "municipio": empresa.municipio ?? "Cidade",
          "uf": empresa.uf ?? "MS",
          "cep": empresa.cep ?? "00000000",
          "codigo_municipio": 5003801
        },
        "cpf_cliente": cpfParaNota,
        "nome_cliente": clienteVenda?.nome ?? "",
        "itens": nfceItens,
        "pagamentos": nfcePagamentos
      };

      // Emitir
      final retorno = await NfceService.emitirNfce(token, payload);

      if (davCodigo != null && davCodigo > 0) {
        await DavService().marcarEmitido(davCodigo, retorno);
      }

      Fluttertoast.showToast(
          msg: "NFC-e Emitida com Sucesso!",
          backgroundColor: Colors.green[800],
          timeInSecForIosWeb: 3);
      return true;
    } catch (e) {
      print("Erro NFC-e: $e");
      Fluttertoast.showToast(
        msg:
            "Venda Finalizada!\nContudo, a NFC-e falhou: ${e.toString().replaceFirst('Exception: ', '')}",
        backgroundColor: Colors.red[800],
        textColor: Colors.white,
        toastLength: Toast.LENGTH_LONG,
        timeInSecForIosWeb: 6,
      );
      return false; // Retorna falso, mas a venda já está fechada e o ecrã fechará
    }
  }

  void navegarParaTelaAnterior() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context, false);
    }
  }

  int _getFormaPagtoId(String formaPagto) {
    switch (formaPagto.toLowerCase()) {
      case 'dinheiro':
        return 0;
      case 'pedido':
        return 1;
      case 'credito':
        return 2;
      case 'debito':
        return 3;
      case 'pix':
        return 4;
      case 'voucher':
        return 5;
      default:
        return 0;
    }
  }

  String _getNomePagamento(int tp) {
    switch (tp) {
      case 0:
        return "Dinheiro";
      case 1:
        return "A Prazo";
      case 2:
        return "Crédito";
      case 3:
        return "Débito";
      case 4:
        return "PIX";
      case 5:
        return "Voucher";
      default:
        return "Outro";
    }
  }

  IconData _getIconForType(int tp) {
    switch (tp) {
      case 0:
        return Icons.monetization_on;
      case 1:
        return Icons.person;
      case 2:
      case 3:
        return Icons.credit_card;
      case 4:
        return Icons.qr_code;
      case 5:
        return Icons.card_giftcard;
      default:
        return Icons.payment;
    }
  }

  List<String> _gerarSugestaoCedulas(double valorTroco) {
    List<String> resultado = [];
    int centavos = (valorTroco * 100).round();
    final Map<int, String> cedulas = {
      10000: "Nota de R\$ 100,00",
      5000: "Nota de R\$ 50,00",
      2000: "Nota de R\$ 20,00",
      1000: "Nota de R\$ 10,00",
      500: "Nota de R\$ 5,00",
      200: "Nota de R\$ 2,00",
      100: "Moeda de R\$ 1,00",
      50: "Moeda de R\$ 0,50",
      25: "Moeda de R\$ 0,25",
      10: "Moeda de R\$ 0,10",
      5: "Moeda de R\$ 0,05"
    };
    for (var valor in cedulas.keys) {
      if (centavos >= valor) {
        int qtd = centavos ~/ valor;
        centavos %= valor;
        resultado.add("$qtd x ${cedulas[valor]}");
      }
    }
    return resultado;
  }
}

// ... WIDGET SELEÇÃO DE CLIENTE MANTIDO IGUAL
class _ClienteSelectionDialog extends StatefulWidget {
  const _ClienteSelectionDialog();
  @override
  State<_ClienteSelectionDialog> createState() =>
      _ClienteSelectionDialogState();
}

class _ClienteSelectionDialogState extends State<_ClienteSelectionDialog> {
  late Future<List<Cliente>> _futureClientes;
  List<Cliente> _clientesFiltrados = [];
  List<Cliente> _clientesOriginais = [];
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _futureClientes = ClienteService.obterClientes();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filtrarClientes(String termo) {
    setState(() {
      if (termo.isEmpty) {
        _clientesFiltrados = _clientesOriginais;
      } else {
        _clientesFiltrados = _clientesOriginais
            .where((cliente) =>
                cliente.nome.toLowerCase().contains(termo.toLowerCase()) ||
                cliente.cnpj_cpf.contains(termo))
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Selecionar Cliente',
          style: TextStyle(fontWeight: FontWeight.bold)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      content: SizedBox(
        width: 500,
        height: 400,
        child: FutureBuilder<List<Cliente>>(
          future: _futureClientes,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                  child: Text('Erro: ${snapshot.error}',
                      style: const TextStyle(color: Colors.red)));
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return const Center(
                  child: Text('Nenhum cliente encontrado',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.grey)));
            }
            if (_clientesOriginais.isEmpty) {
              _clientesOriginais = snapshot.data!;
              _clientesFiltrados = snapshot.data!;
            }
            return Column(
              children: [
                TextField(
                  controller: _searchController,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16),
                  decoration: InputDecoration(
                    hintText: 'Buscar...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none),
                  ),
                  onChanged: _filtrarClientes,
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.separated(
                    itemCount: _clientesFiltrados.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final cli = _clientesFiltrados[index];
                      return ListTile(
                        leading: CircleAvatar(
                            backgroundColor: Colors.blue.shade50,
                            child: Icon(Icons.person,
                                color: Colors.blue.shade700)),
                        title: Text(cli.nome,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text("Limite: R\$ ${cli.limite}"),
                        onTap: () => Navigator.pop(context, cli),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar',
                style:
                    TextStyle(color: Colors.red, fontWeight: FontWeight.bold)))
      ],
    );
  }
}
