import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/Services/GrupoSubGrupoService.dart';
import 'package:pdv_portal/Services/DatasetService.dart';
import 'package:pdv_portal/Services/ZebraPrinterService.dart';
import 'package:pdv_portal/Utils/UpperCaseTextFormatter.dart';

class ProdutoFormDialog extends StatefulWidget {
  final dynamic produto;
  final Color primaryColor;

  const ProdutoFormDialog({
    Key? key,
    this.produto,
    required this.primaryColor,
  }) : super(key: key);

  @override
  State<ProdutoFormDialog> createState() => _ProdutoFormDialogState();
}

class _ProdutoFormDialogState extends State<ProdutoFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _produtosService = ProdutosService();
  final _grupoService = GrupoSubGrupoService();

  // Controllers - Identificação
  late final TextEditingController _codigoController;
  late final TextEditingController _nomeController;
  late final TextEditingController _codBarraController;
  late final TextEditingController _referenciaController;
  late final TextEditingController _obsController;

  // Controllers - Preços
  late final TextEditingController _custoController;
  late final TextEditingController _precoVistaController;
  late final TextEditingController _precoDinheiroController;
  late final TextEditingController _precoPrazoController;

  // Controllers - Estoque
  late final TextEditingController _quantidadeController;
  late final TextEditingController _quantMinimaController;

  // Listas e Seletores
  List<Map<String, dynamic>> _grupos = [];
  int? _grupoSelecionadoId;
  List<Map<String, dynamic>> _subgrupos = [];
  int? _subgrupoSelecionadoId;
  bool _carregandoSubgrupos = false;

  String _unidadeSelecionada = 'UN';
  String _estadoSelecionado = 'ATIVO';

  bool _isLoading = true;
  bool _isSaving = false;

  final List<String> _unidades = [
    'UN',
    'KG',
    'PC',
    'MT',
    'CX',
    'LT',
    'PAR',
    'DZ',
    'FD',
    'M2',
  ];

  @override
  void initState() {
    super.initState();
    _codigoController = TextEditingController();
    _nomeController = TextEditingController();
    _codBarraController = TextEditingController();
    _referenciaController = TextEditingController();
    _obsController = TextEditingController();

    _custoController = TextEditingController(text: '0,00');
    _precoVistaController = TextEditingController(text: '0,00');
    _precoDinheiroController = TextEditingController(text: '0,00');
    _precoPrazoController = TextEditingController(text: '0,00');

    _quantidadeController = TextEditingController(text: '1');
    _quantMinimaController = TextEditingController(text: '0');

    _carregarDados();
  }

  @override
  void dispose() {
    _codigoController.dispose();
    _nomeController.dispose();
    _codBarraController.dispose();
    _referenciaController.dispose();
    _obsController.dispose();
    _custoController.dispose();
    _precoVistaController.dispose();
    _precoDinheiroController.dispose();
    _precoPrazoController.dispose();
    _quantidadeController.dispose();
    _quantMinimaController.dispose();
    super.dispose();
  }

  double _parseDecimal(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return 0.0;
    if (clean.contains(',')) {
      final normalized = clean.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(normalized) ?? 0.0;
    }
    return double.tryParse(clean) ?? 0.0;
  }

  String _formatDecimal(double val) {
    return val.toStringAsFixed(2).replaceAll('.', ',');
  }

  Future<void> _carregarSubgruposPorGrupo(int? g1Id) async {
    if (g1Id == null || g1Id <= 0) {
      _subgrupos = [];
      _subgrupoSelecionadoId = null;
      return;
    }
    try {
      final subs = await _grupoService.fetchSubgrupos(g1: g1Id);
      _subgrupos = subs;
      if (_subgrupos.isNotEmpty) {
        final exists = _subgrupos.any((s) =>
            (int.tryParse((s['codigo'] ?? s['GRU_CODIGO'] ?? 0).toString()) ?? 0) ==
            _subgrupoSelecionadoId);
        if (!exists) {
          _subgrupoSelecionadoId = int.tryParse(
            (_subgrupos.first['codigo'] ?? _subgrupos.first['GRU_CODIGO'] ?? 1).toString(),
          );
        }
      } else {
        _subgrupoSelecionadoId = null;
      }
    } catch (e) {
      debugPrint('Erro ao carregar subgrupos: $e');
      _subgrupos = [];
      _subgrupoSelecionadoId = null;
    }
  }

  Future<void> _aoMudarGrupo(int? novoGrupoId) async {
    if (novoGrupoId == null) return;
    setState(() {
      _grupoSelecionadoId = novoGrupoId;
      _carregandoSubgrupos = true;
    });
    await _carregarSubgruposPorGrupo(novoGrupoId);
    if (mounted) {
      setState(() => _carregandoSubgrupos = false);
    }
  }

  Future<void> _carregarDados() async {
    setState(() => _isLoading = true);
    try {
      // 1. Carrega Grupos Principais (GRUPO_1)
      try {
        _grupos = await _grupoService.fetchGrupos();
      } catch (e) {
        debugPrint('Erro ao carregar grupos: $e');
        _grupos = [
          {'codigo': 1, 'G1_CODIGO': 1, 'nome': 'GERAL', 'G1_NOME': 'GERAL'}
        ];
      }

      if (_grupos.isNotEmpty) {
        _grupoSelecionadoId = int.tryParse(
          (_grupos.first['codigo'] ?? _grupos.first['G1_CODIGO'] ?? 1).toString(),
        ) ?? 1;
      }

      // 2. Preenche campos se for edição ou inicializa novo produto
      if (widget.produto != null) {
        await _preencherDadosEdicao();
      } else {
        try {
          final proximoCod =
              await DatasetService.obterProximoCodigo('PRODUTOS', 'PRO_CODIGO');
          _codigoController.text = proximoCod.toString();
        } catch (_) {
          _codigoController.text = '';
        }
        await _carregarSubgruposPorGrupo(_grupoSelecionadoId);
      }
    } catch (e) {
      debugPrint('Erro ao inicializar formulário de produto: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _preencherDadosEdicao() async {
    final p = widget.produto;
    if (p == null) return;

    int cod = 0;
    String nome = '';
    String codBarra = '';
    String ref = '';
    String obs = '';
    double vCusto = 0.0;
    double vVista = 0.0;
    double vDinheiro = 0.0;
    double vPrazo = 0.0;
    double qtd = 1.0;
    double qtdMin = 0.0;
    int g1Id = 1;
    int subId = 1;
    String un = 'UN';
    String st = 'ATIVO';

    if (p is Produtos) {
      cod = p.codigo;
      nome = p.nome;
      codBarra = p.codbarra;
      ref = p.referencia;
      obs = p.descricao;
      vCusto = p.valorc;
      vVista = p.valor;
      vDinheiro = p.valor_dinheiro > 0 ? p.valor_dinheiro : p.valor;
      vPrazo = p.valorv_prazo > 0 ? p.valorv_prazo : p.valor;
      qtd = p.quantidade;
      qtdMin = p.quantidadem;
      g1Id = p.grupo1 > 0 ? p.grupo1 : 1;
      subId = p.grupo > 0 ? p.grupo : (p.categoria > 0 ? p.categoria : 1);
      un = p.embalagem.isNotEmpty ? p.embalagem.toUpperCase().trim() : 'UN';
      st = p.estado.isNotEmpty ? p.estado.toUpperCase().trim() : 'ATIVO';
    } else {
      Map<String, dynamic> map = {};
      if (p is Map<String, dynamic>) {
        map = p;
      } else if (p is Map) {
        map = Map<String, dynamic>.from(p);
      } else {
        try {
          map = (p as dynamic).toJson();
        } catch (_) {}
      }

      cod = int.tryParse(
              (map['codigo'] ?? map['Codigo'] ?? map['PRO_CODIGO'] ?? map['pro_codigo'] ?? 0).toString()) ??
          0;
      nome = (map['nome'] ?? map['Nome'] ?? map['PRO_NOME'] ?? map['pro_nome'] ?? '').toString();
      codBarra = (map['codbarra'] ?? map['Codbarra'] ?? map['PRO_CODBARRA'] ?? map['pro_codbarra'] ?? '').toString();
      ref = (map['referencia'] ?? map['Referencia'] ?? map['PRO_REFERENCIA'] ?? map['pro_referencia'] ?? '').toString();
      obs = (map['descricao'] ?? map['Descricao'] ?? map['PRO_DESCRICAO'] ?? map['pro_descricao'] ?? '').toString();

      vCusto = double.tryParse((map['valorc'] ?? map['Valorc'] ?? map['PRO_VALORC'] ?? 0.0).toString()) ?? 0.0;
      vVista = double.tryParse((map['valor'] ?? map['Valor'] ?? map['valorv'] ?? map['PRO_VALOR'] ?? 0.0).toString()) ?? 0.0;
      vDinheiro = double.tryParse((map['valor_dinheiro'] ?? map['Valor_dinheiro'] ?? vVista).toString()) ?? vVista;
      vPrazo = double.tryParse((map['valorv_prazo'] ?? map['Valorv_prazo'] ?? map['valorprazo'] ?? vVista).toString()) ?? vVista;

      qtd = double.tryParse((map['quantidade'] ?? map['Quantidade'] ?? map['PRO_QUANTIDADE'] ?? 1.0).toString()) ?? 1.0;
      qtdMin = double.tryParse((map['quantidadem'] ?? map['Quantidadem'] ?? map['PRO_QUANTIDADEM'] ?? 0.0).toString()) ?? 0.0;

      g1Id = int.tryParse((map['grupo1'] ?? map['Grupo1'] ?? map['pro_grupo1'] ?? map['PRO_GRUPO1'] ?? map['g1'] ?? 1).toString()) ?? 1;
      subId = int.tryParse((map['subgrupo'] ?? map['Subgrupo'] ?? map['categoria'] ?? map['Categoria'] ?? map['pro_gru'] ?? map['PRO_GRU'] ?? map['grupo'] ?? 1).toString()) ?? 1;
      un = (map['embalagem'] ?? map['Embalagem'] ?? map['pro_embalagem'] ?? map['PRO_EMBALAGEM'] ?? 'UN').toString().toUpperCase().trim();
      st = (map['estado'] ?? map['Estado'] ?? 'ATIVO').toString().toUpperCase().trim();
    }

    _codigoController.text = cod > 0 ? cod.toString() : '';
    _nomeController.text = nome.toUpperCase();
    _codBarraController.text = codBarra;
    _referenciaController.text = ref;
    _obsController.text = obs;

    _custoController.text = _formatDecimal(vCusto);
    _precoVistaController.text = _formatDecimal(vVista);
    _precoDinheiroController.text = _formatDecimal(vDinheiro);
    _precoPrazoController.text = _formatDecimal(vPrazo);

    _quantidadeController.text = qtd.toStringAsFixed(qtd % 1 == 0 ? 0 : 2);
    _quantMinimaController.text = qtdMin.toStringAsFixed(qtdMin % 1 == 0 ? 0 : 2);

    _grupoSelecionadoId = g1Id;
    _subgrupoSelecionadoId = subId;

    await _carregarSubgruposPorGrupo(g1Id);
    _subgrupoSelecionadoId = subId;

    if (un.isNotEmpty && !_unidades.contains(un)) {
      _unidades.add(un);
    }
    _unidadeSelecionada = un.isNotEmpty ? un : 'UN';
    _estadoSelecionado = (st == 'INATIVO') ? 'INATIVO' : 'ATIVO';
  }

  void _aoAlterarPrecoVista(String valorStr) {
    final vVista = _parseDecimal(valorStr);
    if (vVista > 0) {
      if (_parseDecimal(_precoDinheiroController.text) == 0.0) {
        _precoDinheiroController.text = _formatDecimal(vVista);
      }
      if (_parseDecimal(_precoPrazoController.text) == 0.0) {
        _precoPrazoController.text = _formatDecimal(vVista);
      }
    }
  }

  void _gerarCodigoBarrasAutomatico() {
    final cod = int.tryParse(_codigoController.text.trim()) ?? 0;
    if (cod > 0) {
      final ean = ZebraPrinterService.gerarEan13(proCodigo: cod);
      setState(() {
        _codBarraController.text = ean;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Código interno necessário para gerar código de barras.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final cod = int.tryParse(_codigoController.text.trim()) ?? 0;
      final nome = _nomeController.text.trim().toUpperCase();
      final valCusto = _parseDecimal(_custoController.text);
      final valVista = _parseDecimal(_precoVistaController.text);
      var valDinheiro = _parseDecimal(_precoDinheiroController.text);
      var valPrazo = _parseDecimal(_precoPrazoController.text);

      if (valDinheiro <= 0) valDinheiro = valVista;
      if (valPrazo <= 0) valPrazo = valVista;

      var codBarra = _codBarraController.text.trim();
      if (codBarra.isEmpty && cod > 0) {
        codBarra = ZebraPrinterService.gerarEan13(proCodigo: cod);
      }

      final qtdAtual = _parseDecimal(_quantidadeController.text);
      final qtdMin = _parseDecimal(_quantMinimaController.text);
      final ref = _referenciaController.text.trim();
      final obs = _obsController.text.trim();

      final payload = {
        "codigo": cod,
        "Pro_codigo": cod,
        "pro_codigo": cod,
        "Nome": nome,
        "nome": nome,
        "Pro_nome": nome,
        "Codbarra": codBarra,
        "codbarra": codBarra,
        "pro_codbarra": codBarra,
        "Referencia": ref,
        "referencia": ref,
        "pro_referencia": ref,
        "Descricao": obs,
        "descricao": obs,
        "pro_descricao": obs,
        "Valor": valVista,
        "valor": valVista,
        "valorv": valVista,
        "pro_valor": valVista,
        "PRO_VALORV": valVista,
        "Valorc": valCusto,
        "valorc": valCusto,
        "pro_valorc": valCusto,
        "PRO_VALORC": valCusto,
        "Valorv_prazo": valPrazo,
        "valorv_prazo": valPrazo,
        "pro_valorv_prazo": valPrazo,
        "PRO_VALORV_PRAZO": valPrazo,
        "valorprazo": valPrazo,
        "valorp": valPrazo,
        "pro_valorp": valPrazo,
        "Valor_dinheiro": valDinheiro,
        "valor_dinheiro": valDinheiro,
        "valordinheiro": valDinheiro,
        "pro_valor_dinheiro": valDinheiro,
        "PRO_VALOR_DINHEIRO": valDinheiro,
        // Grupo Principal (GRUPO_1)
        "pro_grupo1": _grupoSelecionadoId ?? 1,
        "grupo1": _grupoSelecionadoId ?? 1,
        "g1": _grupoSelecionadoId ?? 1,
        // Subgrupo (GRUPOS)
        "pro_gru": _subgrupoSelecionadoId ?? 1,
        "subgrupo": _subgrupoSelecionadoId ?? 1,
        "categoria": _subgrupoSelecionadoId ?? 1,
        "grupo": _grupoSelecionadoId ?? 1,
        "Embalagem": _unidadeSelecionada,
        "embalagem": _unidadeSelecionada,
        "pro_embalagem": _unidadeSelecionada,
        "PRO_EMBALAGEM": _unidadeSelecionada,
        "Estado": _estadoSelecionado,
        "estado": _estadoSelecionado,
        "pro_estado": _estadoSelecionado,
        "Quantidade": qtdAtual,
        "quantidade": qtdAtual,
        "pro_quantidade": qtdAtual,
        "Quantidadem": qtdMin,
        "quantidadem": qtdMin,
        "pro_quantidadem": qtdMin,
        // Mantém flags padrão de funcionamento simples
        "pro_fiscal_gerar": "S",
        "pro_emitir_negativo": "N",
      };

      bool salvou = false;
      if (widget.produto != null) {
        salvou = await _produtosService.atualizarProduto(payload);
        if (!salvou) {
          final res = await _produtosService.criarProduto(payload);
          salvou = res != null;
        }
      } else {
        final res = await _produtosService.criarProduto(payload);
        salvou = res != null;
      }

      if (!mounted) return;

      if (salvou) {
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível salvar o produto. Verifique os dados.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao salvar produto: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget content,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
          Row(
            children: [
              Icon(icon, color: widget.primaryColor, size: 24),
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
          const Divider(height: 24),
          content,
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required double width,
    bool isRequired = false,
    bool isDecimal = false,
    bool readOnly = false,
    int maxLines = 1,
    Widget? suffixIcon,
    List<TextInputFormatter>? formatters,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
    String? helperText,
  }) {
    return SizedBox(
      width: width,
      child: TextFormField(
        controller: controller,
        readOnly: readOnly,
        maxLines: maxLines,
        onChanged: onChanged,
        style: const TextStyle(color: Colors.black87),
        keyboardType: isDecimal
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        inputFormatters: formatters,
        validator: validator ??
            (isRequired
                ? (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Campo obrigatório';
                    }
                    return null;
                  }
                : null),
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          suffixIcon: suffixIcon,
          filled: true,
          fillColor: readOnly ? Colors.grey[100] : Colors.grey[50],
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNovo = widget.produto == null;

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 700;
    double fw(double desktopWidth) => isMobile ? double.infinity : desktopWidth;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: EdgeInsets.all(isMobile ? 16 : 24),
      contentPadding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 24),
      backgroundColor: const Color(0xFFF5F7FA),
      title: Row(
        children: [
          Icon(
            isNovo ? Icons.add_box_rounded : Icons.edit_rounded,
            color: widget.primaryColor,
            size: 28,
          ),
          const SizedBox(width: 12),
          Text(
            isNovo ? 'Novo Produto' : 'Editar Produto',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
          ),
        ],
      ),
      content: SizedBox(
        width: isMobile ? screenWidth * 0.95 : 820,
        child: _isLoading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              )
            : SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // SEÇÃO 1: IDENTIFICAÇÃO E CLASSIFICAÇÃO
                      _buildSectionCard(
                        title: 'Identificação e Classificação',
                        icon: Icons.inventory_2_outlined,
                        content: Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: [
                            // 1. CÓDIGO (COLOCADO COMO PRIMEIRO A PEDIDO DO USUÁRIO)
                            _buildTextField(
                              label: 'Código',
                              controller: _codigoController,
                              width: fw(110),
                              readOnly: !isNovo,
                              helperText: isNovo ? 'Auto/Manual' : 'Interno',
                            ),
                            // 2. CÓDIGO DE BARRAS (EAN)
                            _buildTextField(
                              label: 'Código de Barras (EAN)',
                              controller: _codBarraController,
                              width: fw(220),
                              helperText: 'Deixe vazio para auto',
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.auto_fix_high, size: 18),
                                tooltip: 'Gerar EAN13 automático',
                                onPressed: _gerarCodigoBarrasAutomatico,
                              ),
                            ),
                            // 3. DESCRIÇÃO / NOME DO PRODUTO
                            _buildTextField(
                              label: '* Descrição / Nome do Produto',
                              controller: _nomeController,
                              width: fw(380),
                              isRequired: true,
                              formatters: [UpperCaseTextFormatter()],
                              helperText: 'Ex: 15W40 FLEET TURBO API CI-4',
                            ),
                            // 4. REFERÊNCIA
                            _buildTextField(
                              label: 'Referência',
                              controller: _referenciaController,
                              width: fw(160),
                              formatters: [UpperCaseTextFormatter()],
                              helperText: 'Ex: REF-1029',
                            ),
                            // 5. DROPDOWN 1: GRUPO PRINCIPAL (GRUPO_1)
                            SizedBox(
                              width: fw(240),
                              child: DropdownButtonFormField<int>(
                                isExpanded: true,
                                value: _grupos.any((g) =>
                                        (g['codigo'] ?? g['G1_CODIGO']) ==
                                        _grupoSelecionadoId)
                                    ? _grupoSelecionadoId
                                    : (_grupos.isNotEmpty
                                        ? (_grupos.first['codigo'] ??
                                            _grupos.first['G1_CODIGO'])
                                        : null),
                                decoration: InputDecoration(
                                  labelText: 'Grupo Principal (GRUPO_1)',
                                  filled: true,
                                  fillColor: Colors.grey[50],
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 14),
                                ),
                                items: _grupos.map((g) {
                                  final id = int.tryParse((g['codigo'] ??
                                              g['G1_CODIGO'] ??
                                              0)
                                          .toString()) ??
                                      0;
                                  final nome = (g['nome'] ??
                                          g['G1_NOME'] ??
                                          'GERAL')
                                      .toString();
                                  return DropdownMenuItem<int>(
                                    value: id,
                                    child: Text(
                                      '$id - $nome',
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    _aoMudarGrupo(val);
                                  }
                                },
                              ),
                            ),
                            // 6. DROPDOWN 2: SUBGRUPO (GRUPOS)
                            SizedBox(
                              width: fw(240),
                              child: DropdownButtonFormField<int>(
                                isExpanded: true,
                                value: _subgrupos.any((s) =>
                                        (s['codigo'] ?? s['GRU_CODIGO']) ==
                                        _subgrupoSelecionadoId)
                                    ? _subgrupoSelecionadoId
                                    : (_subgrupos.isNotEmpty
                                        ? (_subgrupos.first['codigo'] ??
                                            _subgrupos.first['GRU_CODIGO'])
                                        : null),
                                decoration: InputDecoration(
                                  labelText: _carregandoSubgrupos
                                      ? 'Carregando Subgrupos...'
                                      : 'Subgrupo (GRUPOS)',
                                  filled: true,
                                  fillColor: Colors.grey[50],
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 14),
                                ),
                                items: _subgrupos.map((sub) {
                                  final id = int.tryParse((sub['codigo'] ??
                                              sub['GRU_CODIGO'] ??
                                              0)
                                          .toString()) ??
                                      0;
                                  final nome = (sub['nome'] ??
                                          sub['GRU_DESCRICAO'] ??
                                          sub['GRU_NOME'] ??
                                          'GERAL')
                                      .toString();
                                  return DropdownMenuItem<int>(
                                    value: id,
                                    child: Text(
                                      '$id - $nome',
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  setState(() => _subgrupoSelecionadoId = val);
                                },
                              ),
                            ),
                            // 7. DROPDOWN DE UNIDADE DE MEDIDA
                            SizedBox(
                              width: fw(130),
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                value: _unidadeSelecionada,
                                decoration: InputDecoration(
                                  labelText: 'Unidade',
                                  filled: true,
                                  fillColor: Colors.grey[50],
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 14),
                                ),
                                items: _unidades
                                    .map((u) => DropdownMenuItem(
                                          value: u,
                                          child: Text(u),
                                        ))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _unidadeSelecionada = val);
                                  }
                                },
                              ),
                            ),
                            // 8. DROPDOWN DE SITUAÇÃO / ESTADO
                            SizedBox(
                              width: fw(140),
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                value: _estadoSelecionado,
                                decoration: InputDecoration(
                                  labelText: 'Situação',
                                  filled: true,
                                  fillColor: Colors.grey[50],
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide:
                                        BorderSide(color: Colors.grey.shade300),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 14),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                      value: 'ATIVO',
                                      child: Text('ATIVO',
                                          style: TextStyle(
                                              color: Colors.green,
                                              fontWeight: FontWeight.bold))),
                                  DropdownMenuItem(
                                      value: 'INATIVO',
                                      child: Text('INATIVO',
                                          style: TextStyle(
                                              color: Colors.red,
                                              fontWeight: FontWeight.bold))),
                                ],
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _estadoSelecionado = val);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // SEÇÃO 2: PREÇOS E CUSTOS
                      _buildSectionCard(
                        title: 'Preços e Custos',
                        icon: Icons.payments_outlined,
                        content: Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: [
                            _buildTextField(
                              label: 'Preço de Custo (R\$)',
                              controller: _custoController,
                              width: fw(160),
                              isDecimal: true,
                              helperText: 'Ex: 25,00',
                            ),
                            _buildTextField(
                              label: '* Preço de Venda (R\$)',
                              controller: _precoVistaController,
                              width: fw(175),
                              isDecimal: true,
                              isRequired: true,
                              helperText: 'Ex: 49,90',
                              onChanged: _aoAlterarPrecoVista,
                            ),
                            _buildTextField(
                              label: 'Preço Dinheiro / PIX (R\$)',
                              controller: _precoDinheiroController,
                              width: fw(175),
                              isDecimal: true,
                              helperText: 'Ex: 45,00',
                            ),
                            _buildTextField(
                              label: 'Preço A Prazo / Cartão (R\$)',
                              controller: _precoPrazoController,
                              width: fw(175),
                              isDecimal: true,
                              helperText: 'Ex: 54,90',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // SEÇÃO 3: ESTOQUE E OBSERVAÇÕES
                      _buildSectionCard(
                        title: 'Estoque e Detalhes',
                        icon: Icons.warehouse_outlined,
                        content: Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: [
                            _buildTextField(
                              label: 'Estoque Atual',
                              controller: _quantidadeController,
                              width: fw(170),
                              isDecimal: true,
                              helperText: 'Saldo físico',
                            ),
                            _buildTextField(
                              label: 'Estoque Mínimo',
                              controller: _quantMinimaController,
                              width: fw(170),
                              isDecimal: true,
                              helperText: 'Alerta de reposição',
                            ),
                            _buildTextField(
                              label: 'Observações / Notas',
                              controller: _obsController,
                              width: double.infinity,
                              maxLines: 2,
                              helperText: 'Anotações complementares',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
      ),
      actionsPadding: EdgeInsets.symmetric(
          horizontal: isMobile ? 16 : 24, vertical: isMobile ? 12 : 24),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(
            'Cancelar',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.primaryColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            elevation: 0,
          ),
          onPressed: _isSaving ? null : _salvar,
          child: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : Text(
                  isNovo ? 'Guardar Produto' : 'Guardar Alterações',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
        ),
      ],
    );
  }
}
