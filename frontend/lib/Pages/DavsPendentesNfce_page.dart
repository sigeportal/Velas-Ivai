import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';

import '../Constants.dart';
import '../Controller/Config.Controller.dart';
import '../Models/dav_pendente_model.dart';
import '../Services/DavService.dart';
import '../Services/EmpresaService.dart';
import '../Services/NfceService.dart';

class DavsPendentesNfcePage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const DavsPendentesNfcePage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<DavsPendentesNfcePage> createState() => _DavsPendentesNfcePageState();
}

class _DavItemEditControllers {
  final DavPendenteItem item;
  final TextEditingController nome;
  final TextEditingController quantidade;
  final TextEditingController valorUnitario;
  final TextEditingController ncm;
  final TextEditingController cfop;
  final TextEditingController cstIcms;
  final TextEditingController cest;
  final TextEditingController embalagem;
  final TextEditingController gtin;

  _DavItemEditControllers(this.item)
      : nome = TextEditingController(text: item.nome),
        quantidade =
            TextEditingController(text: _formatNumber(item.quantidade)),
        valorUnitario =
            TextEditingController(text: _formatNumber(item.valorUnitario)),
        ncm = TextEditingController(text: _normalizarNcm(item.ncm)),
        cfop = TextEditingController(text: item.cfop),
        cstIcms = TextEditingController(text: item.cstIcms),
        cest = TextEditingController(text: item.cest),
        embalagem = TextEditingController(text: item.embalagem),
        gtin = TextEditingController(text: item.gtin);

  double get quantidadeValor => _parseNumber(quantidade.text);
  double get valorUnitarioValor => _parseNumber(valorUnitario.text);
  double get valorTotal => quantidadeValor * valorUnitarioValor;

  /// Valida se o NCM está correto: não vazio, não só zeros, exatamente 8 dígitos
  bool get ncmValido {
    final n = ncm.text.trim();
    if (n.isEmpty) return false;
    final nums = n.replaceAll(RegExp(r'[^0-9]'), '');
    if (nums.length != 8) return false;
    // NCM de só zeros é inválido
    return int.tryParse(nums) != 0;
  }

  bool get invalido =>
      nome.text.trim().isEmpty ||
      quantidadeValor <= 0 ||
      valorUnitarioValor <= 0 ||
      !ncmValido ||
      cfop.text.trim().isEmpty ||
      cstIcms.text.trim().isEmpty ||
      embalagem.text.trim().isEmpty;

  Map<String, dynamic> toJson() {
    // Normaliza NCM para 8 dígitos ao serializar
    final ncmNorm = _normalizarNcm(ncm.text);
    return {
      'codigo': item.codigo,
      'produto': item.produto,
      'nome': nome.text.trim(),
      'quantidade': quantidadeValor,
      'valorUnitario': valorUnitarioValor,
      'ncm': ncmNorm,
      'cfop': cfop.text.trim(),
      'cstIcms': cstIcms.text.trim(),
      'cest': cest.text.trim(),
      'embalagem': embalagem.text.trim(),
      'gtin': gtin.text.trim(),
    };
  }

  void dispose() {
    nome.dispose();
    quantidade.dispose();
    valorUnitario.dispose();
    ncm.dispose();
    cfop.dispose();
    cstIcms.dispose();
    cest.dispose();
    embalagem.dispose();
    gtin.dispose();
  }
}

/// Normaliza o NCM para exatamente 8 dígitos (padrão SEFAZ)
String _normalizarNcm(String ncmRaw) {
  String digits = ncmRaw.trim().replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';
  // Trunca para 8 dígitos (ex: 0000000000 de 10 dígitos -> 00000000)
  if (digits.length > 8) digits = digits.substring(digits.length - 8);
  // Preenche com zeros à esquerda se menor que 8
  digits = digits.padLeft(8, '0');
  return digits;
}

double _parseNumber(String value) {
  final cleaned = value.trim();
  final normalized = cleaned.contains(',')
      ? cleaned.replaceAll('.', '').replaceAll(',', '.')
      : cleaned;
  return double.tryParse(normalized) ?? 0.0;
}

String _formatNumber(double value) {
  final fixed = value.toStringAsFixed(4);
  return fixed
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

class _DavsPendentesNfcePageState extends State<DavsPendentesNfcePage> {
  final DavService _davService = DavService();
  final TextEditingController _buscaController = TextEditingController();
  final TextEditingController _cpfController = TextEditingController();
  final NumberFormat _currencyFormat =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  List<DavPendente> _davs = [];
  DavPendente? _selecionado;
  final Map<int, _DavItemEditControllers> _itemControllers = {};
  bool _carregando = false;
  bool _salvando = false;
  bool _reenviando = false;

  @override
  void initState() {
    super.initState();
    _carregarDavs();
  }

  @override
  void dispose() {
    _buscaController.dispose();
    _cpfController.dispose();
    _limparItemControllers();
    super.dispose();
  }

  void _limparItemControllers() {
    for (final controller in _itemControllers.values) {
      controller.dispose();
    }
    _itemControllers.clear();
  }

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  Future<void> _carregarDavs() async {
    setState(() => _carregando = true);
    try {
      final lista = await _davService.listarPendentes();
      if (!mounted) return;
      setState(() {
        _davs = lista;
        if (_selecionado != null &&
            !_davs.any((dav) => dav.codigo == _selecionado!.codigo)) {
          _selecionado = null;
          _cpfController.clear();
        }
      });
    } catch (e) {
      _mostrarErro(e.toString());
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  List<DavPendente> get _davsFiltrados {
    final termo = _buscaController.text.trim().toLowerCase();
    if (termo.isEmpty) return _davs;
    return _davs.where((dav) {
      return dav.codigo.toString().contains(termo) ||
          dav.cliente.toLowerCase().contains(termo);
    }).toList();
  }

  Future<void> _selecionarDav(DavPendente dav) async {
    setState(() => _carregando = true);
    try {
      final detalhado = await _davService.buscarPendente(dav.codigo);
      if (!mounted) return;
      _limparItemControllers();
      for (final item in detalhado.itens) {
        _itemControllers[item.codigo] = _DavItemEditControllers(item);
      }
      setState(() {
        _selecionado = detalhado;
        _cpfController.text = detalhado.cpfCnpj;
      });
    } catch (e) {
      _mostrarErro(e.toString());
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _reenviarSelecionado() async {
    final dav = _selecionado;
    if (dav == null || _reenviando) return;

    if (_itemControllers.values.any((item) => item.invalido)) {
      _mostrarErro(
          'Existem campos obrigatorios pendentes. Confira nome, quantidade, valor, NCM (8 digitos validos), CFOP, CST e embalagem.');
      return;
    }

    setState(() => _reenviando = true);
    try {
      await _salvarCorrecoes(mostrarMensagem: false);
      final davAtualizado = await _davService.buscarPendente(dav.codigo);
      _limparItemControllers();
      for (final item in davAtualizado.itens) {
        _itemControllers[item.codigo] = _DavItemEditControllers(item);
      }
      if (mounted) {
        setState(() {
          _selecionado = davAtualizado;
          _cpfController.text = davAtualizado.cpfCnpj;
        });
      }

      final empresa = await EmpresaService.fetchDadosEmpresa();
      if (empresa.cnpj == null || empresa.cnpj!.isEmpty) {
        throw Exception('CNPJ da Empresa nao esta configurado.');
      }

      final token = await NfceService.login(empresa.cnpj!);
      final payload = _montarPayloadNfce(davAtualizado, empresa);
      final retorno = await NfceService.emitirNfce(token, payload);
      await _davService.marcarEmitido(davAtualizado.codigo, retorno);

      Fluttertoast.showToast(
        msg: 'NFC-e reenviada e DAV baixado com sucesso.',
        backgroundColor: Colors.green[800],
        textColor: Colors.white,
      );
      setState(() => _selecionado = null);
      await _carregarDavs();
    } catch (e) {
      _mostrarErro(e.toString());
    } finally {
      if (mounted) setState(() => _reenviando = false);
    }
  }

  Future<void> _salvarCorrecoes({bool mostrarMensagem = true}) async {
    final dav = _selecionado;
    if (dav == null || _salvando) return;

    if (_itemControllers.values.any((item) => item.invalido)) {
      final erro =
          'Preencha nome, quantidade, valor, NCM (8 digitos), CFOP, CST e embalagem antes de salvar.';
      if (mostrarMensagem) {
        _mostrarErro(erro);
        return;
      }
      throw Exception(erro);
    }

    setState(() => _salvando = true);
    try {
      await _davService.salvarCorrecoes(dav.codigo, _montarCorrecoesPayload());
      final atualizado = await _davService.buscarPendente(dav.codigo);
      _limparItemControllers();
      for (final item in atualizado.itens) {
        _itemControllers[item.codigo] = _DavItemEditControllers(item);
      }
      if (!mounted) return;
      setState(() {
        _selecionado = atualizado;
        _cpfController.text = atualizado.cpfCnpj;
      });
      if (mostrarMensagem) {
        Fluttertoast.showToast(
          msg: 'Correcoes do DAV salvas.',
          backgroundColor: Colors.green[800],
          textColor: Colors.white,
        );
      }
    } catch (e) {
      if (mostrarMensagem) {
        _mostrarErro(e.toString());
      } else {
        rethrow;
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Map<String, dynamic> _montarCorrecoesPayload() {
    return {
      'cpfCnpj': _cpfController.text.trim(),
      'itens': _itemControllers.values.map((item) => item.toJson()).toList(),
    };
  }

  Map<String, dynamic> _montarPayloadNfce(DavPendente dav, dynamic empresa) {
    final cpf = _cpfController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return {
      'cnpj_emitente': empresa.cnpj!.replaceAll(RegExp(r'[^0-9]'), ''),
      'natureza_operacao': 'VENDA A CONSUMIDOR',
      'serie': 1,
      'ambiente': 2,
      'emit_razao_social': empresa.titulo1 ?? 'MERCADO',
      'emit_nome_fantasia': empresa.titulo1 ?? 'MERCADO',
      'emit_ie': empresa.ie ?? '',
      'emit_crt': 1,
      'emit_cod_uf': 50,
      'emit_cod_mun_ibge': 5003801,
      'emit_endereco': {
        'logradouro': empresa.logradouro ?? 'Sede',
        'numero': empresa.numero ?? 'S/N',
        'bairro': empresa.bairro ?? 'Centro',
        'municipio': empresa.municipio ?? 'Cidade',
        'uf': empresa.uf ?? 'MS',
        'cep': empresa.cep ?? '00000000',
        'codigo_municipio': 5003801,
      },
      'cpf_cliente': cpf,
      'nome_cliente': dav.cliente,
      'itens': dav.itens.map((item) {
        // Normaliza o NCM para 8 dígitos antes de enviar
        final ncmNorm = _normalizarNcm(item.ncm);
        final ncmValido = ncmNorm.isNotEmpty && int.tryParse(ncmNorm) != 0;
        return {
          'codigo': item.produto.toString(),
          'descricao': item.nome,
          'ean': item.gtin.isEmpty ? 'SEM GTIN' : item.gtin,
          'ncm': ncmValido ? ncmNorm : '00000000',
          'cfop': item.cfop.isEmpty ? '5102' : item.cfop,
          'unidade': item.embalagem.isEmpty ? 'UN' : item.embalagem,
          'quantidade': item.quantidade,
          'valor_unitario': item.valorUnitario,
          'valor_total': item.valorTotal,
          'cest': item.cest,
          'cst_icms': item.cstIcms.isEmpty ? '102' : item.cstIcms,
          'aliq_icms': item.aliqIcms,
          'cst_pis': '07',
          'aliq_pis': 0,
          'cst_cofins': '07',
          'aliq_cofins': 0,
          'desconto': 0,
        };
      }).toList(),
      'pagamentos': [
        {'forma': 1, 'valor': dav.valor}
      ],
    };
  }

  void _mostrarErro(String mensagem) {
    final texto = mensagem.replaceFirst('Exception: ', '');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.red[800],
        behavior: SnackBarBehavior.floating,
        content: Text(texto),
      ),
    );
  }

  Widget _buildHeader() {
    final primaryColor = _getPrimaryColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.menu, color: Colors.black87),
            tooltip: 'Menu Principal',
            onPressed: widget.onOpenDrawer,
          ),
          const SizedBox(width: 8),
          Icon(Icons.assignment_late_outlined, color: primaryColor),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'DAVs Pendentes de NFC-e',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ),
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _carregarDavs,
          ),
        ],
      ),
    );
  }

  Widget _buildListaDavs() {
    final primaryColor = _getPrimaryColor();
    final davs = _davsFiltrados;
    return Expanded(
      flex: 4,
      child: Container(
        color: Colors.white,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _buscaController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Buscar por numero ou cliente',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF3F5F7),
                ),
              ),
            ),
            Expanded(
              child: _carregando && _davs.isEmpty
                  ? Center(
                      child: CircularProgressIndicator(color: primaryColor))
                  : ListView.separated(
                      itemCount: davs.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final dav = davs[index];
                        final selected = _selecionado?.codigo == dav.codigo;
                        return ListTile(
                          selected: selected,
                          selectedTileColor:
                              primaryColor.withValues(alpha: 0.08),
                          leading: CircleAvatar(
                            backgroundColor: Colors.orange.shade50,
                            child: Text(
                              dav.codigo.toString(),
                              style: TextStyle(
                                color: Colors.orange.shade900,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            dav.cliente.isEmpty ? 'CONSUMIDOR' : dav.cliente,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${_dateFormat.format(dav.data)} \u2022 ${dav.itensQuantidade} itens',
                          ),
                          trailing: Text(
                            _currencyFormat.format(dav.valor),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onTap: () => _selecionarDav(dav),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetalhes() {
    final dav = _selecionado;
    if (dav == null) {
      return Expanded(
        flex: 6,
        child: Center(
          child: Text(
            'Selecione um DAV para revisar os itens e reenviar a NFC-e.',
            style: TextStyle(color: Colors.grey[600], fontSize: 16),
          ),
        ),
      );
    }

    return Expanded(
      flex: 6,
      child: Container(
        margin: const EdgeInsets.only(left: 12),
        color: Colors.white,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DAV ${dav.codigo}',
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${dav.cliente} \u2022 ${_currencyFormat.format(dav.valor)}',
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: TextField(
                      controller: _cpfController,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'CPF/CNPJ na nota',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: _salvando ? null : () => _salvarCorrecoes(),
                    icon: _salvando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: const Text('Salvar correcoes'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _reenviando ? null : _reenviarSelecionado,
                    icon: _reenviando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                    label: const Text('Reenviar NFC-e'),
                  ),
                ],
              ),
            ),
            if (_itemControllers.values.any((item) => item.invalido))
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(12),
                color: Colors.red.shade50,
                child: Text(
                  'Ha campos obrigatorios pendentes. Corrija os dados destacados antes de salvar e reenviar.',
                  style: TextStyle(
                      color: Colors.red.shade800, fontWeight: FontWeight.w600),
                ),
              ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _itemControllers.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = _itemControllers.values.elementAt(index);
                  return _buildItemEditor(item);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemEditor(_DavItemEditControllers item) {
    final invalido = item.invalido;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                invalido ? Icons.error_outline : Icons.check_circle_outline,
                color: invalido ? Colors.red[700] : Colors.green[700],
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 4,
                child: _buildEditField(
                  controller: item.nome,
                  label: 'Descricao do item',
                  requiredField: true,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEditField(
                  controller: item.quantidade,
                  label: 'Qtd',
                  requiredField: true,
                  numeric: true,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEditField(
                  controller: item.valorUnitario,
                  label: 'Vlr unit.',
                  requiredField: true,
                  numeric: true,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 110,
                child: Text(
                  _currencyFormat.format(item.valorTotal),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildEditField(
                  controller: item.ncm,
                  label: 'NCM (8 dig.)',
                  requiredField: true,
                  digitsOnly: true,
                  maxLength: 8,
                  onChanged: (_) => setState(() {}),
                  customValid: item.ncmValido,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEditField(
                  controller: item.cfop,
                  label: 'CFOP',
                  requiredField: true,
                  digitsOnly: true,
                  maxLength: 5,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEditField(
                  controller: item.cstIcms,
                  label: 'CST ICMS',
                  requiredField: true,
                  digitsOnly: true,
                  maxLength: 3,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEditField(
                  controller: item.cest,
                  label: 'CEST',
                  digitsOnly: true,
                  maxLength: 10,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEditField(
                  controller: item.embalagem,
                  label: 'Unidade',
                  requiredField: true,
                  maxLength: 10,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildEditField(
                  controller: item.gtin,
                  label: 'GTIN/EAN',
                  digitsOnly: true,
                  maxLength: 14,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEditField({
    required TextEditingController controller,
    required String label,
    bool requiredField = false,
    bool numeric = false,
    bool digitsOnly = false,
    int? maxLength,
    ValueChanged<String>? onChanged,
    bool? customValid,
  }) {
    final hasError = customValid != null
        ? (requiredField && !customValid)
        : (requiredField &&
            (controller.text.trim().isEmpty ||
                (numeric && _parseNumber(controller.text) <= 0)));

    final formatters = <TextInputFormatter>[];
    if (digitsOnly) formatters.add(FilteringTextInputFormatter.digitsOnly);
    if (maxLength != null) {
      formatters.add(LengthLimitingTextInputFormatter(maxLength));
    }

    return TextField(
      controller: controller,
      onChanged: onChanged,
      keyboardType:
          numeric ? const TextInputType.numberWithOptions(decimal: true) : null,
      inputFormatters: formatters,
      style: const TextStyle(fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        counterText: '',
        filled: true,
        fillColor: hasError ? Colors.red.shade50 : const Color(0xFFF8FAFC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: hasError ? Colors.red.shade300 : Colors.grey.shade300,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: Row(
                  children: [
                    _buildListaDavs(),
                    _buildDetalhes(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
