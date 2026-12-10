import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdv_portal/Services/ConfiguracoesFiscaisService.dart';
import 'package:pdv_portal/Services/EmpresaService.dart';

class ConfiguracoesFiscaisPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const ConfiguracoesFiscaisPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  _ConfiguracoesFiscaisPageState createState() => _ConfiguracoesFiscaisPageState();
}

class _ConfiguracoesFiscaisPageState extends State<ConfiguracoesFiscaisPage> {
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSendingCert = false;

  // 1. Credenciais API
  final TextEditingController _cnpjApiController = TextEditingController();
  final TextEditingController _senhaApiController = TextEditingController(text: 'portal3694');
  final TextEditingController _urlApiController = TextEditingController(text: ConfiguracoesFiscaisService.defaultBaseUrl);
  bool _obscureSenhaApi = true;

  // 2. Certificado A1
  File? _arquivoCertificado;
  String _nomeArquivoCertificado = 'Nenhum ficheiro selecionado';
  final TextEditingController _senhaCertificadoController = TextEditingController();
  String _statusCertificado = 'Verificando status...';
  bool _certificadoAtivo = false;

  // 3. Dados do Emitente
  final TextEditingController _razaoSocialController = TextEditingController();
  final TextEditingController _cnpjEmitenteController = TextEditingController();
  final TextEditingController _ieController = TextEditingController();
  final TextEditingController _crtController = TextEditingController(text: '1');
  final TextEditingController _ufController = TextEditingController(text: 'MS');

  final TextEditingController _nfeSerieController = TextEditingController(text: '1');
  final TextEditingController _nfeNumeroInicialController = TextEditingController(text: '1');
  final TextEditingController _nfceSerieController = TextEditingController(text: '1');
  final TextEditingController _nfceNumeroInicialController = TextEditingController(text: '1');
  final TextEditingController _nfceIdCscController = TextEditingController(text: '000001');
  final TextEditingController _nfceCscController = TextEditingController();

  // 4. Responsável Técnico
  final TextEditingController _respCnpjController = TextEditingController(text: '05557971000150');
  final TextEditingController _respContatoController = TextEditingController(text: 'PORTAL.COM');
  final TextEditingController _respEmailController = TextEditingController(text: 'sigeportal@gmail.com');
  final TextEditingController _respFoneController = TextEditingController(text: '6734673694');
  final TextEditingController _respIdCsrtController = TextEditingController(text: '1');
  final TextEditingController _respCsrtController = TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    _carregarDadosLocaisEServidor();
  }

  @override
  void dispose() {
    _cnpjApiController.dispose();
    _senhaApiController.dispose();
    _urlApiController.dispose();
    _senhaCertificadoController.dispose();

    _razaoSocialController.dispose();
    _cnpjEmitenteController.dispose();
    _ieController.dispose();
    _crtController.dispose();
    _ufController.dispose();

    _nfeSerieController.dispose();
    _nfeNumeroInicialController.dispose();
    _nfceSerieController.dispose();
    _nfceNumeroInicialController.dispose();
    _nfceIdCscController.dispose();
    _nfceCscController.dispose();

    _respCnpjController.dispose();
    _respContatoController.dispose();
    _respEmailController.dispose();
    _respFoneController.dispose();
    _respIdCsrtController.dispose();
    _respCsrtController.dispose();
    super.dispose();
  }

  Future<void> _carregarDadosLocaisEServidor() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();

    _cnpjApiController.text = prefs.getString('fiscal_api_cnpj') ?? '';
    _senhaApiController.text = prefs.getString('fiscal_api_senha') ?? 'portal3694';
    _urlApiController.text = prefs.getString('fiscal_api_url') ?? ConfiguracoesFiscaisService.defaultBaseUrl;

    try {
      final emp = await EmpresaService.fetchDadosEmpresa();
      if (_cnpjApiController.text.isEmpty && emp.cnpj != null) {
        _cnpjApiController.text = emp.cnpj!.replaceAll(RegExp(r'\D'), '');
      }
      if (_razaoSocialController.text.isEmpty && emp.razaoSocial != null) {
        _razaoSocialController.text = emp.razaoSocial!;
      }
      if (_cnpjEmitenteController.text.isEmpty && emp.cnpj != null) {
        _cnpjEmitenteController.text = emp.cnpj!.replaceAll(RegExp(r'\D'), '');
      }
      if (_ieController.text.isEmpty && emp.ie != null) {
        _ieController.text = emp.ie!;
      }
      if (_ufController.text.isEmpty && emp.uf != null && emp.uf!.isNotEmpty) {
        _ufController.text = emp.uf!;
      }
    } catch (_) {}

    await _buscarNoServidorCloud();

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _buscarNoServidorCloud() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('fiscal_api_cnpj', _cnpjApiController.text.trim());
      await prefs.setString('fiscal_api_senha', _senhaApiController.text.trim());
      await prefs.setString('fiscal_api_url', _urlApiController.text.trim());

      final data = await ConfiguracoesFiscaisService.buscarConfiguracoes();
      if (data.isNotEmpty) {
        setState(() {
          if (data['razaoSocial'] != null) _razaoSocialController.text = data['razaoSocial'].toString();
          if (data['cnpj'] != null) _cnpjEmitenteController.text = data['cnpj'].toString();
          if (data['ie'] != null) _ieController.text = data['ie'].toString();
          if (data['crt'] != null) _crtController.text = data['crt'].toString();
          if (data['uf'] != null) _ufController.text = data['uf'].toString();

          if (data['nfeSerie'] != null) _nfeSerieController.text = data['nfeSerie'].toString();
          if (data['nfeNumeroInicial'] != null) _nfeNumeroInicialController.text = data['nfeNumeroInicial'].toString();
          if (data['nfceSerie'] != null) _nfceSerieController.text = data['nfceSerie'].toString();
          if (data['nfceNumeroInicial'] != null) _nfceNumeroInicialController.text = data['nfceNumeroInicial'].toString();
          if (data['nfceIdCsc'] != null) _nfceIdCscController.text = data['nfceIdCsc'].toString();
          if (data['nfceCsc'] != null) _nfceCscController.text = data['nfceCsc'].toString();

          if (data['respCnpj'] != null) _respCnpjController.text = data['respCnpj'].toString();
          if (data['respContato'] != null) _respContatoController.text = data['respContato'].toString();
          if (data['respEmail'] != null) _respEmailController.text = data['respEmail'].toString();
          if (data['respFone'] != null) _respFoneController.text = data['respFone'].toString();
          if (data['respIdCsrt'] != null) _respIdCsrtController.text = data['respIdCsrt'].toString();
          if (data['respCsrt'] != null) _respCsrtController.text = data['respCsrt'].toString();

          final certVenc = data['certificadoVencimento'] ?? data['vencimentoCertificado'];
          if (certVenc != null && certVenc.toString().isNotEmpty) {
            _statusCertificado = 'Certificado ativo — vence em: $certVenc';
            _certificadoAtivo = true;
          } else {
            _statusCertificado = 'Certificado ativo — conectado ao servidor';
            _certificadoAtivo = true;
          }
        });

        Fluttertoast.showToast(
          msg: "Configurações sincronizadas com o servidor fiscal cloud!",
          backgroundColor: Colors.green.shade800,
        );
      }
    } catch (e) {
      setState(() {
        _statusCertificado = 'Pendente ou sem certificado ativo no servidor';
        _certificadoAtivo = false;
      });
    }
  }

  Future<void> _selecionarArquivoPfx() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pfx', 'p12'],
      );
      if (result != null && result.files.single.path != null) {
        setState(() {
          _arquivoCertificado = File(result.files.single.path!);
          _nomeArquivoCertificado = result.files.single.name;
        });
      }
    } catch (e) {
      Fluttertoast.showToast(msg: "Erro ao selecionar arquivo: $e");
    }
  }

  Future<void> _enviarCertificado() async {
    if (_arquivoCertificado == null) {
      Fluttertoast.showToast(
        msg: "Selecione o arquivo de Certificado Digital (.pfx / .p12).",
        backgroundColor: Colors.orange.shade800,
      );
      return;
    }
    if (_senhaCertificadoController.text.trim().isEmpty) {
      Fluttertoast.showToast(
        msg: "Informe a senha do Certificado Digital.",
        backgroundColor: Colors.orange.shade800,
      );
      return;
    }

    setState(() => _isSendingCert = true);
    try {
      final ok = await ConfiguracoesFiscaisService.enviarCertificado(
        _arquivoCertificado!,
        _senhaCertificadoController.text.trim(),
      );
      if (ok) {
        setState(() {
          _statusCertificado = 'Certificado enviado e ativado com sucesso!';
          _certificadoAtivo = true;
        });
        Fluttertoast.showToast(
          msg: "Certificado Digital (.pfx) enviado e ativado com sucesso!",
          backgroundColor: Colors.green.shade800,
        );
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: "Falha ao enviar certificado: $e",
        backgroundColor: Colors.red.shade800,
      );
    } finally {
      if (mounted) setState(() => _isSendingCert = false);
    }
  }

  Future<void> _salvarTudo() async {
    setState(() => _isSaving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('fiscal_api_cnpj', _cnpjApiController.text.trim());
      await prefs.setString('fiscal_api_senha', _senhaApiController.text.trim());
      await prefs.setString('fiscal_api_url', _urlApiController.text.trim());

      final payload = {
        'razaoSocial': _razaoSocialController.text.trim(),
        'cnpj': _cnpjEmitenteController.text.trim(),
        'ie': _ieController.text.trim(),
        'crt': _crtController.text.trim(),
        'uf': _ufController.text.trim(),

        'nfeSerie': int.tryParse(_nfeSerieController.text.trim()) ?? 1,
        'nfeNumeroInicial': int.tryParse(_nfeNumeroInicialController.text.trim()) ?? 1,
        'nfceSerie': int.tryParse(_nfceSerieController.text.trim()) ?? 1,
        'nfceNumeroInicial': int.tryParse(_nfceNumeroInicialController.text.trim()) ?? 1,
        'nfceIdCsc': _nfceIdCscController.text.trim(),
        'nfceCsc': _nfceCscController.text.trim(),

        'respCnpj': _respCnpjController.text.trim(),
        'respContato': _respContatoController.text.trim(),
        'respEmail': _respEmailController.text.trim(),
        'respFone': _respFoneController.text.trim(),
        'respIdCsrt': _respIdCsrtController.text.trim(),
        'respCsrt': _respCsrtController.text.trim(),
      };

      final ok = await ConfiguracoesFiscaisService.salvarConfiguracoes(payload);
      if (ok) {
        Fluttertoast.showToast(
          msg: "Configurações Fiscais salvas com sucesso!",
          backgroundColor: Colors.green.shade800,
        );
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: "Configurações salvas localmente. Servidor Cloud retornou: $e",
        backgroundColor: Colors.orange.shade800,
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        title: Row(
          children: [
            if (widget.onOpenDrawer != null)
              IconButton(
                icon: const Icon(Icons.menu, color: Colors.black87),
                onPressed: widget.onOpenDrawer,
              ),
            const SizedBox(width: 8),
            const Text(
              'Configurações Fiscais',
              style: TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.w900,
                fontSize: 20,
              ),
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // CARD 1: CREDENCIAIS DE ACESSO À API
                      _buildCardSection(
                        title: 'Credenciais de Acesso à API',
                        icon: Icons.vpn_key_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'CNPJ (usuário)',
                                    controller: _cnpjApiController,
                                    hint: '30882804000122',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Senha da API',
                                    controller: _senhaApiController,
                                    obscureText: _obscureSenhaApi,
                                    suffixIcon: IconButton(
                                      icon: Icon(_obscureSenhaApi ? Icons.visibility_off : Icons.visibility),
                                      onPressed: () => setState(() => _obscureSenhaApi = !_obscureSenhaApi),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green.shade800,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: _buscarNoServidorCloud,
                                  icon: const Icon(Icons.save_rounded, size: 18),
                                  label: const Text('Salvar e Conectar', style: TextStyle(fontWeight: FontWeight.bold)),
                                ),
                                const SizedBox(width: 12),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: _carregarDadosLocaisEServidor,
                                  icon: const Icon(Icons.refresh, size: 18),
                                  label: const Text('Recarregar', style: TextStyle(fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // CARD 2: CERTIFICADO DIGITAL (A1 - PFX)
                      _buildCardSection(
                        title: 'Certificado Digital (A1 - PFX)',
                        icon: Icons.description_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _certificadoAtivo ? Colors.green.shade50 : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _certificadoAtivo ? Colors.green.shade300 : Colors.grey.shade300,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _certificadoAtivo ? Icons.check_circle_outline : Icons.info_outline,
                                    color: _certificadoAtivo ? Colors.green.shade800 : Colors.grey.shade700,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _statusCertificado,
                                      style: TextStyle(
                                        color: _certificadoAtivo ? Colors.green.shade900 : Colors.grey.shade800,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Arquivo PFX', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: Colors.grey.shade300),
                                        ),
                                        child: Row(
                                          children: [
                                            OutlinedButton(
                                              style: OutlinedButton.styleFrom(
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                              ),
                                              onPressed: _selecionarArquivoPfx,
                                              child: const Text('Escolher ficheiro', style: TextStyle(fontSize: 12)),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                _nomeArquivoCertificado,
                                                style: const TextStyle(fontSize: 12, color: Colors.grey),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 1,
                                  child: _buildTextField(
                                    label: 'Senha do Certificado',
                                    controller: _senhaCertificadoController,
                                    obscureText: true,
                                    hint: 'Senha do arquivo PFX',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.grey.shade400,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: _isSendingCert ? null : _enviarCertificado,
                              icon: _isSendingCert
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.upload_file_rounded, size: 18),
                              label: const Text('Enviar Certificado', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // CARD 3: DADOS DO EMITENTE
                      _buildCardSection(
                        title: 'Dados do Emitente',
                        icon: Icons.store_rounded,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Razão Social',
                                    controller: _razaoSocialController,
                                    hint: 'MARCELO VILLALVA LTDA',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'CNPJ Emitente',
                                    controller: _cnpjEmitenteController,
                                    hint: '30882804000122',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Inscrição Estadual',
                                    controller: _ieController,
                                    hint: 'Inscrição Estadual',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'CRT (Regime Tributário)',
                                    controller: _crtController,
                                    hint: '1 - Simples Nacional',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'UF',
                                    controller: _ufController,
                                    hint: 'MS',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'NF-e Série',
                                    controller: _nfeSerieController,
                                    hint: '1',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'NF-e Número Inicial',
                                    controller: _nfeNumeroInicialController,
                                    hint: '1',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'NFC-e Série',
                                    controller: _nfceSerieController,
                                    hint: '1',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'NFC-e Número Inicial',
                                    controller: _nfceNumeroInicialController,
                                    hint: '2',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'NFC-e ID CSC',
                                    controller: _nfceIdCscController,
                                    hint: '000001',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 2,
                                  child: _buildTextField(
                                    label: 'NFC-e CSC',
                                    controller: _nfceCscController,
                                    hint: 'b6f259d62d043d07d3f9c0e2447c75f53778',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // CARD 4: RESPONSÁVEL TÉCNICO
                      _buildCardSection(
                        title: 'Responsável Técnico',
                        icon: Icons.badge_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Resp. CNPJ',
                                    controller: _respCnpjController,
                                    hint: '05557971000150',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Resp. Contato',
                                    controller: _respContatoController,
                                    hint: 'PORTAL.COM',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Resp. Email',
                                    controller: _respEmailController,
                                    hint: 'sigeportal@gmail.com',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Resp. Fone',
                                    controller: _respFoneController,
                                    hint: '6734673694',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Resp. ID CSRT',
                                    controller: _respIdCsrtController,
                                    hint: '1',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildTextField(
                                    label: 'Resp. CSRT',
                                    controller: _respCsrtController,
                                    hint: '1',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),

                      // BOTÃO SALVAR CONFIGURAÇÕES (RODAPÉ)
                      SizedBox(
                        width: 240,
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade800,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 2,
                          ),
                          onPressed: _isSaving ? null : _salvarTudo,
                          icon: _isSaving
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.save_rounded, size: 20),
                          label: const Text('Salvar Configurações', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildCardSection({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.green.shade800, size: 22),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    String? hint,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscureText,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            filled: true,
            fillColor: Colors.grey.shade50,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.green.shade800, width: 1.5),
            ),
            suffixIcon: suffixIcon,
          ),
        ),
      ],
    );
  }
}
