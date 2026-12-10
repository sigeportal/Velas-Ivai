import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdv_portal/Models/empresa_model.dart';
import 'package:pdv_portal/Models/itens_model.dart';
import 'package:pdv_portal/Services/DashboardService.dart';
import 'package:pdv_portal/Utils/search_utils.dart';

/// Função que recebe bytes e gera um PDF
Future<void> printPdfFromBytes(List<int> bytes) async {
  await Printing.layoutPdf(
    onLayout: (PdfPageFormat format) async {
      final pdf = pw.Document();

      final content = String.fromCharCodes(bytes);

      pdf.addPage(
        pw.Page(
          pageFormat: format,
          build: (pw.Context context) {
            return pw.Center(
              child: pw.Text(
                content,
                style: pw.TextStyle(fontSize: 12),
              ),
            );
          },
        ),
      );

      return pdf.save();
    },
  );
}

class PrinterServicePDF {
  /// Imprime o Relatório de Vendas Analítico em Formato A4 (Impressora HP/Windows/PDF)
  static Future<bool> imprimirRelatorioVendasAnaliticasA4({
    required DateTime dataInicio,
    required DateTime dataFim,
    required DashboardEstatisticas stats,
    required List<dynamic> vendas,
    Empresa? empresa,
  }) async {
    final pdf = pw.Document();

    final dateFormat = DateFormat('dd/MM/yyyy');
    final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

    final empNome = empresa?.fantasia ?? empresa?.titulo1 ?? empresa?.razaoSocial ?? 'PDV PORTAL';
    final empCnpj = empresa?.cnpj ?? '';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        empNome.toUpperCase(),
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      if (empCnpj.isNotEmpty)
                        pw.Text('CNPJ: $empCnpj', style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'RELATÓRIO DE VENDAS ANALÍTICO',
                        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(
                        'Período: ${dateFormat.format(dataInicio)} a ${dateFormat.format(dataFim)}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Divider(thickness: 1.5),
              pw.SizedBox(height: 8),
            ],
          );
        },
        footer: (pw.Context context) {
          return pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 10),
            child: pw.Text(
              'Página ${context.pageNumber} de ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
          );
        },
        build: (pw.Context context) {
          return [
            // Resumo KPI Cards
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                color: PdfColors.grey100,
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  pw.Column(
                    children: [
                      pw.Text('TOTAL FATURADO', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 4),
                      pw.Text(currency.format(stats.totalFaturado), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('TICKET MÉDIO', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 4),
                      pw.Text(currency.format(stats.ticketMedio), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('MAIOR VENDA', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 4),
                      pw.Text(currency.format(stats.maiorVenda), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('QTD VENDAS', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 4),
                      pw.Text('${vendas.length}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),

            // Tabela de Vendas Analíticas
            pw.TableHelper.fromTextArray(
              headers: ['# Venda', 'Data / Hora', 'Cliente', 'Forma Pagto', 'Valor (R\$)'],
              data: vendas.map((item) {
                final map = item as Map<String, dynamic>;
                final cod = map['codigo'] ?? map['codigoVenda'] ?? map['id'] ?? '';
                final rawData = (map['data'] ?? map['dataEmissao'] ?? '').toString();
                final cliente = map['cliente'] ?? map['nomeCliente'] ?? 'Consumidor Final';
                final pagto = map['formaPagamento'] ?? map['pagamento'] ?? 'Dinheiro';
                final val = (map['valorTotal'] ?? map['valor'] ?? 0.0) as num;

                return [
                  '#$cod',
                  rawData,
                  cliente,
                  pagto,
                  currency.format(val),
                ];
              }).toList(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 10),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey800),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellAlignment: pw.Alignment.centerLeft,
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.centerRight,
              },
            ),
          ];
        },
      ),
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      final printerA4Name = prefs.getString('printer_usb_a4') ?? prefs.getString('printer_a4_name') ?? '';

      if (printerA4Name.isNotEmpty && !kIsWeb && Platform.isWindows) {
        final printers = await Printing.listPrinters();
        final selectedPrinter = printers.firstWhere(
          (p) => p.name.toLowerCase().contains(printerA4Name.toLowerCase()),
          orElse: () => printers.isNotEmpty ? printers.first : const Printer(url: ''),
        );

        if (selectedPrinter.url.isNotEmpty) {
          await Printing.directPrintPdf(
            printer: selectedPrinter,
            onLayout: (format) async => pdf.save(),
          );
          return true;
        }
      }
    } catch (_) {}

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
    );
    return true;
  }

  /// Imprime o Comprovante de Venda / Pedido Finalizado em Formato A4 (PDF / Impressora Windows / Web)
  static Future<bool> imprimirVendaA4({
    required List<Itens> itens,
    required int numeroPedido,
    required double totalValue,
    String? cpfCliente,
    String? nomeCliente,
    List<Map<String, dynamic>>? pagamentos,
    Empresa? empresa,
    double? desconto,
    String? vendedorNome,
    String? observacao,
    String? prazoEntrega,
    bool isVendaAPrazo = false,
    bool isOrcamento = false,
  }) async {
    final pdf = pw.Document();

    final dateFormat = DateFormat('dd/MM/yyyy HH:mm:ss');
    final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

    final empNome = empresa?.fantasia ?? empresa?.titulo1 ?? empresa?.razaoSocial ?? 'PDV PORTAL';
    final empCnpj = empresa?.cnpj ?? '';
    final empIe = empresa?.ie ?? '';
    final empEndereco = [
      if (empresa?.logradouro != null && empresa!.logradouro!.isNotEmpty)
        '${empresa.logradouro}, ${empresa.numero ?? "S/N"}'
      else if (empresa?.titulo2 != null && empresa!.titulo2!.isNotEmpty)
        empresa.titulo2!,
      if (empresa?.bairro != null && empresa!.bairro!.isNotEmpty) empresa.bairro!,
      if (empresa?.municipio != null && empresa!.municipio!.isNotEmpty)
        '${empresa.municipio} - ${empresa.uf ?? ""}',
    ].join(' - ');
    final empFone = empresa?.fone ?? '';

    final subtotal = itens.fold<double>(
        0.0, (acc, item) => acc + ((item.valor ?? 0.0) * (item.quantidade ?? 1.0)));
    final valorDesconto = (desconto != null && desconto > 0)
        ? desconto
        : (subtotal > totalValue ? (subtotal - totalValue) : 0.0);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        header: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(
                      color: isOrcamento ? PdfColors.orange400 : PdfColors.grey400,
                      width: 1),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 3,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            empNome.toUpperCase(),
                            style: pw.TextStyle(
                              fontSize: 14,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          if (empCnpj.isNotEmpty)
                            pw.Text('CNPJ: $empCnpj ${empIe.isNotEmpty ? " | IE: $empIe" : ""}',
                                style: const pw.TextStyle(fontSize: 9)),
                          if (empEndereco.isNotEmpty)
                            pw.Text('Endereço: $empEndereco',
                                style: const pw.TextStyle(fontSize: 8.5)),
                          if (empFone.isNotEmpty)
                            pw.Text('Telefone: $empFone',
                                style: const pw.TextStyle(fontSize: 8.5)),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Expanded(
                      flex: 2,
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(6),
                        decoration: pw.BoxDecoration(
                          color: isOrcamento ? PdfColors.orange50 : PdfColors.grey100,
                          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                          border: isOrcamento
                              ? pw.Border.all(color: PdfColors.orange300, width: 0.8)
                              : null,
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Text(
                              isOrcamento ? 'ORÇAMENTO DE VENDA' : 'PEDIDO / VENDA',
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: isOrcamento ? PdfColors.deepOrange900 : PdfColors.blueGrey800,
                              ),
                            ),
                            pw.Text(
                              'Nº ${numeroPedido.toString().padLeft(6, "0")}',
                              style: pw.TextStyle(
                                fontSize: 14,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.black,
                              ),
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Emissão: ${dateFormat.format(DateTime.now())}',
                              style: const pw.TextStyle(fontSize: 8),
                            ),
                            if (vendedorNome != null && vendedorNome.isNotEmpty)
                              pw.Text(
                                'Vendedor: $vendedorNome',
                                style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),

              // DADOS DO CLIENTE
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: const pw.BoxDecoration(
                  color: PdfColors.grey200,
                  borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.RichText(
                        text: pw.TextSpan(
                          children: [
                            pw.TextSpan(
                              text: 'CLIENTE: ',
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9.5),
                            ),
                            pw.TextSpan(
                              text: (nomeCliente != null && nomeCliente.isNotEmpty)
                                  ? nomeCliente.toUpperCase()
                                  : 'CONSUMIDOR NÃO IDENTIFICADO',
                              style: const pw.TextStyle(fontSize: 9.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                    pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(
                            text: 'CPF/CNPJ: ',
                            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9.5),
                          ),
                          pw.TextSpan(
                            text: (cpfCliente != null && cpfCliente.isNotEmpty)
                                ? cpfCliente
                                : 'NÃO INFORMADO',
                            style: const pw.TextStyle(fontSize: 9.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),
            ],
          );
        },
        footer: (pw.Context context) {
          return pw.Column(
            children: [
              pw.Divider(thickness: 0.5, color: PdfColors.grey400),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('PDV Portal - Sistema de Gestão e Automação Comercial',
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                  pw.Text(
                    'Página ${context.pageNumber} de ${context.pagesCount}',
                    style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
                  ),
                ],
              ),
            ],
          );
        },
        build: (pw.Context context) {
          int indexItem = 1;
          return [
            // TABELA DE ITENS
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              columnWidths: const {
                0: pw.FixedColumnWidth(24),  // #
                1: pw.FixedColumnWidth(48),  // Código
                2: pw.FlexColumnWidth(5),    // Descrição
                3: pw.FixedColumnWidth(36),  // Qtd
                4: pw.FixedColumnWidth(28),  // Un
                5: pw.FixedColumnWidth(60),  // Vlr Unit
                6: pw.FixedColumnWidth(50),  // Desc
                7: pw.FixedColumnWidth(65),  // Total
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.blueGrey50),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('#', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5), textAlign: pw.TextAlign.center),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('CÓD', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5), textAlign: pw.TextAlign.center),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('DESCRIÇÃO DO PRODUTO', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('QTD', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5), textAlign: pw.TextAlign.right),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('UN', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5), textAlign: pw.TextAlign.center),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('UNITÁRIO', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5), textAlign: pw.TextAlign.right),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('DESC', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5), textAlign: pw.TextAlign.right),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text('TOTAL', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5), textAlign: pw.TextAlign.right),
                    ),
                  ],
                ),
                ...itens.map((it) {
                  final idx = indexItem++;
                  final double qtd = it.quantidade ?? 1.0;
                  final double vUnit = it.valor ?? 0.0;
                  final double descItem = it.desconto ?? 0.0;
                  final double vTotal = (qtd * vUnit) - descItem;

                  String descCompleta = it.nome ?? 'Item $idx';
                  if (it.gradeProduto != null && (it.gradeProduto!.tamanho.isNotEmpty || it.gradeProduto!.cor.isNotEmpty)) {
                    final gradeTxt = [
                      if (it.gradeProduto!.tamanho.isNotEmpty)
                        'Tam: ${it.gradeProduto!.tamanho}',
                      if (it.gradeProduto!.cor.isNotEmpty)
                        'Cor: ${it.gradeProduto!.cor}',
                    ].join(' - ');
                    descCompleta += ' ($gradeTxt)';
                  }
                  if (it.obs != null && it.obs!.isNotEmpty) {
                    descCompleta += ' [${it.obs}]';
                  }

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: idx % 2 == 0 ? PdfColors.grey50 : PdfColors.white,
                    ),
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: pw.Text('$idx', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: pw.Text('${it.produto ?? it.codigo ?? 0}', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: pw.Text(descCompleta, style: const pw.TextStyle(fontSize: 8.5)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: pw.Text(
                          formatarQuantidade(qtd),
                          style: const pw.TextStyle(fontSize: 8),
                          textAlign: pw.TextAlign.right,
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: pw.Text(
                          (it.embalagem != null && it.embalagem!.trim().isNotEmpty)
                              ? it.embalagem!.trim().toUpperCase()
                              : 'UN',
                          style: const pw.TextStyle(fontSize: 8),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: pw.Text(currency.format(vUnit), style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: pw.Text(descItem > 0 ? currency.format(descItem) : '-', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: pw.Text(currency.format(vTotal), style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right),
                      ),
                    ],
                  );
                }).toList(),
              ],
            ),
            pw.SizedBox(height: 12),

            // QUADRO DE FORMAS DE PAGAMENTO E RESUMO FINANCEIRO
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // FORMAS DE PAGAMENTO
                pw.Expanded(
                  flex: 3,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('FORMAS DE PAGAMENTO', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                        pw.Divider(thickness: 0.5, color: PdfColors.grey300),
                        if (pagamentos != null && pagamentos.isNotEmpty)
                          ...pagamentos.map((pg) {
                            final descPg = (pg['tipo'] ?? pg['descricao'] ?? 'PAGAMENTO').toString().toUpperCase();
                            final valorPg = double.tryParse(pg['valor']?.toString() ?? '0') ?? 0.0;
                            return pw.Padding(
                              padding: const pw.EdgeInsets.symmetric(vertical: 2),
                              child: pw.Row(
                                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                                children: [
                                  pw.Text(descPg, style: const pw.TextStyle(fontSize: 8.5)),
                                  pw.Text(currency.format(valorPg), style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                                ],
                              ),
                            );
                          }).toList()
                        else
                          pw.Text('Conforme acordado', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 14),

                // TOTAIS
                pw.Expanded(
                  flex: 2,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey100,
                      border: pw.Border.all(color: PdfColors.grey400, width: 1),
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('Subtotal:', style: const pw.TextStyle(fontSize: 9)),
                            pw.Text(currency.format(subtotal), style: const pw.TextStyle(fontSize: 9)),
                          ],
                        ),
                        if (valorDesconto > 0) ...[
                          pw.SizedBox(height: 3),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('Descontos:', style: const pw.TextStyle(fontSize: 9, color: PdfColors.red700)),
                              pw.Text('- ${currency.format(valorDesconto)}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.red700)),
                            ],
                          ),
                        ],
                        pw.SizedBox(height: 4),
                        pw.Divider(thickness: 1, color: PdfColors.grey400),
                        pw.SizedBox(height: 2),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('TOTAL LÍQUIDO:', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                            pw.Text(currency.format(totalValue), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.blueGrey900)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // OBSERVAÇÕES E PRAZO DE ENTREGA DO PEDIDO
            if ((observacao != null && observacao.trim().isNotEmpty) ||
                (prazoEntrega != null && prazoEntrega.trim().isNotEmpty)) ...[
              pw.SizedBox(height: 12),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey50,
                  border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'OBSERVAÇÕES DO PEDIDO',
                      style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Divider(thickness: 0.5, color: PdfColors.grey300),
                    if (prazoEntrega != null && prazoEntrega.trim().isNotEmpty) ...[
                      pw.RichText(
                        text: pw.TextSpan(
                          children: [
                            pw.TextSpan(
                              text: 'Prazo de Entrega: ',
                              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                            ),
                            pw.TextSpan(
                              text: prazoEntrega.trim(),
                              style: const pw.TextStyle(fontSize: 8.5),
                            ),
                          ],
                        ),
                      ),
                      if (observacao != null && observacao.trim().isNotEmpty)
                        pw.SizedBox(height: 3),
                    ],
                    if (observacao != null && observacao.trim().isNotEmpty)
                      pw.Text(
                        observacao.trim(),
                        style: const pw.TextStyle(fontSize: 8.5),
                      ),
                  ],
                ),
              ),
            ],

            // CANHOTO / ASSINATURA EM VENDA A PRAZO
            if (isVendaAPrazo && !isOrcamento) ...[
              pw.SizedBox(height: 20),
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'TERMO DE CONFISSÃO E RECONHECIMENTO DE DÍVIDA:',
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Reconheço(emos) a exatidão desta conta e assumo(imos) a obrigação de pagar a importância líquida de ${currency.format(totalValue)} nas datas e prazos avençados com o emitente.',
                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey800),
                    ),
                    pw.SizedBox(height: 25),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Column(
                          children: [
                            pw.Container(width: 280, height: 1, color: PdfColors.black),
                            pw.SizedBox(height: 4),
                            pw.Text(
                              (nomeCliente != null && nomeCliente.isNotEmpty)
                                  ? '$nomeCliente ${cpfCliente != null ? "($cpfCliente)" : ""}'
                                  : 'Assinatura do Cliente / Comprador',
                              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (isOrcamento) ...[
              pw.SizedBox(height: 14),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.orange50,
                  border: pw.Border.all(color: PdfColors.orange300, width: 0.8),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      '*** ORÇAMENTO - NÃO É DOCUMENTO FISCAL - NÃO VALE COMO RECIBO ***',
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.deepOrange900,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Validade deste orçamento: 15 dias. Preços e disponibilidade de estoque sujeitos a confirmação no ato da compra.',
                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey800),
                    ),
                  ],
                ),
              ),
            ],
          ];
        },
      ),
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      final printerA4Name = prefs.getString('printer_usb_a4') ?? prefs.getString('printer_a4_name') ?? '';

      if (printerA4Name.isNotEmpty && !kIsWeb && Platform.isWindows) {
        final printers = await Printing.listPrinters();
        final selectedPrinter = printers.firstWhere(
          (p) => p.name.toLowerCase().contains(printerA4Name.toLowerCase()),
          orElse: () => printers.isNotEmpty ? printers.first : const Printer(url: ''),
        );

        if (selectedPrinter.url.isNotEmpty) {
          await Printing.directPrintPdf(
            printer: selectedPrinter,
            onLayout: (format) async => pdf.save(),
          );
          return true;
        }
      }
    } catch (_) {}

    await Printing.layoutPdf(
      onLayout: (format) async => pdf.save(),
      name: isOrcamento
          ? 'Orcamento_${numeroPedido.toString().padLeft(6, "0")}.pdf'
          : 'Pedido_${numeroPedido.toString().padLeft(6, "0")}.pdf',
    );
    return true;
  }
}
