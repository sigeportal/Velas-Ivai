import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Models/empresa_model.dart';
import 'package:pdv_portal/Models/itens_model.dart';
import 'package:pdv_portal/Services/EmpresaService.dart';
import 'package:pdv_portal/Services/PrinterService.dart';
import 'package:pdv_portal/Services/PrinterServicePDF.dart';
import 'package:pdv_portal/Pages/Principal_page.dart';

class ReimpressaoCupomPage extends StatefulWidget {
  final List<Itens> itens;
  final int numeroPedido;
  final double totalValue;
  final String? cpfCliente;
  final String? nomeCliente;
  final List<Map<String, dynamic>>? pagamentos;
  final String? observacao;
  final String? prazoEntrega;
  final bool isOrcamento;

  const ReimpressaoCupomPage({
    Key? key,
    required this.itens,
    required this.numeroPedido,
    required this.totalValue,
    this.cpfCliente,
    this.nomeCliente,
    this.pagamentos,
    this.observacao,
    this.prazoEntrega,
    this.isOrcamento = false,
  }) : super(key: key);

  @override
  State<ReimpressaoCupomPage> createState() => _ReimpressaoCupomPageState();
}

class _ReimpressaoCupomPageState extends State<ReimpressaoCupomPage> {
  bool _isPrinting = false;
  bool _isPrintingA4 = false;
  bool _isVoltando = false;
  Empresa? _empresa;
  final FocusNode _focusNode = FocusNode();
  final NumberFormat _money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  bool get _isVendaAPrazo {
    if (widget.isOrcamento) return false;
    if (widget.pagamentos != null) {
      return widget.pagamentos!.any((p) {
        final tp = p['tp'];
        final tipo = (p['tipo'] ?? '').toString().toUpperCase();
        return tp == 1 ||
            tipo.contains('PRAZO') ||
            tipo.contains('CREDIARIO') ||
            tipo.contains('CONVENIO') ||
            tipo.contains('NOTA') ||
            tipo.contains('FATURA') ||
            tipo.contains('FIADO');
      });
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _carregarEmpresa();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  Future<void> _carregarEmpresa() async {
    try {
      final emp = await EmpresaService.fetchDadosEmpresa();
      if (mounted) setState(() => _empresa = emp);
    } catch (_) {}
  }

  Future<void> _imprimirA4PDF() async {
    if (_isPrintingA4) return;

    setState(() => _isPrintingA4 = true);

    try {
      await PrinterServicePDF.imprimirVendaA4(
        itens: widget.itens,
        numeroPedido: widget.numeroPedido,
        totalValue: widget.totalValue,
        cpfCliente: widget.cpfCliente,
        nomeCliente: widget.nomeCliente,
        pagamentos: widget.pagamentos,
        empresa: _empresa,
        observacao: widget.observacao,
        prazoEntrega: widget.prazoEntrega,
        isVendaAPrazo: _isVendaAPrazo,
        isOrcamento: widget.isOrcamento,
      );

      if (mounted) {
        Fluttertoast.showToast(
          msg: widget.isOrcamento
              ? "Orçamento em A4 gerado com sucesso!"
              : "Documento A4 gerado com sucesso!",
          backgroundColor: Colors.blue.shade800,
          textColor: Colors.white,
        );
      }
    } catch (e) {
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Erro ao gerar A4: $e",
          backgroundColor: Colors.red.shade800,
          textColor: Colors.white,
        );
      }
    } finally {
      if (mounted) setState(() => _isPrintingA4 = false);
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _voltarAoInicio() {
    if (_isVoltando) return;
    _isVoltando = true;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(true);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const PrincipalPage(
            paginas: Paginas.pedidosMobile,
          ),
        ),
      );
    }
  }

  // ignore: unused_element
  Future<void> _imprimirCupom() async {
    if (_isPrinting) return;

    setState(() {
      _isPrinting = true;
    });

    try {
      final success = await PrinterService.printOrder(
        itens: widget.itens,
        orderNumber: widget.numeroPedido,
        totalValue: widget.totalValue,
        cpfCliente: widget.cpfCliente,
        nomeCliente: widget.nomeCliente,
        pagamentos: widget.pagamentos,
        observacao: widget.observacao,
        prazoEntrega: widget.prazoEntrega,
        isOrcamento: widget.isOrcamento,
      );

      if (mounted) {
        setState(() {
          _isPrinting = false;
        });

        if (success) {
          Fluttertoast.showToast(
            msg: "Comprovante enviado para a impressora com sucesso!",
            toastLength: Toast.LENGTH_LONG,
            gravity: ToastGravity.BOTTOM,
            backgroundColor: Colors.green.shade800,
            textColor: Colors.white,
          );
        } else {
          Fluttertoast.showToast(
            msg: "Não foi possível imprimir. Verifique a impressora nas configurações.",
            toastLength: Toast.LENGTH_LONG,
            gravity: ToastGravity.BOTTOM,
            backgroundColor: Colors.orange.shade800,
            textColor: Colors.white,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isPrinting = false;
        });

        Fluttertoast.showToast(
          msg: "Erro na impressão: $e",
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.red.shade800,
          textColor: Colors.white,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        _voltarAoInicio();
        return false;
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): _voltarAoInicio,
          const SingleActivator(LogicalKeyboardKey.f1): _imprimirA4PDF,
          const SingleActivator(LogicalKeyboardKey.f2): _imprimirA4PDF,
          const SingleActivator(LogicalKeyboardKey.f12): _imprimirA4PDF,
          const SingleActivator(LogicalKeyboardKey.enter): _imprimirA4PDF,
          const SingleActivator(LogicalKeyboardKey.numpadEnter): _imprimirA4PDF,
        },
        child: Focus(
          focusNode: _focusNode,
          autofocus: true,
          child: Scaffold(
          backgroundColor: Colors.grey.shade100,
          appBar: AppBar(
            backgroundColor: widget.isOrcamento
                ? Colors.orange.shade800
                : Constants.secondaryColor,
            elevation: 1,
            title: Text(
              widget.isOrcamento
                  ? "Impressão de Orçamento"
                  : "Comprovante de Fechamento",
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              tooltip: 'Voltar ao Início (ESC)',
              onPressed: _voltarAoInicio,
            ),
          ),
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Ícone e Título de Sucesso
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: widget.isOrcamento
                              ? Colors.orange.shade50
                              : Colors.green.shade50,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: widget.isOrcamento
                                ? Colors.orange.shade300
                                : Colors.green.shade200,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          widget.isOrcamento
                              ? Icons.request_quote_rounded
                              : Icons.check_circle_rounded,
                          size: 48,
                          color: widget.isOrcamento
                              ? Colors.orange.shade800
                              : Colors.green.shade700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      widget.isOrcamento
                          ? "Orçamento Salvo com Sucesso!"
                          : "Venda Concluída com Sucesso!",
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.isOrcamento
                          ? "Deseja imprimir o comprovante deste orçamento?"
                          : "Deseja imprimir o comprovante da venda?",
                      style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),

                    // Card de Resumo da Venda
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(22.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Número da Venda / DAV / Orçamento
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  widget.isOrcamento
                                      ? "Orçamento Nº:"
                                      : "Venda / Pedido Nº:",
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade700,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: widget.isOrcamento
                                        ? Colors.orange.shade50
                                        : Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    "#${widget.numeroPedido.toString().padLeft(4, '0')}",
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: widget.isOrcamento
                                          ? Colors.orange.shade900
                                          : Constants.secondaryColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),

                            // Cliente (se houver)
                            if (widget.nomeCliente != null && widget.nomeCliente!.trim().isNotEmpty && widget.nomeCliente != 'CONSUMIDOR') ...[
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Cliente:",
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey.shade700,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    widget.nomeCliente!,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],

                            // CPF na nota (se houver)
                            if (widget.cpfCliente != null && widget.cpfCliente!.isNotEmpty) ...[
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "CPF / CNPJ:",
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey.shade700,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    widget.cpfCliente!,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],

                            // Total de Itens
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "Total de Itens:",
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade700,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  "${widget.itens.length} produto(s)",
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ),

                            // Formas de Pagamento em Destaque
                            if (widget.pagamentos != null && widget.pagamentos!.isNotEmpty) ...[
                              const Divider(height: 20),
                              Text(
                                "Formas de Pagamento:",
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              ...widget.pagamentos!.map((p) {
                                final tipo = p['tipo'] ?? 'Pagamento';
                                final valor = (p['valor'] is num)
                                    ? (p['valor'] as num).toDouble()
                                    : (double.tryParse(p['valor'].toString()) ?? 0.0);
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            _isVendaAPrazo && (p['tp'] == 1 || tipo.toString().toUpperCase().contains('PRAZO'))
                                                ? Icons.assignment_ind_rounded
                                                : Icons.check_circle_outline,
                                            size: 16,
                                            color: Colors.blue.shade700,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            tipo.toString(),
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        _money.format(valor),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],

                            // Prazo de Entrega e Observação do Pedido
                            if ((widget.prazoEntrega != null && widget.prazoEntrega!.trim().isNotEmpty) ||
                                (widget.observacao != null && widget.observacao!.trim().isNotEmpty)) ...[
                              const Divider(height: 20),
                              if (widget.prazoEntrega != null && widget.prazoEntrega!.trim().isNotEmpty) ...[
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      "Prazo de Entrega:",
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        widget.prazoEntrega!.trim(),
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                              ],
                              if (widget.observacao != null && widget.observacao!.trim().isNotEmpty)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "Observação:",
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        widget.observacao!.trim(),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],

                            // Aviso de Venda a Prazo
                            if (_isVendaAPrazo) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.amber.shade300),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_document, size: 18, color: Colors.amber.shade900),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        "Venda a Prazo: O cupom sairá com campo de assinatura do cliente.",
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.amber.shade900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            const Divider(height: 20),

                            // Valor Total
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  widget.isOrcamento
                                      ? "Total do Orçamento:"
                                      : "Valor Total:",
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                                Text(
                                  _money.format(widget.totalValue),
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: widget.isOrcamento
                                        ? Colors.orange.shade900
                                        : Colors.green.shade800,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Botões de Ação Responsivos (Mobile / Desktop)
                    LayoutBuilder(builder: (context, constraints) {
                      final isMobile = constraints.maxWidth < 480;

                      final btnNovoPedido = OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                          side: BorderSide(color: Colors.grey.shade400, width: 1.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: (_isPrinting || _isPrintingA4) ? null : _voltarAoInicio,
                        icon: const Icon(Icons.arrow_forward_rounded, color: Colors.black87, size: 18),
                        label: Text(
                          widget.isOrcamento ? "Voltar ao PDV (ESC)" : "Novo (ESC)",
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      );

                      final btnA4Pdf = ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E88E5),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                        onPressed: (_isPrinting || _isPrintingA4) ? null : _imprimirA4PDF,
                        icon: _isPrintingA4
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                        label: Text(
                          _isPrintingA4
                              ? "Gerando..."
                              : (widget.isOrcamento
                                  ? "A4 Orçamento (F2)"
                                  : "Imprimir A4 (F2)"),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );

                      if (isMobile) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            btnA4Pdf,
                            const SizedBox(height: 12),
                            btnNovoPedido,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(flex: 3, child: btnNovoPedido),
                          const SizedBox(width: 12),
                          Expanded(flex: 4, child: btnA4Pdf),
                        ],
                      );
                    }),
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
