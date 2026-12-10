import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:image/image.dart' as img;
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Pages/Login_page.dart';
import 'package:pdv_portal/Utils/image_picker_helper.dart';

class ConfigPage extends StatefulWidget {
  @override
  _ConfigPageState createState() => _ConfigPageState();
}

class _ConfigPageState extends State<ConfigPage> {
  String? _urlBase;
  bool _useTables = false;
  int _tableCount = 0;
  String _pdvBackgroundHex = 'C62828';
  String _primaryColorHex = 'C62828';
  String _secondaryColorHex = 'C62828';
  String _pdvLogoPath = '';
  String _loginLogoPath = '';
  String _pdvTitle = 'PDV Portal';
  bool _testandoConexao = false;

  final TextEditingController _pdvTitleController = TextEditingController();
  final TextEditingController _pdvNumeroController = TextEditingController();
  final TextEditingController _pdvBackgroundController =
      TextEditingController();
  final TextEditingController _urlBaseController = TextEditingController();
  final TextEditingController _primaryColorController = TextEditingController();
  final TextEditingController _secondaryColorController =
      TextEditingController();
  final TextEditingController _pdvLogoController = TextEditingController();
  final TextEditingController _loginLogoController = TextEditingController();

  String _normalizarHex(String value) {
    final cleaned = value.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return 'C62828';
    if (cleaned.length > 6) return cleaned.substring(0, 6);
    return cleaned;
  }

  Color _parseHexColor(String rawHex) {
    final cleaned = _normalizarHex(rawHex);
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFC62828';
    final value = int.tryParse(normalized, radix: 16);
    if (value == null) return const Color(0xFFC62828);
    return Color(value);
  }

  Widget _buildLogoPreview(String path, {IconData fallbackIcon = Icons.image}) {
    final normalizedPath = path.trim();

    if (normalizedPath.isEmpty) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(fallbackIcon, size: 48, color: Colors.grey[400]),
          SizedBox(height: 8),
          Text('Clique para selecionar',
              style: TextStyle(color: Colors.grey[600], fontSize: 12)),
        ],
      );
    }

    if (normalizedPath.startsWith('http://') ||
        normalizedPath.startsWith('https://')) {
      return Image.network(
        normalizedPath,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) =>
            Icon(Icons.broken_image, size: 48, color: Colors.grey[400]),
      );
    }

    if (normalizedPath.startsWith('assets/')) {
      return Image.asset(
        normalizedPath,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) =>
            Icon(Icons.broken_image, size: 48, color: Colors.grey[400]),
      );
    }

    if (normalizedPath.startsWith('data:image')) {
      final base64Data = normalizedPath.contains(',')
          ? normalizedPath.split(',').last
          : normalizedPath;
      try {
        return Image.memory(
          base64Decode(base64Data),
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) =>
              Icon(Icons.broken_image, size: 48, color: Colors.grey[400]),
        );
      } catch (_) {
        return Icon(Icons.broken_image, size: 48, color: Colors.grey[400]);
      }
    }

    if (kIsWeb) {
      return Icon(Icons.broken_image, size: 48, color: Colors.grey[400]);
    }

    final file = File(normalizedPath);
    if (!file.existsSync()) {
      return Icon(Icons.broken_image, size: 48, color: Colors.grey[400]);
    }

    return Image.file(file, fit: BoxFit.contain);
  }

  Future<void> _abrirSeletorCor({
    required String titulo,
    required String corAtual,
    required void Function(String hex) onSelecionar,
  }) async {
    final opcoes = <String>[
      'FFBF00',
      '2E8B57',
      'C0364A',
      'C62828',
      '1B5E20',
      '1565C0',
      '5D4037',
      '37474F',
      '000000',
    ];

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(titulo,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          content: SizedBox(
            width: 300,
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              alignment: WrapAlignment.center,
              children: opcoes.map((hex) {
                final selected = _normalizarHex(corAtual) == hex;
                return GestureDetector(
                  onTap: () {
                    onSelecionar(hex);
                    Navigator.of(context).pop();
                  },
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 200),
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: _parseHexColor(hex),
                      shape: BoxShape.circle,
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                  color: _parseHexColor(hex).withOpacity(0.6),
                                  blurRadius: 8,
                                  spreadRadius: 2)
                            ]
                          : null,
                      border: Border.all(
                        color: selected ? Colors.black87 : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child:
                  Text('Cancelar', style: TextStyle(color: Colors.grey[700])),
            ),
          ],
        );
      },
    );
  }

  Future<void> _abrirBuscaImagem({
    required void Function(String caminho) onImagemSelecionada,
    required int maxWidth,
    required int maxHeight,
  }) async {
    try {
      final storageValue = await pickImageStorageValue();
      if (!mounted) return;

      if (storageValue == null || storageValue.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Seleção de imagem cancelada.'),
              behavior: SnackBarBehavior.floating),
        );
        return;
      }

      final redimensionada = await _redimensionarImagemSelecionada(
        storageValue,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
      );
      if (!mounted) return;

      if (redimensionada == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Não foi possível processar a imagem.'),
              behavior: SnackBarBehavior.floating),
        );
        return;
      }

      setState(() {
        onImagemSelecionada(redimensionada);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Falha ao abrir seletor: $e'),
            behavior: SnackBarBehavior.floating),
      );
    }
  }

  Future<String?> _redimensionarImagemSelecionada(
    String storageValue, {
    required int maxWidth,
    required int maxHeight,
  }) async {
    final raw = storageValue.trim();
    Uint8List bytes;

    if (raw.startsWith('data:image')) {
      final base64Part = raw.contains(',') ? raw.split(',').last : raw;
      bytes = base64Decode(base64Part);
    } else {
      if (kIsWeb) return null;
      final file = File(raw);
      if (!file.existsSync()) return null;
      bytes = await file.readAsBytes();
    }

    final sourceImage = img.decodeImage(bytes);
    if (sourceImage == null) return null;

    final scale = [
      maxWidth / sourceImage.width,
      maxHeight / sourceImage.height,
      1.0
    ].reduce((a, b) => a < b ? a : b);
    final int targetWidth =
        (sourceImage.width * scale).round().clamp(1, maxWidth).toInt();
    final int targetHeight =
        (sourceImage.height * scale).round().clamp(1, maxHeight).toInt();

    final resized = img.copyResize(sourceImage,
        width: targetWidth,
        height: targetHeight,
        interpolation: img.Interpolation.average);
    final Uint8List encodedBytes = resized.hasAlpha
        ? Uint8List.fromList(img.encodePng(resized, level: 6))
        : Uint8List.fromList(img.encodeJpg(resized, quality: 85));

    final mime = resized.hasAlpha ? 'image/png' : 'image/jpeg';
    return 'data:$mime;base64,${base64Encode(encodedBytes)}';
  }

  @override
  void initState() {
    super.initState();
    _carregarConfiguracoes();
  }

  Future<void> _carregarConfiguracoes() async {
    await ConfigController.instance.getConfig();
    if (!mounted) return;

    setState(() {
      _urlBase = ConfigController.instance.baseURL.value;
      _useTables = ConfigController.instance.useTables.value;
      _tableCount = ConfigController.instance.tableCount.value;
      _pdvTitle = ConfigController.instance.pdvTitle.value;
      _pdvBackgroundHex = ConfigController.instance.pdvBackgroundHex.value;
      _primaryColorHex = ConfigController.instance.primaryColorHex.value;
      _secondaryColorHex = ConfigController.instance.secondaryColorHex.value;
      _pdvLogoPath = ConfigController.instance.pdvLogoPath.value;
      _loginLogoPath = ConfigController.instance.loginLogoPath.value;
      _urlBaseController.text =
          (_urlBase != null && _urlBase!.trim().isNotEmpty) ? _urlBase! : kDefaultBaseUrl;
      _pdvTitleController.text = _pdvTitle;
      _pdvNumeroController.text = ConfigController.instance.pdvNumero.value.toString();
      _pdvBackgroundController.text = _pdvBackgroundHex;
      _primaryColorController.text = _primaryColorHex;
      _secondaryColorController.text = _secondaryColorHex;
      _pdvLogoController.text = _pdvLogoPath;
      _loginLogoController.text = _loginLogoPath;
    });
  }

  @override
  void dispose() {
    _urlBaseController.dispose();
    _pdvTitleController.dispose();
    _pdvNumeroController.dispose();
    _pdvBackgroundController.dispose();
    _primaryColorController.dispose();
    _secondaryColorController.dispose();
    _pdvLogoController.dispose();
    _loginLogoController.dispose();
    super.dispose();
  }

  Future<void> _testarConexao() async {
    final url = _urlBaseController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, informe a URL do servidor antes de testar.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _testandoConexao = true);
    final stopwatch = Stopwatch()..start();

    try {
      final cleanUrl = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
      final dio = Dio(
        BaseOptions(
          baseUrl: cleanUrl,
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );

      final response = await dio.get('/v1/usuarios');
      stopwatch.stop();

      if (!mounted) return;
      setState(() => _testandoConexao = false);

      if (response.statusCode != null && response.statusCode! < 500) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Conexão bem-sucedida! Servidor respondeu em ${stopwatch.elapsedMilliseconds} ms.',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        throw Exception('Código HTTP: ${response.statusCode}');
      }
    } catch (e) {
      stopwatch.stop();
      if (!mounted) return;
      setState(() => _testandoConexao = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Falha na conexão (${stopwatch.elapsedMilliseconds} ms): $e',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _restaurarPadraoNuvem() {
    setState(() {
      _urlBase = kDefaultBaseUrl;
      _urlBaseController.text = kDefaultBaseUrl;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('URL padrão do Cloud Run restaurada!'),
        backgroundColor: Colors.blue,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _salvarConfiguracoes() async {
    final int pdvNum = int.tryParse(_pdvNumeroController.text.trim()) ?? 1;

    await ConfigController.instance.saveConfig(
      _urlBaseController.text.trim().isEmpty ? kDefaultBaseUrl : _urlBaseController.text.trim(),
      _useTables,
      _tableCount,
      _pdvBackgroundHex,
      _primaryColorHex,
      _secondaryColorHex,
      _pdvLogoPath,
      _loginLogoPath,
      pdvTitleValue: _pdvTitleController.text,
      pdvNumeroValue: pdvNum,
    );

    if (!mounted) return;
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (context) => LoginPage()));
  }

  @override
  Widget build(BuildContext context) {
    final currentPrimaryColor = _parseHexColor(_primaryColorHex);

    return Scaffold(
      backgroundColor: Color(0xFFF5F7FA), // Fundo cinza bem claro moderno
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black87),
        title: Text(
          'Painel de Configurações',
          style: TextStyle(
              color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 22),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxWidth: 800), // Estilo "Admin Panel" centralizado
          child: ListView(
            padding: EdgeInsets.all(24),
            children: [
              _buildSectionCard(
                title: 'Identificação e Conexão',
                icon: Icons.router_outlined,
                children: [
                  _buildModernTextField(
                    label: 'Título da Aplicação / PDV',
                    icon: Icons.badge_outlined,
                    controller: _pdvTitleController,
                    onChanged: (val) => _pdvTitle = val,
                  ),
                  SizedBox(height: 16),
                  _buildModernTextField(
                    label: 'Número do PDV / Caixa',
                    icon: Icons.point_of_sale,
                    controller: _pdvNumeroController,
                    keyboardType: TextInputType.number,
                  ),
                  SizedBox(height: 16),
                  _buildModernTextField(
                    label: 'URL da API / Servidor Principal',
                    icon: Icons.cloud_done_outlined,
                    controller: _urlBaseController,
                    keyboardType: TextInputType.url,
                    onChanged: (val) => _urlBase = val,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _testandoConexao ? null : _testarConexao,
                          icon: _testandoConexao
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.wifi_tethering, size: 18),
                          label: Text(_testandoConexao ? 'Testando...' : 'Testar Conexão'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.blue.shade800,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _restaurarPadraoNuvem,
                          icon: const Icon(Icons.restore, size: 18),
                          label: const Text('Restaurar Nuvem'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.grey.shade800,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              SizedBox(height: 24),

              _buildSectionCard(
                title: 'Aparência e Cores',
                icon: Icons.color_lens_outlined,
                children: [
                  _buildColorRow(
                    label: 'Cor Primária (HEX)',
                    helper: 'Barra superior e destaques',
                    controller: _primaryColorController,
                    currentColorHex: _primaryColorHex,
                    onChanged: (val) =>
                        setState(() => _primaryColorHex = _normalizarHex(val)),
                    onColorPicked: (hex) => setState(() {
                      _primaryColorHex = hex;
                      _primaryColorController.text = hex;
                    }),
                  ),
                  SizedBox(height: 20),
                  _buildColorRow(
                    label: 'Cor Secundária (HEX)',
                    helper: 'Botões de ação e menus',
                    controller: _secondaryColorController,
                    currentColorHex: _secondaryColorHex,
                    onChanged: (val) => setState(
                        () => _secondaryColorHex = _normalizarHex(val)),
                    onColorPicked: (hex) => setState(() {
                      _secondaryColorHex = hex;
                      _secondaryColorController.text = hex;
                    }),
                  ),
                  SizedBox(height: 20),
                  _buildColorRow(
                    label: 'Cor de Fundo do PDV (HEX)',
                    helper: 'Área de trabalho principal',
                    controller: _pdvBackgroundController,
                    currentColorHex: _pdvBackgroundHex,
                    onChanged: (val) =>
                        setState(() => _pdvBackgroundHex = _normalizarHex(val)),
                    onColorPicked: (hex) => setState(() {
                      _pdvBackgroundHex = hex;
                      _pdvBackgroundController.text = hex;
                    }),
                  ),
                ],
              ),

              SizedBox(height: 24),

              _buildSectionCard(
                title: 'Identidade Visual',
                icon: Icons.wallpaper_outlined,
                children: [
                  _buildModernTextField(
                    label: 'Caminho / URL Logo Login',
                    icon: Icons.link,
                    controller: _loginLogoController,
                    onChanged: (val) => setState(() => _loginLogoPath = val),
                  ),
                  SizedBox(height: 12),
                  _buildImageUploadArea(
                    title: 'Preview do Login',
                    path: _loginLogoPath,
                    fallbackIcon: Icons.login,
                    bgColor: Colors.black87,
                    maxWidth: 400,
                    maxHeight: 500,
                    onSelected: (caminho) {
                      _loginLogoPath = caminho;
                      _loginLogoController.text = caminho;
                    },
                  ),
                  SizedBox(height: 32),
                  _buildModernTextField(
                    label: 'Caminho / URL Logo PDV',
                    icon: Icons.link,
                    controller: _pdvLogoController,
                    onChanged: (val) => setState(() => _pdvLogoPath = val),
                  ),
                  SizedBox(height: 12),
                  _buildImageUploadArea(
                    title: 'Preview do PDV',
                    path: _pdvLogoPath,
                    fallbackIcon: Icons.storefront,
                    bgColor: _parseHexColor(_pdvBackgroundHex),
                    maxWidth: 600,
                    maxHeight: 700,
                    onSelected: (caminho) {
                      _pdvLogoPath = caminho;
                      _pdvLogoController.text = caminho;
                    },
                  ),
                ],
              ),

              SizedBox(height: 40),

              // Botão Salvar Flutuante/Fixo Inferior
              Container(
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                        color: currentPrimaryColor.withOpacity(0.4),
                        blurRadius: 10,
                        offset: Offset(0, 4)),
                  ],
                ),
                child: ElevatedButton.icon(
                  icon: Icon(Icons.check_circle_outline,
                      color: Colors.white, size: 24),
                  label: Text('Salvar Configurações',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: currentPrimaryColor,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  onPressed: _salvarConfiguracoes,
                ),
              ),
              SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  // WIDGETS AUXILIARES PARA DEIXAR O CÓDIGO MAIS LIMPO E BONITO

  Widget _buildSectionCard(
      {required String title,
      required IconData icon,
      required List<Widget> children}) {
    return Container(
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 16,
              offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.grey[700], size: 24),
              SizedBox(width: 12),
              Text(title,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[800])),
            ],
          ),
          Divider(height: 32, color: Colors.grey[200]),
          ...children,
        ],
      ),
    );
  }

  Widget _buildModernTextField({
    required String label,
    required IconData icon,
    String? helperText,
    TextEditingController? controller,
    String? initialValue,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      keyboardType: keyboardType,
      inputFormatters: formatters,
      onChanged: onChanged,
      style: TextStyle(fontWeight: FontWeight.w500, color: Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        prefixIcon: Icon(icon, color: Colors.grey[600]),
        filled: true,
        fillColor: Colors.grey[100],
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              BorderSide(color: _parseHexColor(_primaryColorHex), width: 2),
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      ),
    );
  }

  Widget _buildColorRow({
    required String label,
    required String helper,
    required TextEditingController controller,
    required String currentColorHex,
    required Function(String) onChanged,
    required Function(String) onColorPicked,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextFormField(
            controller: controller,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F#]'))
            ],
            onChanged: onChanged,
            style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: 1.2),
            decoration: InputDecoration(
              labelText: label,
              helperText: helper,
              prefixIcon: Icon(Icons.tag, color: Colors.grey[500]),
              filled: true,
              fillColor: Colors.grey[100],
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none),
              contentPadding: EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ),
        SizedBox(width: 16),
        GestureDetector(
          onTap: () => _abrirSeletorCor(
              titulo: label,
              corAtual: currentColorHex,
              onSelecionar: onColorPicked),
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _parseHexColor(currentColorHex),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300, width: 2),
              boxShadow: [
                BoxShadow(
                    color: _parseHexColor(currentColorHex).withOpacity(0.3),
                    blurRadius: 8,
                    offset: Offset(0, 4))
              ],
            ),
            child: Icon(Icons.palette_outlined,
                color: _parseHexColor(currentColorHex).computeLuminance() > 0.5
                    ? Colors.black87
                    : Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _buildImageUploadArea({
    required String title,
    required String path,
    required IconData fallbackIcon,
    required Color bgColor,
    required int maxWidth,
    required int maxHeight,
    required Function(String) onSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Colors.grey[700])),
        SizedBox(height: 12),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => _abrirBuscaImagem(
                onImagemSelecionada: onSelected,
                maxWidth: maxWidth,
                maxHeight: maxHeight),
            child: Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade300, width: 2),
                image: path.isEmpty
                    ? null
                    : null, // Imagem processada internamente
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    padding: EdgeInsets.all(16),
                    constraints: BoxConstraints(maxWidth: 240, maxHeight: 140),
                    decoration: BoxDecoration(
                      color:
                          Colors.black.withOpacity(path.isEmpty ? 0.0 : 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                        child: _buildLogoPreview(path,
                            fallbackIcon: fallbackIcon)),
                  ),
                  Positioned(
                    bottom: 12,
                    right: 12,
                    child: Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Colors.black12, blurRadius: 4)
                          ]),
                      child:
                          Icon(Icons.edit, size: 20, color: Colors.blueAccent),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
