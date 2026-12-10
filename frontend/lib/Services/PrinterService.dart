import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:pdv_portal/Models/itens_model.dart';
import 'package:pdv_portal/Models/empresa_model.dart';
import 'package:pdv_portal/Services/EmpresaService.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'PrinterServicePDF.dart';
import 'package:pdv_portal/Services/ZebraPrinterService.dart';
import 'package:pdv_portal/Utils/search_utils.dart';

class PrinterService {
  static const int _printerPort = 9100;
  static const Duration _connectionTimeout = Duration(seconds: 4);

  // --- FORMATAÇÃO MANUAL ---
  static String _formatarMoedaManual(double valor) {
    String temp = valor.toStringAsFixed(2);
    temp = temp.replaceAll('.', ',');
    return "R\$ $temp";
  }

  // --- REMOVE ACENTOS PARA ESC/POS ---
  static String _semAcentos(String str) {
    if (str.isEmpty) return "";
    var comAcento =
        'ÀÁÂÃÄÅàáâãäåÒÓÔÕÕÖØòóôõöøÈÉÊËèéêëðÇçÐÌÍÎÏìíîïÙÚÛÜùúûüÑñŠšŸÿýŽž';
    var semAcento =
        'AAAAAAaaaaaaOOOOOOOooooooEEEEeeeeeCcDIIIIiiiiUUUUuuuuNnSsYyyZz';

    for (int i = 0; i < comAcento.length; i++) {
      str = str.replaceAll(comAcento[i], semAcento[i]);
    }
    return str;
  }

  // --- LÓGICA DE ORDENAÇÃO DE EXTRAS ---
  static List<Map<String, dynamic>> _getExtrasOrdenados(Itens item) {
    List<Map<String, dynamic>> extras = [];
    if (item.complementos != null) {
      for (var c in item.complementos!) {
        extras
            .add({'nome': c.nome, 'qtd': c.quantidade, 'tipo': 'complemento'});
      }
    }
    if (item.opcoesNiveis != null) {
      for (var op in item.opcoesNiveis!) {
        extras.add({'nome': op.nome, 'qtd': op.quantidade, 'tipo': 'opcao'});
      }
    }

    final prioridades = [
      'TAMANHO',
      'TAM',
      'UNIDADE',
      'UN',
      'UNID',
      'PEQUENO',
      'MEDIO',
      'MÉDIO',
      'GRANDE',
      'GIGANTE',
      'FAMILIA',
      ' P ',
      ' M ',
      ' G ',
      ' GG ',
      '(P)',
      '(M)',
      '(G)',
      '(GG)',
      ' P',
      ' M',
      ' G',
      ' GG'
    ];

    bool isPrioridade(String nome) {
      String n = _semAcentos(nome.toUpperCase());
      if (['P', 'M', 'G', 'GG'].contains(n)) return true;
      for (var p in prioridades) {
        if (n.contains(p)) return true;
      }
      return false;
    }

    extras.sort((a, b) {
      bool aPri = isPrioridade(a['nome'] ?? '');
      bool bPri = isPrioridade(b['nome'] ?? '');
      if (aPri && !bPri) return -1;
      if (!aPri && bPri) return 1;
      return 0;
    });

    return extras;
  }

  // Método central de impressão adaptado para Mercado
  static Future<bool> _sendBytesUniversal(
    List<int> bytes, {
    String tipo = 'REDE',
    String? ip,
    String? usbName,
  }) async {
    if (kIsWeb) {
      printPdfFromBytes(Uint8List.fromList(bytes));
      return true;
    }

    final String targetName = (usbName != null && usbName.trim().isNotEmpty)
        ? usbName.trim()
        : (ip != null ? ip.trim() : '');

    // Se for caminho compartilhado de rede (UNC ex: \\nome-pc\mp4200 ou \\192.168.1.50\impressora) ou USB/Spooler
    if (targetName.startsWith('\\\\') ||
        (ip != null && ip.startsWith('\\\\')) ||
        tipo.toUpperCase() == 'USB' ||
        tipo.toUpperCase() == 'SPOOLER') {
      if (targetName.isEmpty) {
        debugPrint(
            'PrinterService: Nome/Caminho da impressora não configurado.');
        return false;
      }
      return await ZebraPrinterService.sendToWindowsSpooler(targetName, bytes);
    } else {
      if (ip == null || ip.trim().isEmpty) {
        debugPrint('PrinterService: IP da impressora não configurado.');
        return false;
      }
      final socket =
          await Socket.connect(ip, _printerPort, timeout: _connectionTimeout);
      socket.add(Uint8List.fromList(bytes));
      await socket.flush();
      await socket.close();
      return true;
    }
  }

  static Future<img.Image?> _generateQrCodeImage(String data,
      {int size = 320}) async {
    try {
      final qrValidationResult = QrValidator.validate(
        data: data,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
      );
      if (qrValidationResult.status != QrValidationStatus.valid ||
          qrValidationResult.qrCode == null) {
        return null;
      }
      final painter = QrPainter.withQr(
        qr: qrValidationResult.qrCode!,
        color: const Color(0xFF000000),
        emptyColor: const Color(0xFFFFFFFF),
        gapless: true,
      );
      final picRecorder = ui.PictureRecorder();
      final canvas = Canvas(picRecorder);
      painter.paint(canvas, ui.Size(size.toDouble(), size.toDouble()));
      final pic = picRecorder.endRecording();
      final imgUi = await pic.toImage(size, size);
      final byteData = await imgUi.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;
      final pngBytes = byteData.buffer.asUint8List();
      return img.decodePng(pngBytes);
    } catch (e) {
      debugPrint('Erro ao gerar imagem QR Code: $e');
      return null;
    }
  }

  /// Imprime o QR Code PIX formatado em impressora térmica de 80mm
  static Future<bool> printPixQrCode({
    required double valor,
    required String copiaECola,
    String? txid,
    String? nomeCliente,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final tipoCaixa = prefs.getString('printer_tipo_caixa') ??
          prefs.getString('printer_caixa_tipo') ??
          'REDE';
      final ipCaixa = prefs.getString('printer_ip_caixa') ??
          prefs.getString('printer_caixa_ip') ??
          '';
      final usbCaixa = prefs.getString('printer_usb_caixa') ??
          prefs.getString('printer_caixa_usb') ??
          '';

      final profile = await CapabilityProfile.load();
      final generator = Generator(PaperSize.mm80, profile);
      List<int> bytes = [];

      bytes += generator.setGlobalFont(PosFontType.fontA);
      bytes += generator.reset();

      // Cabeçalho da Empresa
      Empresa? emp;
      try {
        emp = await EmpresaService.fetchDadosEmpresa();
      } catch (_) {}

      bytes += generator.text(
        _semAcentos(
            emp?.fantasia ?? emp?.titulo1 ?? emp?.razaoSocial ?? 'PDV PORTAL'),
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      );
      bytes += generator.text(
        'PAGAMENTO VIA PIX',
        styles: const PosStyles(align: PosAlign.center, bold: true),
      );
      bytes += generator.feed(1);

      bytes += generator.text(
        'VALOR: ${_formatarMoedaManual(valor)}',
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      );
      if (nomeCliente != null && nomeCliente.isNotEmpty) {
        bytes += generator.text(
          'CLIENTE: ${_semAcentos(nomeCliente)}',
          styles: const PosStyles(align: PosAlign.center),
        );
      }
      if (txid != null && txid.isNotEmpty) {
        bytes += generator.text(
          'TxID: $txid',
          styles: const PosStyles(align: PosAlign.center),
        );
      }
      bytes += generator.feed(1);

      // QR Code Bitmap Raster (funciona em 100% das impressoras térmicas e spoolers)
      if (copiaECola.isNotEmpty) {
        final qrImg = await _generateQrCodeImage(copiaECola, size: 320);
        if (qrImg != null) {
          bytes += generator.imageRaster(qrImg, align: PosAlign.center);
        } else {
          bytes += generator.qrcode(copiaECola, size: QRSize.size6);
        }
      }
      bytes += generator.feed(1);
      bytes += generator.text(
        'Aponte a camera do celular para pagar',
        styles: const PosStyles(align: PosAlign.center),
      );
      bytes += generator.feed(2);
      bytes += generator.cut();

      return await _sendBytesUniversal(
        bytes,
        tipo: tipoCaixa,
        ip: ipCaixa,
        usbName: usbCaixa,
      );
    } catch (e) {
      debugPrint('Erro ao imprimir QR Code PIX: $e');
      return false;
    }
  }

  static Future<bool> printOrder({
    required List<Itens> itens,
    required int orderNumber,
    required double totalValue,
    bool isParaLevar = false,
    String? cpfCliente,
    String? nomeCliente,
    List<Map<String, dynamic>>? pagamentos,
    double? troco,
    double? desconto,
    String? observacao,
    String? prazoEntrega,
    bool isOrcamento = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final tipoCaixa = prefs.getString('printer_tipo_caixa') ?? 'REDE';
    final ipCaixa = prefs.getString('printer_ip_caixa') ?? '';
    final usbCaixa = prefs.getString('printer_usb_caixa') ?? '';

    final tipoSecundario = prefs.getString('printer_tipo_cozinha') ?? 'REDE';
    final ipSecundario = prefs.getString('printer_ip_cozinha') ?? '';
    final usbSecundario = prefs.getString('printer_usb_cozinha') ?? '';

    Empresa dadosEmpresa = await EmpresaService.fetchDadosEmpresa();
    CapabilityProfile profile = await CapabilityProfile.load();

    bool temProducaoSecundaria =
        itens.any((item) => item.isPastel! || item.isBebida!);
    List<Itens> itensProducao = [];

    if (temProducaoSecundaria) {
      itensProducao =
          itens.where((item) => item.isPastel! || item.isBebida!).toList();
    }

    // Se estiver no Web / PWA móvel, utiliza o serviço de PDF formatado (A4/Cupom)
    // para evitar imprimir comandos de controle ESC/POS (@ $ a1 E !) na tela
    if (kIsWeb) {
      return await PrinterServicePDF.imprimirVendaA4(
        itens: itens,
        numeroPedido: orderNumber,
        totalValue: totalValue,
        cpfCliente: cpfCliente,
        nomeCliente: nomeCliente,
        pagamentos: pagamentos,
        empresa: dadosEmpresa,
        desconto: desconto,
        observacao: observacao,
        prazoEntrega: prazoEntrega,
        isOrcamento: isOrcamento,
      );
    }

    bool sucesso = false;

    // 1. IMPRESSORA CAIXA (CUPOM PADRÃO MERCADO OU ORÇAMENTO)
    try {
      List<int> bytes = await _generateReceiptBytes(
        itens,
        orderNumber,
        totalValue,
        profile,
        dadosEmpresa,
        cpfCliente,
        nomeCliente: nomeCliente,
        pagamentos: pagamentos,
        troco: troco,
        desconto: desconto,
        observacao: observacao,
        prazoEntrega: prazoEntrega,
        isOrcamento: isOrcamento,
      );

      sucesso = await _sendBytesUniversal(
        bytes,
        tipo: tipoCaixa,
        ip: ipCaixa,
        usbName: usbCaixa,
      );
    } catch (e) {
      debugPrint("Erro Caixa: $e");
    }

    // 2. IMPRESSORA SECUNDÁRIA (AÇOUGUE / PADARIA / PRODUÇÃO)
    if (itensProducao.isNotEmpty) {
      try {
        List<int> bytes = await _generateSecondarySectorBytes(
            itensProducao, orderNumber, profile,
            tituloSetor: "SETOR DE PRODUCAO / PREPARO");

        await _sendBytesUniversal(
          bytes,
          tipo: tipoSecundario,
          ip: ipSecundario,
          usbName: usbSecundario,
        );
      } catch (e) {
        debugPrint("Erro Setor Secundário: $e");
      }
    }

    return sucesso;
  }

  /// Impressão do Comprovante / Extrato Resumido de Fechamento de Caixa
  static Future<bool> printFechamentoCaixa({
    required Map<String, dynamic> dadosResumo,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final tipoCaixa = prefs.getString('printer_tipo_caixa') ?? 'REDE';
    final ipCaixa = prefs.getString('printer_ip_caixa') ?? '';
    final usbCaixa = prefs.getString('printer_usb_caixa') ?? '';

    Empresa dadosEmpresa = await EmpresaService.fetchDadosEmpresa();
    CapabilityProfile profile = await CapabilityProfile.load();

    try {
      List<int> bytes = await _generateFechamentoCaixaBytes(
        dadosResumo,
        profile,
        dadosEmpresa,
      );

      return await _sendBytesUniversal(
        bytes,
        tipo: tipoCaixa,
        ip: ipCaixa,
        usbName: usbCaixa,
      );
    } catch (e) {
      debugPrint("Erro Impressao Fechamento Caixa: $e");
      return false;
    }
  }

  static Future<List<int>> _generateFechamentoCaixaBytes(
    Map<String, dynamic> dados,
    CapabilityProfile profile,
    Empresa empresa,
  ) async {
    final generator = Generator(PaperSize.mm80, profile);
    List<int> bytes = [];
    bytes += generator.reset();

    // Cabeçalho Empresa
    bytes += generator.text(
        _semAcentos(empresa.titulo1?.toUpperCase() ?? 'MERCADO'),
        styles: const PosStyles(
            align: PosAlign.center,
            bold: true,
            height: PosTextSize.size2,
            width: PosTextSize.size1));

    if (empresa.cnpj != null && empresa.cnpj!.isNotEmpty) {
      bytes += generator.text("CNPJ: ${empresa.cnpj}",
          styles: const PosStyles(align: PosAlign.center));
    }

    bytes += generator.text(_linhaDivisoria(ch: '='));
    bytes += generator.text('FECHAMENTO DE CAIXA',
        styles: const PosStyles(align: PosAlign.center, bold: true));
    bytes += generator.text(_linhaDivisoria(ch: '='));

    final caixaNum = dados['caixa'] ?? 1;
    final pdvNum = dados['pdv'] ?? 1;
    final operador = _semAcentos((dados['operador'] ?? 'OPERADOR').toString());
    final dataAbertura = dados['dataAbertura'] ?? '';
    final horaAbertura = dados['horaAbertura'] ?? '';

    bytes += generator.text(
        _duasColunas('CAIXA / PDV:', '#$caixaNum / PDV $pdvNum'),
        styles: const PosStyles(bold: true));
    bytes += generator.text(_duasColunas('OPERADOR:', operador));
    bytes += generator
        .text(_duasColunas('ABERTURA:', '$dataAbertura $horaAbertura'));
    bytes += generator.text(_duasColunas('FECHAMENTO:',
        DateFormat('dd/MM/yyyy HH:mm:ss').format(DateTime.now())));

    bytes += generator.text(_linhaDivisoria(ch: '-'));
    bytes += generator.text('RESUMO FINANCEIRO DAS OPERACOES',
        styles: const PosStyles(bold: true));
    bytes += generator.text(_linhaDivisoria(ch: '.'));

    double saldoInicial = (dados['saldoInicial'] as num?)?.toDouble() ?? 0.0;
    double totalEntradas = (dados['totalEntradas'] as num?)?.toDouble() ?? 0.0;
    double totalSaidas = (dados['totalSaidas'] as num?)?.toDouble() ?? 0.0;
    double vendasDinheiro =
        (dados['vendasDinheiro'] as num?)?.toDouble() ?? 0.0;
    double vendasCredito = (dados['vendasCredito'] as num?)?.toDouble() ?? 0.0;
    double vendasDebito = (dados['vendasDebito'] as num?)?.toDouble() ?? 0.0;
    double vendasPix = (dados['vendasPix'] as num?)?.toDouble() ?? 0.0;
    double vendasPrazo = (dados['vendasPrazo'] as num?)?.toDouble() ?? 0.0;
    double saldoGaveta = (dados['saldoGaveta'] as num?)?.toDouble() ?? 0.0;
    double faturamentoTotal =
        (dados['faturamentoTotal'] as num?)?.toDouble() ?? 0.0;

    bytes += generator.text(_duasColunas('(+) SALDO INICIAL (ABERTURA)',
        _formatarMoedaManual(saldoInicial).replaceAll('R\$ ', '')));
    bytes += generator.text(_duasColunas('(+) SUPRIMENTOS (ENTRADAS)',
        _formatarMoedaManual(totalEntradas).replaceAll('R\$ ', '')));
    bytes += generator.text(_duasColunas('(-) SANGRIAS (RETIRADAS)',
        _formatarMoedaManual(totalSaidas).replaceAll('R\$ ', '')));

    bytes += generator.text(_linhaDivisoria(ch: '-'));
    bytes += generator.text('VENDAS POR FORMA DE PAGAMENTO',
        styles: const PosStyles(bold: true));
    bytes += generator.text(_linhaDivisoria(ch: '.'));

    bytes += generator.text(_duasColunas('DINHEIRO (ESPECIE)',
        _formatarMoedaManual(vendasDinheiro).replaceAll('R\$ ', '')));
    bytes += generator.text(_duasColunas('CARTAO DE CREDITO',
        _formatarMoedaManual(vendasCredito).replaceAll('R\$ ', '')));
    bytes += generator.text(_duasColunas('CARTAO DE DEBITO',
        _formatarMoedaManual(vendasDebito).replaceAll('R\$ ', '')));
    bytes += generator.text(_duasColunas('PIX / TRANSFERENCIA',
        _formatarMoedaManual(vendasPix).replaceAll('R\$ ', '')));
    bytes += generator.text(_duasColunas('A PRAZO / CREDIARIO',
        _formatarMoedaManual(vendasPrazo).replaceAll('R\$ ', '')));

    bytes += generator.text(_linhaDivisoria(ch: '-'));
    bytes += generator.text(
        _duasColunas('FATURAMENTO TOTAL R\$',
            _formatarMoedaManual(faturamentoTotal).replaceAll('R\$ ', '')),
        styles: const PosStyles(bold: true));

    bytes += generator.feed(1);
    bytes += generator.text(
        _duasColunas('(=) SALDO FINAL GAVETA R\$',
            _formatarMoedaManual(saldoGaveta).replaceAll('R\$ ', '')),
        styles: const PosStyles(
            bold: true, height: PosTextSize.size2, width: PosTextSize.size1));
    bytes += generator.text(_linhaDivisoria(ch: '='));

    // Assinaturas
    bytes += generator.feed(2);
    bytes += generator.text('__________________________________________',
        styles: const PosStyles(align: PosAlign.center));
    bytes += generator.text(operador,
        styles: const PosStyles(align: PosAlign.center, bold: true));
    bytes += generator.text('OPERADOR DO CAIXA',
        styles: const PosStyles(
            align: PosAlign.center, fontType: PosFontType.fontB));

    bytes += generator.feed(2);
    bytes += generator.text('__________________________________________',
        styles: const PosStyles(align: PosAlign.center));
    bytes += generator.text('SUPERVISOR / GERENCIA',
        styles: const PosStyles(align: PosAlign.center, bold: true));
    bytes += generator.text('CONFERIDO E FECHADO',
        styles: const PosStyles(
            align: PosAlign.center, fontType: PosFontType.fontB));

    bytes += generator.feed(2);
    bytes += generator.cut();

    return bytes;
  }

  static const int _colunas80mm = 42;

  static String _linhaDivisoria({String ch = '-', int colunas = _colunas80mm}) {
    return ch * colunas;
  }

  static String _duasColunas(String esquerda, String direita,
      {int colunas = _colunas80mm}) {
    esquerda = _semAcentos(esquerda);
    direita = _semAcentos(direita);
    int espacos = colunas - esquerda.length - direita.length;
    if (espacos < 1) {
      int maxEsq = colunas - direita.length - 1;
      if (maxEsq > 0 && esquerda.length > maxEsq) {
        esquerda = esquerda.substring(0, maxEsq);
      }
      espacos = 1;
    }
    return esquerda + (' ' * espacos) + direita;
  }

  static List<String> _formatarItemLinha(
    String qtd,
    String desc,
    String total, {
    int colunas = _colunas80mm,
  }) {
    final qtdLimpa = _semAcentos(qtd);
    final minPad = qtdLimpa.length >= 4 ? qtdLimpa.length + 1 : 4;
    qtd = qtdLimpa.padRight(minPad);
    total = _semAcentos(total).padLeft(9);
    desc = _semAcentos(desc);

    int maxDesc = colunas - qtd.length - total.length;
    if (maxDesc < 8) maxDesc = 8;
    List<String> linhas = [];

    if (desc.length <= maxDesc) {
      String meio = desc.padRight(maxDesc);
      linhas.add('$qtd$meio$total');
    } else {
      String parte1 = desc.substring(0, maxDesc);
      String parte2 = desc.substring(maxDesc);
      linhas.add('$qtd$parte1');
      final maxParte2 = colunas - minPad - total.length;
      if (maxParte2 > 0 && parte2.length > maxParte2) {
        parte2 = parte2.substring(0, maxParte2);
      }
      String indent = ' ' * minPad;
      int espacos2 = colunas - indent.length - parte2.length - total.length;
      if (espacos2 < 1) espacos2 = 1;
      linhas.add('$indent$parte2${' ' * espacos2}$total');
    }
    return linhas;
  }

  // --- GERADOR CUPOM CLIENTE (PADRÃO SUPERMERCADO/EXTRATO) ---
  static Future<List<int>> _generateReceiptBytes(
    List<Itens> itens,
    int orderNumber,
    double totalValue,
    CapabilityProfile profile,
    Empresa empresa,
    String? cpfCliente, {
    String? nomeCliente,
    List<Map<String, dynamic>>? pagamentos,
    double? troco,
    double? desconto,
    String? observacao,
    String? prazoEntrega,
    bool isOrcamento = false,
  }) async {
    final generator = Generator(PaperSize.mm80, profile);
    List<int> bytes = [];
    bytes += generator.reset();

    // Cabeçalho da Empresa
    bytes += generator.text(
        _semAcentos(empresa.titulo1?.toUpperCase() ?? 'MERCADO'),
        styles: const PosStyles(
            align: PosAlign.center,
            bold: true,
            height: PosTextSize.size2,
            width: PosTextSize.size1));

    if (empresa.cnpj != null && empresa.cnpj!.isNotEmpty) {
      bytes += generator.text("CNPJ: ${empresa.cnpj}",
          styles: const PosStyles(align: PosAlign.center));
    }

    String endereco = _semAcentos(empresa.logradouro ?? '');
    if (empresa.numero != null && empresa.numero!.isNotEmpty)
      endereco += ", ${empresa.numero}";
    if (empresa.municipio != null && empresa.municipio!.isNotEmpty)
      endereco += " - ${empresa.municipio}";

    if (endereco.isNotEmpty) {
      bytes += generator.text(endereco,
          styles: const PosStyles(align: PosAlign.center));
    }

    bytes += generator.text(_linhaDivisoria(ch: '='));
    bytes += generator.text(isOrcamento ? 'ORCAMENTO DE VENDA' : 'EXTRATO DE VENDA',
        styles: const PosStyles(align: PosAlign.center, bold: true));
    bytes += generator.text(
        _duasColunas(
            isOrcamento ? 'ORCAMENTO Nº' : 'PEDIDO / VENDA', '#${orderNumber.toString().padLeft(4, '0')}'),
        styles: const PosStyles(bold: true));
    if (isOrcamento) {
      bytes += generator.text('NAO E DOCUMENTO FISCAL',
          styles: const PosStyles(align: PosAlign.center, bold: true));
    }
    bytes += generator.text(_linhaDivisoria(ch: '='));

    // Cabeçalho dos Itens
    bytes += generator.text(_duasColunas('QTD  DESC', 'TOTAL'),
        styles: const PosStyles(bold: true));
    bytes += generator.text(_linhaDivisoria(ch: '.'));

    double contagemTotalDeItens = 0.0;

    for (var item in itens) {
      double qtd = item.quantidade ?? 1;
      contagemTotalDeItens += qtd;

      double valorTotalItem = (item.valor ?? 0);
      if (item.complementos != null) {
        for (var c in item.complementos!)
          valorTotalItem += (c.valor * c.quantidade);
      }
      if (item.opcoesNiveis != null) {
        for (var op in item.opcoesNiveis!)
          valorTotalItem += (op.valorAdicional * op.quantidade);
      }
      double totalLinha = (valorTotalItem * qtd) - (item.desconto ?? 0.0);
      if (totalLinha < 0) totalLinha = 0.0;

      String nomeItem = _semAcentos(item.nome ?? '');
      String valorStr = _formatarMoedaManual(totalLinha).replaceAll('R\$ ', '');

      final linhasFormatadas =
          _formatarItemLinha('${formatarQuantidade(qtd)}x', nomeItem, valorStr);
      for (var linha in linhasFormatadas) {
        bytes += generator.text(linha);
      }

      List<Map<String, dynamic>> extras = _getExtrasOrdenados(item);
      for (var extra in extras) {
        bytes += generator.text(
            "   + ${extra['qtd']}x ${_semAcentos(extra['nome'])}",
            styles: const PosStyles(fontType: PosFontType.fontB));
      }
    }

    bytes += generator.text(_linhaDivisoria(ch: '-'));

    // Rodapé de Valores e Quantidades
    bytes += generator.text(
        _duasColunas('QTD. TOTAL DE ITENS', formatarQuantidade(contagemTotalDeItens)),
        styles: const PosStyles(bold: true));

    if (desconto != null && desconto > 0) {
      bytes += generator.text(_duasColunas('DESCONTO R\$',
          _formatarMoedaManual(desconto).replaceAll('R\$ ', '')));
    }

    bytes += generator.feed(1);

    bytes += generator.text(
        _duasColunas('VALOR TOTAL R\$',
            _formatarMoedaManual(totalValue).replaceAll('R\$ ', '')),
        styles: const PosStyles(
            bold: true, height: PosTextSize.size2, width: PosTextSize.size1));

    // --- SEÇÃO DE FORMAS DE PAGAMENTO EM DESTAQUE ---
    bytes += generator.text(_linhaDivisoria(ch: '-'));
    bytes += generator.text('FORMA DE PAGAMENTO                VALOR R\$',
        styles: const PosStyles(bold: true));
    bytes += generator.text(_linhaDivisoria(ch: '.'));

    bool isVendaAPrazo = false;

    if (pagamentos != null && pagamentos.isNotEmpty) {
      for (var p in pagamentos) {
        String tipo =
            _semAcentos((p['tipo'] ?? 'PAGAMENTO').toString().toUpperCase());
        double valor = (p['valor'] is num)
            ? (p['valor'] as num).toDouble()
            : (double.tryParse(p['valor'].toString()) ?? 0.0);
        int tp = (p['tp'] is num)
            ? (p['tp'] as num).toInt()
            : (int.tryParse(p['tp'].toString()) ?? 0);

        if (tp == 1 ||
            tipo.contains('PRAZO') ||
            tipo.contains('CREDIARIO') ||
            tipo.contains('CONVENIO') ||
            tipo.contains('NOTA') ||
            tipo.contains('FATURA') ||
            tipo.contains('FIADO')) {
          isVendaAPrazo = true;
        }

        String valorStr = _formatarMoedaManual(valor).replaceAll('R\$ ', '');
        bytes += generator.text(_duasColunas(tipo, valorStr),
            styles: const PosStyles(bold: true));

        // Detalhe de duplicata/parcela se houver
        final dup = p['duplicata']?.toString() ?? '';
        if (dup.isNotEmpty && dup != '1-1/1') {
          bytes += generator.text('   Parcela: $dup',
              styles: const PosStyles(fontType: PosFontType.fontB));
        }
      }
    } else {
      bytes += generator.text(
          _duasColunas('VALOR RECEBIDO',
              _formatarMoedaManual(totalValue).replaceAll('R\$ ', '')),
          styles: const PosStyles(bold: true));
    }

    if (troco != null && troco > 0) {
      bytes += generator.text(_duasColunas(
          'TROCO R\$', _formatarMoedaManual(troco).replaceAll('R\$ ', '')));
    }

    bytes += generator.text(_linhaDivisoria(ch: '-'));

    // Identificação do Cliente
    String clienteExibicao =
        _semAcentos(nomeCliente?.trim().toUpperCase() ?? '');
    if (clienteExibicao.isNotEmpty && clienteExibicao != 'CONSUMIDOR') {
      bytes += generator.text("CLIENTE: $clienteExibicao",
          styles: const PosStyles(bold: true));
      if (cpfCliente != null && cpfCliente.isNotEmpty) {
        bytes += generator.text("CPF/CNPJ: $cpfCliente");
      }
    } else if (cpfCliente != null && cpfCliente.isNotEmpty) {
      bytes += generator.text("CONSUMIDOR CPF: $cpfCliente",
          styles: const PosStyles(align: PosAlign.center, bold: true));
    } else {
      bytes += generator.text("CONSUMIDOR NAO IDENTIFICADO",
          styles: const PosStyles(align: PosAlign.center));
    }

    if ((prazoEntrega != null && prazoEntrega.trim().isNotEmpty) ||
        (observacao != null && observacao.trim().isNotEmpty)) {
      bytes += generator.text(_linhaDivisoria(ch: '-'));
      if (prazoEntrega != null && prazoEntrega.trim().isNotEmpty) {
        bytes += generator.text(
            'PRAZO ENTREGA: ${_semAcentos(prazoEntrega.trim())}',
            styles: const PosStyles(bold: true));
      }
      if (observacao != null && observacao.trim().isNotEmpty) {
        bytes += generator.text('OBS: ${_semAcentos(observacao.trim())}',
            styles: const PosStyles(bold: true));
      }
    }

    // --- CAMPO DE ASSINATURA PARA VENDA A PRAZO ---
    if (isVendaAPrazo && !isOrcamento) {
      bytes += generator.feed(1);
      bytes += generator.text(_linhaDivisoria(ch: '-'));
      bytes += generator.text('COMPROVANTE DE VENDA A PRAZO',
          styles: const PosStyles(align: PosAlign.center, bold: true));
      bytes += generator.text('Reconheco e pagarei a divida aqui descrita:',
          styles: const PosStyles(
              align: PosAlign.center, fontType: PosFontType.fontB));
      bytes += generator.feed(2);

      // Linha contínua para assinatura
      bytes += generator.text('__________________________________________',
          styles: const PosStyles(align: PosAlign.center, bold: true));

      // Nome do cliente abaixo da linha
      String nomeParaAssinatura = clienteExibicao.isNotEmpty
          ? clienteExibicao
          : 'ASSINATURA DO CLIENTE';
      bytes += generator.text(nomeParaAssinatura,
          styles: const PosStyles(align: PosAlign.center, bold: true));

      if (cpfCliente != null && cpfCliente.trim().isNotEmpty) {
        bytes += generator.text("CPF/CNPJ: $cpfCliente",
            styles: const PosStyles(
                align: PosAlign.center, fontType: PosFontType.fontB));
      }
      bytes += generator.text(_linhaDivisoria(ch: '-'));
    }

    if (isOrcamento) {
      bytes += generator.feed(1);
      bytes += generator.text(_linhaDivisoria(ch: '='));
      bytes += generator.text('VALIDADE DO ORCAMENTO: 15 DIAS',
          styles: const PosStyles(align: PosAlign.center, bold: true));
      bytes += generator.text('NAO E COMPROVANTE DE PAGAMENTO',
          styles: const PosStyles(align: PosAlign.center));
      bytes += generator.text(_linhaDivisoria(ch: '='));
    }

    bytes += generator.feed(1);
    bytes += generator.text(
        "Emissao: ${DateFormat('dd/MM/yyyy HH:mm:ss').format(DateTime.now())}",
        styles: const PosStyles(
            align: PosAlign.center, fontType: PosFontType.fontB));
    bytes += generator.text(
        isOrcamento ? 'Orcamento emitido com sucesso!' : 'Obrigado pela preferencia!',
        styles: const PosStyles(align: PosAlign.center));
    bytes += generator.feed(2);
    bytes += generator.cut();

    return bytes;
  }

  // --- VIA SETOR SECUNDÁRIO (Açougue / Padaria) ---
  static Future<List<int>> _generateSecondarySectorBytes(
      List<Itens> itens, int orderNumber, CapabilityProfile profile,
      {String tituloSetor = "PRODUCAO"}) async {
    final generator = Generator(PaperSize.mm80, profile);
    List<int> bytes = [];
    bytes += generator.reset();

    bytes += generator.feed(1);
    bytes += generator.text('*** VIA PRODUCAO ***',
        styles: const PosStyles(align: PosAlign.center, bold: true));
    bytes += generator.text(_semAcentos(tituloSetor),
        styles: const PosStyles(
            align: PosAlign.center,
            bold: true,
            height: PosTextSize.size2,
            width: PosTextSize.size2,
            reverse: true));

    bytes += generator.feed(1);
    bytes += generator.text(
        'VENDA NUM: ${orderNumber.toString().padLeft(4, '0')}',
        styles: const PosStyles(
            align: PosAlign.center,
            height: PosTextSize.size2,
            width: PosTextSize.size2,
            bold: true));

    bytes += generator.text(
        DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now()),
        styles: const PosStyles(align: PosAlign.center));
    bytes += generator.text(_linhaDivisoria(ch: '='));

    for (var item in itens) {
      double qtd = item.quantidade ?? 1;
      String nomeItem = _semAcentos(item.nome?.toUpperCase() ?? "");

      bytes += generator.text('${formatarQuantidade(qtd)}x $nomeItem',
          styles: const PosStyles(
              height: PosTextSize.size2, width: PosTextSize.size1, bold: true));

      List<Map<String, dynamic>> extras = _getExtrasOrdenados(item);
      for (var extra in extras) {
        bytes += generator.text(
            "  [+] ${extra['qtd']}x ${_semAcentos(extra['nome'])}",
            styles: const PosStyles(bold: true));
      }

      if (item.obs != null && item.obs!.isNotEmpty) {
        bytes += generator.text("  OBS: ${_semAcentos(item.obs!)}",
            styles: const PosStyles(bold: true, reverse: true));
      }
      bytes += generator.hr(ch: '-');
    }

    bytes += generator.feed(3);
    bytes += generator.cut();

    return bytes;
  }

  // MÉTODOS DE TESTE MANTIDOS E INALTERADOS
  static Future<Map<String, dynamic>> testPrinterConnection(
      String printerIp) async {
    try {
      if (printerIp.isEmpty) {
        return {
          'success': false,
          'message': 'IP não configurado',
          'error': 'Por favor, configure um IP válido'
        };
      }

      final socket = await Socket.connect(printerIp, _printerPort,
          timeout: _connectionTimeout);

      try {
        final testCommand = [0x1B, 0x40];
        socket.add(testCommand);
        await socket.flush();
      } catch (e) {
        print("Erro ao enviar comando de teste: $e");
      }

      await socket.close();

      return {
        'success': true,
        'message': 'Impressora encontrada e respondendo',
        'error': null,
        'ip': printerIp
      };
    } on SocketException catch (e) {
      String errorMessage = 'Erro desconhecido';

      if (e.osError?.message.contains('Connection refused') ?? false) {
        errorMessage =
            'Conexão recusada - Impressora offline ou porta incorreta';
      } else if (e.osError?.message.contains('Host unreachable') ?? false) {
        errorMessage =
            'Host não alcançável - IP incorreto ou impressora desligada';
      } else if (e.osError?.message.contains('Connection timed out') ?? false) {
        errorMessage = 'Timeout - Impressora não responde no tempo limite';
      } else if (e.message.contains('Failed to lookup')) {
        errorMessage = 'IP inválido ou não resolvível';
      } else {
        errorMessage = e.message;
      }

      return {
        'success': false,
        'message': 'Falha na comunicação',
        'error': errorMessage,
        'ip': printerIp
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Erro ao conectar',
        'error': e.toString(),
        'ip': printerIp
      };
    }
  }

  static Future<Map<String, Map<String, dynamic>>> testAllPrinters() async {
    final prefs = await SharedPreferences.getInstance();
    final ipCaixa = prefs.getString('printer_ip_caixa') ?? '';
    final ipCozinha = prefs.getString('printer_ip_cozinha') ?? '';

    final resultCaixa = await testPrinterConnection(ipCaixa);
    final resultCozinha = await testPrinterConnection(ipCozinha);

    return {
      'caixa': resultCaixa,
      'cozinha': resultCozinha,
    };
  }
}
