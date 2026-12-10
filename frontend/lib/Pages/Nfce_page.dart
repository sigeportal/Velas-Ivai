import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart';
import '../Utils/dio_client.dart';

import 'package:printing/printing.dart';
import 'package:file_saver/file_saver.dart';

import '../Constants.dart';
import '../Controller/Config.Controller.dart';
import '../Models/nfce_model.dart';
import '../Services/EmpresaService.dart';
import '../Services/NfceService.dart';
import 'DavsPendentesNfce_page.dart';
import 'RelatoriosNfce_page.dart';

class NfcePage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const NfcePage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<NfcePage> createState() => _NfcePageState();
}

class _NfcePageState extends State<NfcePage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _buscaController = TextEditingController();

  List<NfceModel> _notas = [];
  bool _carregando = false;
  String? _tokenLogado;

  /// Obtém a cor primária configurada no sistema
  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _autenticarECarregar();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    _buscaController.dispose();
    super.dispose();
  }

  /// Realiza a autenticação na API fiscal e inicia o carregamento das notas
  Future<void> _autenticarECarregar() async {
    setState(() => _carregando = true);
    try {
      final empresa = await EmpresaService.fetchDadosEmpresa();
      if (empresa.cnpj == null || empresa.cnpj!.isEmpty) {
        throw Exception("CNPJ da Empresa não está configurado.");
      }
      _tokenLogado = await NfceService.login(empresa.cnpj!);
      await _carregarNotas();
    } catch (e) {
      _mostrarErro(e.toString());
      setState(() => _carregando = false);
    }
  }

  /// Carrega a lista das últimas 50 notas fiscais emitidas
  Future<void> _carregarNotas() async {
    if (_tokenLogado == null) return;

    setState(() => _carregando = true);
    try {
      final listaRaw = await NfceService.listarNfce(_tokenLogado!, limit: 50);
      setState(() {
        _notas = listaRaw.map((e) => NfceModel.fromJson(e)).toList();
      });
    } catch (e) {
      _mostrarErro(e.toString());
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  /// Busca uma NFC-e específica pela sua chave de 44 dígitos na rota /nfce/{chave}
  Future<void> _buscarNotaPorChave(String chave) async {
    if (_tokenLogado == null) return;

    final chaveLimpa = chave.replaceAll(RegExp(r'[^0-9]'), '');
    if (chaveLimpa.length != 44) {
      _mostrarErro("A chave da NFC-e deve conter exatamente 44 dígitos.");
      return;
    }

    setState(() => _carregando = true);
    try {
      // Utilizamos o Dio diretamente aqui para a rota específica de busca por chave,
      // aproveitando a base URL padrão do sistema.
      final dio = await DioClient.createDio(
          baseUrl:
              'https://servidor-nota-fiscal-434040955537.southamerica-east1.run.app',
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          extraHeaders: {
            'Authorization': 'Bearer $_tokenLogado',
          });

      final response = await dio.get('/v1/nfce/$chaveLimpa');

      if (response.statusCode == 200 && response.data != null) {
        Map<String, dynamic>? dadosNota;

        // Deserialização segura lidando com possíveis envelopamentos de resposta ("data": {...})
        if (response.data is Map<String, dynamic>) {
          final resMap = response.data as Map<String, dynamic>;
          if (resMap.containsKey('data')) {
            dadosNota = resMap['data'] as Map<String, dynamic>?;
          } else {
            dadosNota = resMap;
          }
        }

        if (dadosNota != null) {
          final notaMapeada = NfceModel.fromJson(dadosNota);
          setState(() {
            _notas = [notaMapeada];
          });
        } else {
          throw Exception("Resposta do servidor não contém dados da nota.");
        }
      } else {
        throw Exception("NFC-e não encontrada no servidor.");
      }
    } catch (e) {
      String msgErro = e.toString();
      // Tratamento elegante para erros 404 (Not Found)
      if (e is DioException && e.response?.statusCode == 404) {
        msgErro = "NFC-e não encontrada com a chave informada.";
      }
      _mostrarErro(msgErro);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  /// Acionado a cada caractere digitado na busca
  void _onBuscaChanged(String value) {
    final chaveLimpa = value.replaceAll(RegExp(r'[^0-9]'), '');
    // Gatilho inteligente: Ao atingir 44 dígitos (leitor de código de barras), busca automaticamente
    if (chaveLimpa.length == 44) {
      _buscarNotaPorChave(chaveLimpa);
    } else if (chaveLimpa.isEmpty && _notas.length <= 1) {
      // Se a barra ficar vazia, recarrega a lista original
      _carregarNotas();
    }
  }

  /// Limpa o campo de busca e restaura o estado original da lista
  void _limparBusca() {
    _buscaController.clear();
    _carregarNotas();
  }

  /// Descarrega e partilha o DANFE em formato PDF (Integração Printing)
  Future<void> _transferirPdf(NfceModel nota) async {
    _mostrarProcessando('A transferir DANFE...');
    try {
      final bytes = await NfceService.obterDanfe(_tokenLogado!, nota.chave);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      // Partilha e visualização nativa na Web e Mobile
      await Printing.sharePdf(
          bytes: Uint8List.fromList(bytes),
          filename: 'DANFE_${nota.chave}.pdf');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      _mostrarErro(e.toString());
    }
  }

  /// Descarrega o ficheiro XML (Otimizado com FileSaver para Web e Desktop)
  Future<void> _transferirXml(NfceModel nota) async {
    _mostrarProcessando('A transferir XML...');
    try {
      final xmlString = await NfceService.obterXml(_tokenLogado!, nota.chave);
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      final Uint8List xmlBytes = Uint8List.fromList(utf8.encode(xmlString));

      // Guardar o ficheiro forçando o MimeType adequado para Web
      await FileSaver.instance.saveFile(
        name: 'NFCE_${nota.chave}',
        bytes: xmlBytes,
        ext: 'xml',
        mimeType: MimeType.custom,
        customMimeType: 'application/xml',
      );

      _mostrarSucesso('XML transferido com sucesso!');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      _mostrarErro(e.toString());
    }
  }

  /// Exibe o modal de cancelamento de NFC-e
  Future<void> _modalCancelar(NfceModel nota) async {
    final TextEditingController justificativaCtrl = TextEditingController();

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancelar NFC-e',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Atenção: Deseja realmente cancelar a nota com o protocolo ${nota.protocolo}?',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: justificativaCtrl,
              decoration: InputDecoration(
                labelText: 'Justificativa (Mín. 15 caracteres)',
                alignLabelWithHint: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              maxLines: 3,
            )
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            onPressed: () {
              if (justificativaCtrl.text.trim().length < 15) {
                _mostrarErro(
                    "A justificativa de cancelamento deve ter pelo menos 15 caracteres.");
                return;
              }
              Navigator.pop(context, true);
            },
            child: const Text('Confirmar Cancelamento',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    _mostrarProcessando('A processar cancelamento...');
    try {
      await NfceService.cancelarNfce(_tokenLogado!, nota.chave, nota.protocolo,
          justificativaCtrl.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      _mostrarSucesso('Nota fiscal cancelada com sucesso.');
      _carregarNotas();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      _mostrarErro(e.toString());
    }
  }

  // ===========================================================================
  // FEEDBACKS VISUAIS (SNACKBARS)
  // ===========================================================================
  void _mostrarErro(String mensagem) {
    final texto = mensagem.replaceFirst('Exception: ', '');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.red[800],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
                child: Text(texto,
                    style: const TextStyle(fontWeight: FontWeight.w500))),
          ],
        ),
      ),
    );
  }

  void _mostrarSucesso(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.green[800],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
                child: Text(mensagem,
                    style: const TextStyle(fontWeight: FontWeight.w500))),
          ],
        ),
      ),
    );
  }

  void _mostrarProcessando(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.blue[800],
        duration: const Duration(days: 1),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        content: Row(
          children: [
            const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2)),
            const SizedBox(width: 16),
            Expanded(
                child: Text(mensagem,
                    style: const TextStyle(fontWeight: FontWeight.w500))),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // WIDGETS DE INTERFACE
  // ===========================================================================
  Widget _buildCustomHeader() {
    final primaryColor = _getPrimaryColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.menu, color: Colors.black87),
                tooltip: 'Menu Principal',
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  if (widget.onOpenDrawer != null) {
                    widget.onOpenDrawer!();
                  } else {
                    Scaffold.of(context).openDrawer();
                  }
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.receipt_long_rounded,
                        color: primaryColor, size: 24),
                    const SizedBox(width: 10),
                    const Text("Gestão de NFC-e & Emissões",
                        style: TextStyle(
                            color: Colors.black87,
                            fontWeight: FontWeight.bold,
                            fontSize: 18)),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.refresh, color: Colors.grey[700]),
                tooltip: 'Atualizar Lista',
                onPressed: () {
                  _buscaController.clear();
                  _carregarNotas();
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          TabBar(
            controller: _tabController,
            labelColor: primaryColor,
            unselectedLabelColor: Colors.grey.shade700,
            indicatorColor: primaryColor,
            indicatorWeight: 3,
            tabs: const [
              Tab(
                child: Text('Consulta de NFC-e',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              Tab(
                child: Text('Relatório NFC-e',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              Tab(
                child: Text('DAVs Pendentes',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              _buildCustomHeader(),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Aba 1: Consulta de NFC-e
                    Column(
                      children: [
                        _buildSearchBar(),
                        _buildLista(),
                      ],
                    ),
                    // Aba 2: Relatório de NFC-e
                    const RelatoriosNfcePage(),
                    // Aba 3: DAVs Pendentes NFC-e
                    DavsPendentesNfcePage(onOpenDrawer: widget.onOpenDrawer),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    final primaryColor = _getPrimaryColor();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: TextField(
        controller: _buscaController,
        onChanged: _onBuscaChanged,
        onSubmitted: (value) => _buscarNotaPorChave(value),
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.search,
        inputFormatters: [
          FilteringTextInputFormatter
              .digitsOnly, // Limita visualmente e via teclado a apenas números
          LengthLimitingTextInputFormatter(
              44), // Trava no limite máximo da SEFAZ (44 dígitos)
        ],
        style: const TextStyle(
            fontWeight: FontWeight.w600, fontSize: 15, color: Colors.black87),
        decoration: InputDecoration(
          prefixIcon: Icon(Icons.search, color: primaryColor),
          hintText: 'Pesquisar NFC-e por chave (44 dígitos)...',
          hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_buscaController.text.isNotEmpty)
                IconButton(
                  tooltip: 'Limpar busca',
                  icon: const Icon(Icons.close, color: Colors.grey, size: 20),
                  onPressed: _limparBusca,
                ),
              Container(
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  tooltip: 'Pesquisar',
                  icon: Icon(Icons.arrow_forward_rounded,
                      color: primaryColor, size: 20),
                  onPressed: () =>
                      _buscarNotaPorChave(_buscaController.text.trim()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLista() {
    final primaryColor = _getPrimaryColor();
    final NumberFormat currencyFormat =
        NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final DateFormat dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    if (_carregando) {
      return Expanded(
          child: Center(child: CircularProgressIndicator(color: primaryColor)));
    }

    if (_notas.isEmpty) {
      return Expanded(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search_off_rounded, size: 80, color: Colors.grey[300]),
              const SizedBox(height: 16),
              Text('Nenhuma NFC-e encontrada.',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey[500])),
            ],
          ),
        ),
      );
    }

    return Expanded(
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: 20),
        itemCount: _notas.length,
        itemBuilder: (context, index) {
          final nota = _notas[index];
          final bool autorizada = nota.situacao.toUpperCase() == 'AUTORIZADA';

          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 6,
                    offset: const Offset(0, 2))
              ],
            ),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              leading: CircleAvatar(
                backgroundColor:
                    autorizada ? Colors.green.shade50 : Colors.red.shade50,
                child: Icon(
                  autorizada
                      ? Icons.check_circle_rounded
                      : Icons.cancel_rounded,
                  color:
                      autorizada ? Colors.green.shade700 : Colors.red.shade700,
                ),
              ),
              title: Text(
                'Chave: ${nota.chave.length == 44 ? "${nota.chave.substring(0, 4)}...${nota.chave.substring(40)}" : nota.chave}',
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.black87),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.calendar_today_outlined,
                            size: 14, color: Colors.grey[600]),
                        const SizedBox(width: 6),
                        Text(dateFormat.format(nota.dataEmissao),
                            style: TextStyle(
                                color: Colors.grey[700],
                                fontSize: 13,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.numbers_rounded,
                            size: 14, color: Colors.grey[600]),
                        const SizedBox(width: 6),
                        Text(
                            'Prot: ${nota.protocolo.isEmpty ? "Indisponível" : nota.protocolo}',
                            style: TextStyle(
                                color: Colors.grey[700], fontSize: 13)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            currencyFormat.format(nota.valorTotal),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.black87),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                              color: autorizada
                                  ? Colors.green.shade50
                                  : Colors.red.shade50,
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            nota.situacao,
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: autorizada
                                    ? Colors.green.shade800
                                    : Colors.red.shade800,
                                fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (autorizada) ...[
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8)),
                      child: IconButton(
                        tooltip: 'Guardar XML',
                        icon: Icon(Icons.code_rounded,
                            color: Colors.blue.shade700),
                        onPressed: () => _transferirXml(nota),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8)),
                      child: IconButton(
                        tooltip: 'Visualizar/Guardar DANFE (PDF)',
                        icon: Icon(Icons.picture_as_pdf_rounded,
                            color: Colors.red.shade700),
                        onPressed: () => _transferirPdf(nota),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8)),
                      child: IconButton(
                        tooltip: 'Cancelar Nota',
                        icon: Icon(Icons.block_flipped,
                            color: Colors.orange.shade700),
                        onPressed: () => _modalCancelar(nota),
                      ),
                    ),
                  ]
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
