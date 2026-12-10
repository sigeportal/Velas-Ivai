import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:pdv_portal/Services/PrinterService.dart';
import 'package:pdv_portal/Services/ZebraPrinterService.dart';

class PrinterConfigPage extends StatefulWidget {
  const PrinterConfigPage({Key? key}) : super(key: key);

  @override
  _PrinterConfigPageState createState() => _PrinterConfigPageState();
}

class _PrinterConfigPageState extends State<PrinterConfigPage> {
  // Caixa
  String _tipoCaixa = 'REDE'; // 'REDE' ou 'USB'
  final TextEditingController _ipCaixaController = TextEditingController();
  final TextEditingController _usbCaixaController = TextEditingController();

  // Secundária / Cozinha
  String _tipoCozinha = 'REDE';
  final TextEditingController _ipCozinhaController = TextEditingController();
  final TextEditingController _usbCozinhaController = TextEditingController();

  // Zebra Etiquetas
  String _tipoZebra = 'REDE';
  final TextEditingController _ipZebraController = TextEditingController();
  final TextEditingController _portaZebraController = TextEditingController(text: '9100');
  final TextEditingController _usbZebraController = TextEditingController();

  // Relatórios A4 (HP / Spooler / PDF)
  final TextEditingController _usbA4Controller = TextEditingController();

  // Estado geral
  bool _isLoading = true;
  List<String> _impressorasWindows = [];

  // Estados de teste
  bool _isTestingCaixa = false;
  bool _isTestingCozinha = false;
  bool _isTestingZebra = false;

  String? _testResultCaixa;
  String? _testResultCozinha;
  String? _testResultZebra;

  bool? _testSuccessCaixa;
  bool? _testSuccessCozinha;
  bool? _testSuccessZebra;

  @override
  void initState() {
    super.initState();
    _loadPrinterSettings();
    _detectarImpressorasWindows();
  }

  @override
  void dispose() {
    _ipCaixaController.dispose();
    _usbCaixaController.dispose();
    _ipCozinhaController.dispose();
    _usbCozinhaController.dispose();
    _ipZebraController.dispose();
    _portaZebraController.dispose();
    _usbZebraController.dispose();
    _usbA4Controller.dispose();
    super.dispose();
  }

  Future<void> _detectarImpressorasWindows() async {
    if (kIsWeb || !Platform.isWindows) return;
    try {
      final list = await ZebraPrinterService.getInstalledWindowsPrinters();
      if (mounted) {
        setState(() {
          _impressorasWindows = list;
          if (_usbCaixaController.text.isEmpty && list.isNotEmpty) {
            _usbCaixaController.text = list.first;
          }
          if (_usbCozinhaController.text.isEmpty && list.isNotEmpty) {
            _usbCozinhaController.text = list.first;
          }
          if (_usbZebraController.text.isEmpty && list.isNotEmpty) {
            // Prioriza impressora Zebra se encontrada no nome
            final zebraFound = list.firstWhere(
              (p) => p.toLowerCase().contains('zebra') || p.toLowerCase().contains('zdesigner'),
              orElse: () => list.first,
            );
            _usbZebraController.text = zebraFound;
          }
        });
      }
    } catch (_) {}
  }

  // Carrega as configurações salvas no dispositivo
  Future<void> _loadPrinterSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      // Caixa
      _tipoCaixa = prefs.getString('printer_tipo_caixa') ?? 'REDE';
      _ipCaixaController.text = prefs.getString('printer_ip_caixa') ?? '192.168.1.100';
      _usbCaixaController.text = prefs.getString('printer_usb_caixa') ?? '';

      // Secundária
      _tipoCozinha = prefs.getString('printer_tipo_cozinha') ?? 'REDE';
      _ipCozinhaController.text = prefs.getString('printer_ip_cozinha') ?? '192.168.1.109';
      _usbCozinhaController.text = prefs.getString('printer_usb_cozinha') ?? '';

      // Zebra
      _tipoZebra = prefs.getString('printer_tipo_zebra') ?? 'REDE';
      _ipZebraController.text = prefs.getString('printer_ip_zebra') ?? '192.168.1.200';
      _portaZebraController.text = prefs.getString('printer_porta_zebra') ?? '9100';
      _usbZebraController.text = prefs.getString('printer_usb_zebra') ?? '';

      // A4 Relatórios
      _usbA4Controller.text = prefs.getString('printer_usb_a4') ?? prefs.getString('printer_a4_name') ?? '';

      _isLoading = false;
    });
  }

  // Salva as configurações
  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();

    // Caixa
    await prefs.setString('printer_tipo_caixa', _tipoCaixa);
    await prefs.setString('printer_ip_caixa', _ipCaixaController.text.trim());
    await prefs.setString('printer_usb_caixa', _usbCaixaController.text.trim());

    // Secundária
    await prefs.setString('printer_tipo_cozinha', _tipoCozinha);
    await prefs.setString('printer_ip_cozinha', _ipCozinhaController.text.trim());
    await prefs.setString('printer_usb_cozinha', _usbCozinhaController.text.trim());

    // Zebra
    await prefs.setString('printer_tipo_zebra', _tipoZebra);
    await prefs.setString('printer_ip_zebra', _ipZebraController.text.trim());
    await prefs.setString('printer_porta_zebra', _portaZebraController.text.trim());
    await prefs.setString('printer_usb_zebra', _usbZebraController.text.trim());

    // A4 Relatórios
    await prefs.setString('printer_usb_a4', _usbA4Controller.text.trim());

    Fluttertoast.showToast(
      msg: "Configurações de impressoras salvas com sucesso!",
      backgroundColor: Colors.green.shade800,
    );
    Get.offAndToNamed('principal');
  }

  // Testa conexão com a impressora do caixa
  Future<void> _testPrinterCaixa() async {
    setState(() => _isTestingCaixa = true);

    try {
      if (_tipoCaixa == 'USB') {
        final printerName = _usbCaixaController.text.trim();
        if (printerName.isEmpty) {
          throw Exception('Selecione uma impressora USB instalada no Windows.');
        }
        // Teste de pulso / alinhamento ESC/POS
        final testBytes = [0x1B, 0x40, 0x1B, 0x61, 0x01, 0x54, 0x45, 0x53, 0x54, 0x45, 0x0A, 0x1D, 0x56, 0x00];
        await ZebraPrinterService.sendToWindowsSpooler(printerName, testBytes);
        setState(() {
          _testSuccessCaixa = true;
          _testResultCaixa = 'Comando enviado para $printerName via USB! ✓';
        });
      } else {
        final result = await PrinterService.testPrinterConnection(
          _ipCaixaController.text.trim(),
        );
        setState(() {
          _testSuccessCaixa = result['success'] as bool;
          _testResultCaixa = result['success']
              ? 'Impressora de Rede respondendo! ✓'
              : 'Erro: ${result['error']}';
        });
      }

      Fluttertoast.showToast(
        msg: _testResultCaixa ?? '',
        backgroundColor: _testSuccessCaixa == true ? Colors.green : Colors.red,
      );
    } catch (e) {
      setState(() {
        _testSuccessCaixa = false;
        _testResultCaixa = 'Erro: $e';
      });
      Fluttertoast.showToast(msg: 'Erro ao testar: $e', backgroundColor: Colors.red);
    } finally {
      setState(() => _isTestingCaixa = false);
    }
  }

  // Testa conexão com a impressora do setor secundário
  Future<void> _testPrinterCozinha() async {
    setState(() => _isTestingCozinha = true);

    try {
      if (_tipoCozinha == 'USB') {
        final printerName = _usbCozinhaController.text.trim();
        if (printerName.isEmpty) {
          throw Exception('Selecione uma impressora USB instalada no Windows.');
        }
        final testBytes = [0x1B, 0x40, 0x1B, 0x61, 0x01, 0x54, 0x45, 0x53, 0x54, 0x45, 0x0A, 0x1D, 0x56, 0x00];
        await ZebraPrinterService.sendToWindowsSpooler(printerName, testBytes);
        setState(() {
          _testSuccessCozinha = true;
          _testResultCozinha = 'Comando enviado para $printerName via USB! ✓';
        });
      } else {
        final result = await PrinterService.testPrinterConnection(
          _ipCozinhaController.text.trim(),
        );
        setState(() {
          _testSuccessCozinha = result['success'] as bool;
          _testResultCozinha = result['success']
              ? 'Impressora de Rede respondendo! ✓'
              : 'Erro: ${result['error']}';
        });
      }

      Fluttertoast.showToast(
        msg: _testResultCozinha ?? '',
        backgroundColor: _testSuccessCozinha == true ? Colors.green : Colors.red,
      );
    } catch (e) {
      setState(() {
        _testSuccessCozinha = false;
        _testResultCozinha = 'Erro: $e';
      });
      Fluttertoast.showToast(msg: 'Erro ao testar: $e', backgroundColor: Colors.red);
    } finally {
      setState(() => _isTestingCozinha = false);
    }
  }

  // Testa conexão com a impressora Zebra
  Future<void> _testPrinterZebra() async {
    setState(() => _isTestingZebra = true);

    try {
      final port = int.tryParse(_portaZebraController.text.trim()) ?? 9100;
      final result = await ZebraPrinterService.testZebraConnection(
        tipoConexao: _tipoZebra,
        ip: _ipZebraController.text.trim(),
        port: port,
        nomeImpressoraUsb: _usbZebraController.text.trim(),
      );

      setState(() {
        _testSuccessZebra = result['success'] as bool;
        _testResultZebra = result['success']
            ? (result['message'] ?? 'Etiqueta impressa com sucesso! ✓')
            : 'Erro: ${result['error']}';
      });

      Fluttertoast.showToast(
        msg: _testResultZebra ?? '',
        backgroundColor: _testSuccessZebra == true ? Colors.green : Colors.red,
      );
    } catch (e) {
      setState(() {
        _testSuccessZebra = false;
        _testResultZebra = 'Erro: $e';
      });
      Fluttertoast.showToast(msg: 'Erro ao testar Zebra: $e', backgroundColor: Colors.red);
    } finally {
      setState(() => _isTestingZebra = false);
    }
  }

  Future<void> _salvarZplTesteTxt() async {
    final String testZpl = '''
^XA
^PW440
^LL320
^LH10,10
^FO10,15^A0N,28,28^FDTESTE ZEBRA PDV NOVO^FS
^FO10,50^A0N,20,20^FDSTATUS: CONECTADO COM SUCESSO^FS
^FO10,80^BY2,2,60^BCN,60,Y,N,N^FD7891234567890^FS
^FO10,180^A0N,30,30^FDR\$ 99,90^FS
^XZ
''';

    final result = await ZebraPrinterService.saveZplToTxtFile(
      testZpl,
      customFileName: 'etiqueta_zebra_teste.txt',
    );

    if (result['success'] == true) {
      Fluttertoast.showToast(
        msg: "ZPL de Teste salvo em: ${result['path']}",
        backgroundColor: Colors.green.shade800,
        toastLength: Toast.LENGTH_LONG,
      );
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.description, color: Colors.blue.shade800),
              const SizedBox(width: 8),
              const Text('ZPL de Teste Exportado'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('O arquivo ZPL de teste foi salvo em:'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: SelectableText(
                  result['path'] ?? '',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'monospace', fontSize: 12),
                ),
              ),
              const SizedBox(height: 12),
              const Text('Você pode abrir este arquivo no Bloco de Notas ou enviá-lo diretamente para sua impressora Zebra para testes.', style: TextStyle(fontSize: 13, color: Colors.grey)),
            ],
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade800,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } else {
      Fluttertoast.showToast(
        msg: result['message'] ?? 'Erro ao salvar TXT',
        backgroundColor: Colors.red.shade800,
      );
    }
  }

  Widget _buildPrinterCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required String tipoConexao,
    required ValueChanged<String> onTipoChanged,
    required TextEditingController ipController,
    required TextEditingController usbController,
    TextEditingController? portController,
    required VoidCallback onTest,
    VoidCallback? onSaveTxt,
    required bool isTesting,
    String? testResult,
    bool? testSuccess,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // CABEÇALHO DO CARD
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: Colors.red.shade800, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // SELETOR DE CONEXÃO (REDE TCP/IP VS USB SPOOLER)
          Row(
            children: [
              const Text(
                'Interface:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(width: 12),
              ChoiceChip(
                label: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.wifi, size: 16),
                    SizedBox(width: 6),
                    Text('Rede (TCP/IP)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ],
                ),
                selected: tipoConexao == 'REDE',
                selectedColor: Colors.red.shade700,
                labelStyle: TextStyle(color: tipoConexao == 'REDE' ? Colors.white : Colors.black87),
                onSelected: (val) {
                  if (val) onTipoChanged('REDE');
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.usb, size: 16),
                    SizedBox(width: 6),
                    Text('USB / Windows Spooler', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ],
                ),
                selected: tipoConexao == 'USB',
                selectedColor: Colors.red.shade700,
                labelStyle: TextStyle(color: tipoConexao == 'USB' ? Colors.white : Colors.black87),
                onSelected: (val) {
                  if (val) onTipoChanged('USB');
                },
              ),
            ],
          ),
          const SizedBox(height: 14),

          // CAMPOS DE ENTRADA CONFORME A INTERFACE SELECIONADA
          if (tipoConexao == 'REDE')
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: ipController,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      labelText: 'Endereço IP da Impressora',
                      prefixIcon: Icon(Icons.router),
                      hintText: 'Ex: 192.168.1.100',
                      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                ),
                if (portController != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: TextFormField(
                      controller: portController,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: 'Porta TCP',
                        prefixIcon: Icon(Icons.numbers),
                        hintText: '9100',
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                    ),
                  ),
                ],
              ],
            )
          else ...[
            // DROPDOWN / TEXTO PARA IMPRESSORA USB NO WINDOWS
            if (_impressorasWindows.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                value: _impressorasWindows.contains(usbController.text)
                    ? usbController.text
                    : null,
                items: _impressorasWindows.map((printer) {
                  return DropdownMenuItem(
                    value: printer,
                    child: Text(printer, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => usbController.text = val);
                  }
                },
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: 'Selecione a Impressora Instalada (Windows)',
                  prefixIcon: const Icon(Icons.print),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Recarregar impressoras do sistema',
                    onPressed: _detectarImpressorasWindows,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextFormField(
              controller: usbController,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Nome do Driver / Compartilhamento de Rede UNC',
                prefixIcon: Icon(Icons.settings_input_composite),
                hintText: 'Ex: POS-80, \\\\NOME-PC\\mp4200-th, \\\\192.168.1.50\\zebra1',
                helperText: 'Aceita impressoras USB locais, drivers Windows ou compartilhamentos de rede UNC (\\\\servidor\\impressora)',
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
          ],

          const SizedBox(height: 14),

          // BOTÃO DE TESTE DE IMPRESSÃO
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isTesting ? null : onTest,
                  icon: isTesting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.print_outlined, size: 18),
                  label: Text(
                    isTesting ? 'Testando...' : 'Testar $title',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: testSuccess == true
                        ? Colors.green.shade700
                        : testSuccess == false
                            ? Colors.red.shade700
                            : Colors.grey.shade800,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              if (onSaveTxt != null) ...[
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: onSaveTxt,
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('Salvar TXT',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.blue.shade900,
                    side: BorderSide(color: Colors.blue.shade300),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ],
          ),

          if (testResult != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                testResult,
                style: TextStyle(
                  color: testSuccess == true ? Colors.green.shade800 : Colors.red.shade800,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.red.shade800,
        foregroundColor: Colors.white,
        title: const Text(
          'Configurar Impressoras',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.red.shade800,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: _saveSettings,
            icon: const Icon(Icons.save_rounded, size: 18),
            label: const Text('Salvar', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // --- 1. IMPRESSORA DO CAIXA ---
                      _buildPrinterCard(
                        title: 'Impressora do Caixa (Extrato / Cupom Fiscal)',
                        subtitle: 'Emissão de extratos de venda, DAVs e fechamento de caixa',
                        icon: Icons.point_of_sale_rounded,
                        tipoConexao: _tipoCaixa,
                        onTipoChanged: (val) => setState(() => _tipoCaixa = val),
                        ipController: _ipCaixaController,
                        usbController: _usbCaixaController,
                        onTest: _testPrinterCaixa,
                        isTesting: _isTestingCaixa,
                        testResult: _testResultCaixa,
                        testSuccess: _testSuccessCaixa,
                      ),

                      // --- 2. IMPRESSORA SECUNDÁRIA ---
                      _buildPrinterCard(
                        title: 'Impressora Secundária (Açougue / Padaria / Cozinha)',
                        subtitle: 'Impressão de pedidos para os setores de preparo e produção',
                        icon: Icons.kitchen_rounded,
                        tipoConexao: _tipoCozinha,
                        onTipoChanged: (val) => setState(() => _tipoCozinha = val),
                        ipController: _ipCozinhaController,
                        usbController: _usbCozinhaController,
                        onTest: _testPrinterCozinha,
                        isTesting: _isTestingCozinha,
                        testResult: _testResultCozinha,
                        testSuccess: _testSuccessCozinha,
                      ),

                      // --- 3. IMPRESSORA ZEBRA (ETIQUETAS) ---
                      _buildPrinterCard(
                        title: 'Impressora de Etiquetas Zebra (ZPL)',
                        subtitle: 'Impressão de etiquetas de código de barras e gôndola para conferência e recepção',
                        icon: Icons.qr_code_2_rounded,
                        tipoConexao: _tipoZebra,
                        onTipoChanged: (val) => setState(() => _tipoZebra = val),
                        ipController: _ipZebraController,
                        portController: _portaZebraController,
                        usbController: _usbZebraController,
                        onTest: _testPrinterZebra,
                        onSaveTxt: _salvarZplTesteTxt,
                        isTesting: _isTestingZebra,
                        testResult: _testResultZebra,
                        testSuccess: _testSuccessZebra,
                      ),

                      // --- 4. IMPRESSORA DE RELATÓRIOS A4 (HP / SPOOLER / PDF) ---
                      _buildPrinterCard(
                        title: 'Impressora de Relatórios A4 (HP / Spooler / PDF)',
                        subtitle: 'Impressão de relatórios gerenciais e vendas analíticas em formato de folha A4',
                        icon: Icons.print_rounded,
                        tipoConexao: 'USB',
                        onTipoChanged: (_) {},
                        ipController: TextEditingController(),
                        usbController: _usbA4Controller,
                        onTest: () {
                          Fluttertoast.showToast(
                            msg: _usbA4Controller.text.trim().isEmpty
                                ? "Selecione ou informe uma impressora A4 (ex: HP LaserJet)."
                                : "Impressora A4 configurada: ${_usbA4Controller.text.trim()}",
                            backgroundColor: Colors.blue.shade800,
                          );
                        },
                        isTesting: false,
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
