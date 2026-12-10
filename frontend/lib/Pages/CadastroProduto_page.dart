import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/Services/ConciliacaoFiscalService.dart';
import 'package:pdv_portal/Pages/RelatorioComparativoEstoque_page.dart';
import 'dart:convert';
import 'dart:io' as io;
import 'package:file_picker/file_picker.dart';
import 'package:pdv_portal/Services/DatasetService.dart';
import 'package:pdv_portal/Pages/Tamanhos_page.dart';
import 'package:pdv_portal/Services/ZebraPrinterService.dart';
import 'package:pdv_portal/Services/TamanhoService.dart';
import 'package:pdv_portal/Services/GradeService.dart';
import 'package:pdv_portal/Services/GrupoSubGrupoService.dart';
import 'package:pdv_portal/Services/ModeloService.dart';
import 'package:pdv_portal/Services/FornecedorService.dart';
import 'package:pdv_portal/Components/ImpressaoEtiquetasZebraDialog.dart';
import 'package:pdv_portal/Components/AuthPermissionDialog.dart';
import 'package:pdv_portal/Utils/UpperCaseTextFormatter.dart';

class CadastroProdutoPage extends StatefulWidget {
  final Produtos? produtoEdicao;

  const CadastroProdutoPage({Key? key, this.produtoEdicao}) : super(key: key);

  @override
  State<CadastroProdutoPage> createState() => _CadastroProdutoPageState();
}

class _CadastroProdutoPageState extends State<CadastroProdutoPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _produtoService = ProdutosService();
  final _grupoService = GrupoSubGrupoService();
  final _modeloService = ModeloService();
  final DateFormat _date = DateFormat('dd/MM/yyyy');
  final NumberFormat _money =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  late TabController _tabController;

  // DADOS GERAIS & CLASSIFICAÇÃO
  late final TextEditingController _codigoController;
  late final TextEditingController _nomeController;
  late final TextEditingController _marcaController;
  late final TextEditingController _colecaoController;
  late final TextEditingController _referenciaController;
  late final TextEditingController _corController;
  late final TextEditingController _codBarraController;
  late final TextEditingController _abcController;
  late final TextEditingController _fabricanteController;
  late final TextEditingController _localController;
  late final TextEditingController _dataAlteracaoController;

  // DADOS ESPECÍFICOS (ESTOQUE E CUSTOS)
  late final TextEditingController _quantidadeController;
  late final TextEditingController _quantMinimaController;
  late final TextEditingController _embalagemController;
  late final TextEditingController _validadeController;
  late final TextEditingController _precoVistaController;
  late final TextEditingController _precoPrazoController;
  late final TextEditingController _custoController;
  late final TextEditingController _custoMedioController;
  late final TextEditingController _precoSugeridoController;
  late final TextEditingController _precoDinheiroController;

  // DADOS FISCAIS & CONCILIAÇÃO
  late final TextEditingController _ncmController;
  late final TextEditingController _cfopController;
  late final TextEditingController _cestController;
  late final TextEditingController _gtinController;
  late final TextEditingController _proCodFiscalController;
  late final TextEditingController _descFiscalController;

  bool _isSaving = false;
  bool _isLoadingDados = true;

  // Listas de Hierarquia (Grupo -> Subgrupo -> Modelo)
  List<Map<String, dynamic>> _grupos = [];
  List<Map<String, dynamic>> _subgrupos = [];
  List<Map<String, dynamic>> _modelos = [];

  int? _grupoSelecionado;
  int? _subgrupoSelecionado;
  int? _modeloSelecionado;

  List<Map<String, dynamic>> _fornecedores = [];
  int? _fornecedorSelecionadoCodigo;

  String _balancaSelecionada = 'N';
  String _estadoSelecionado = 'ATIVO';
  String _proFiscalGerar = 'S';
  String _proEmitirNegativo = 'N';
  String _unidadeSelecionada = 'UN';

  // ESTADOS DE IMAGEM & GRADE
  String? _imagemBase64Original;
  String? _imagemBase64Nova;
  String? _extensaoNova;
  bool _carregandoFoto = false;
  List<Map<String, dynamic>> _gradesProduto = [];
  List<Map<String, dynamic>> _tamanhosGlobais = [];

  double _margemCalculada = 0.0;

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  Color _getTextColorForBackground(Color bg) {
    return bg.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _inicializarControladores();
    _carregarTudo();
  }

  void _inicializarControladores() {
    final p = widget.produtoEdicao;

    _codigoController =
        TextEditingController(text: p != null ? p.codigo.toString() : 'NOVO');
    _nomeController = TextEditingController(text: p?.nome ?? '');
    _marcaController = TextEditingController(text: p?.fabricante ?? '');
    _colecaoController = TextEditingController();
    _referenciaController = TextEditingController();
    _corController = TextEditingController();
    _codBarraController = TextEditingController(text: p?.codbarra ?? '');
    _abcController = TextEditingController(text: p?.abc ?? '');
    _fabricanteController = TextEditingController(text: p?.fabricante ?? '');
    _localController = TextEditingController(text: p?.local ?? 'GERAL');
    _dataAlteracaoController =
        TextEditingController(text: _date.format(DateTime.now()));

    _quantidadeController = TextEditingController(
        text: p != null ? p.quantidade.toStringAsFixed(2) : '0.00');
    _quantMinimaController = TextEditingController(
        text: p != null ? p.quantidadem.toStringAsFixed(2) : '0.00');
    _embalagemController = TextEditingController(text: p?.embalagem ?? 'UN');
    _validadeController = TextEditingController(
        text: p != null ? p.dias_validade.toString() : '0');

    _precoVistaController = TextEditingController(
        text: p != null ? p.valor.toStringAsFixed(2) : '0.00');
    _precoPrazoController = TextEditingController(
        text: p != null ? p.valorv_prazo.toStringAsFixed(2) : '0.00');
    _custoController = TextEditingController(
        text: p != null ? p.valorc.toStringAsFixed(2) : '0.00');
    _custoMedioController = TextEditingController(
        text: p != null ? p.valorcm.toStringAsFixed(2) : '0.00');
    _precoSugeridoController = TextEditingController(
        text: p != null ? p.valors.toStringAsFixed(2) : '0.00');
    _precoDinheiroController = TextEditingController(
        text: p != null ? p.valor_dinheiro.toStringAsFixed(2) : '0.00');

    _ncmController = TextEditingController(text: p?.ncm ?? '');
    _cfopController = TextEditingController(text: p?.cfop ?? '');
    _cestController = TextEditingController(text: p?.cest ?? '');
    _gtinController = TextEditingController(text: p?.gtin ?? 'SEM GTIN');
    _proCodFiscalController = TextEditingController(
        text: p?.proCodFiscal != null && p!.proCodFiscal! > 0
            ? p.proCodFiscal.toString()
            : '');
    _descFiscalController = TextEditingController(text: p?.descFiscal ?? '');

    _balancaSelecionada = (p?.balanca == 'S') ? 'S' : 'N';
    _estadoSelecionado = (p?.estado == 'INATIVO') ? 'INATIVO' : 'ATIVO';
    _proFiscalGerar = (p?.proFiscalGerar == 'N') ? 'N' : 'S';
    _proEmitirNegativo = (p?.proEmitirNegativo == 'S') ? 'S' : 'N';
    _unidadeSelecionada = p?.embalagem ?? 'UN';

    _custoController.addListener(_recalcularMargem);
    _precoVistaController.addListener(_recalcularMargem);
    _recalcularMargem();
  }

  void _recalcularMargem() {
    final custo = _parseNum(_custoController.text);
    final venda = _parseNum(_precoVistaController.text);
    if (custo > 0 && venda > 0) {
      setState(() {
        _margemCalculada = ((venda - custo) / custo) * 100.0;
      });
    } else {
      setState(() {
        _margemCalculada = 0.0;
      });
    }
  }

  Future<void> _carregarTudo() async {
    setState(() => _isLoadingDados = true);
    try {
      await Future.wait([
        _carregarGrupos(),
        _carregarFornecedores(),
        _carregarTamanhosGlobais(),
      ]);

      if (widget.produtoEdicao != null) {
        final cod = widget.produtoEdicao!.codigo;
        await Future.wait([
          _carregarDadosExtrasProduto(cod),
          _carregarFotoProdutoExistente(cod),
          _carregarGradesProduto(cod),
        ]);
      }
    } catch (e) {
      _mostrarErro('Erro ao carregar dados iniciais: $e');
    } finally {
      if (mounted) setState(() => _isLoadingDados = false);
    }
  }

  Future<void> _carregarGrupos() async {
    try {
      final list = await _grupoService.fetchGrupos();
      if (!mounted) return;
      setState(() {
        _grupos = list;
        if (_grupos.isNotEmpty && _grupoSelecionado == null) {
          _grupoSelecionado = int.tryParse(
              (_grupos.first['codigo'] ?? _grupos.first['G1_CODIGO'] ?? 1)
                  .toString());
        }
      });
      if (_grupoSelecionado != null) {
        await _carregarSubgrupos(_grupoSelecionado);
      }
    } catch (_) {}
  }

  Future<void> _carregarSubgrupos(int? grupoId) async {
    try {
      final list = await _grupoService.fetchSubgrupos(grupo: grupoId);
      if (!mounted) return;
      setState(() {
        _subgrupos = list;
        if (_subgrupos.isNotEmpty) {
          final existe = _subgrupos.any((s) =>
              (int.tryParse(
                      (s['codigo'] ?? s['GRU_CODIGO'] ?? 0).toString()) ??
                  0) ==
              _subgrupoSelecionado);
          if (!existe) {
            _subgrupoSelecionado = int.tryParse(
                (_subgrupos.first['codigo'] ?? _subgrupos.first['GRU_CODIGO'] ?? 1)
                    .toString());
          }
        } else {
          _subgrupoSelecionado = null;
        }
      });
      await _carregarModelos(_grupoSelecionado, _subgrupoSelecionado);
    } catch (_) {}
  }

  Future<void> _carregarModelos(int? grupoId, int? subgrupoId) async {
    try {
      final list = await _modeloService.fetchModelos(
        grupo: grupoId,
        subgrupo: subgrupoId,
      );
      if (!mounted) return;
      setState(() {
        _modelos = list;
        if (_modelos.isNotEmpty) {
          final existe = _modelos.any((m) =>
              (int.tryParse(
                      (m['codigo'] ?? m['MOD_CODIGO'] ?? 0).toString()) ??
                  0) ==
              _modeloSelecionado);
          if (!existe) {
            _modeloSelecionado = null;
          }
        } else {
          _modeloSelecionado = null;
        }
      });
    } catch (_) {}
  }

  Future<void> _carregarFornecedores() async {
    try {
      final res = await FornecedorService().fetchFornecedores();
      if (!mounted) return;
      setState(() {
        _fornecedores = res;
        if (widget.produtoEdicao != null) {
          final codFor = widget.produtoEdicao!.pro_for;
          if (codFor > 0) _fornecedorSelecionadoCodigo = codFor;
        }
        if (_fornecedores.isNotEmpty && _fornecedorSelecionadoCodigo == null) {
          final firstCod = _getFornecedorCodigo(_fornecedores.first);
          _fornecedorSelecionadoCodigo = firstCod > 0 ? firstCod : 1;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _fornecedores = [
            {'codigo': 1, 'FOR_CODIGO': 1, 'razao': 'FORNECEDOR GERAL'}
          ];
          _fornecedorSelecionadoCodigo = 1;
        });
      }
    }
  }

  Future<void> _carregarDadosExtrasProduto(int cod) async {
    try {
      final pData = await _produtoService.fetchProduto(cod);
      if (mounted && pData != null) {
        final int g1 = pData.grupo1 > 0 ? pData.grupo1 : pData.grupo;
        final int sub = pData.categoria;
        final int mod = pData.modelo;

        setState(() {
          if (g1 > 0) _grupoSelecionado = g1;
          if (sub > 0) _subgrupoSelecionado = sub;
          if (mod > 0) _modeloSelecionado = mod;

          if (_marcaController.text.isEmpty && pData.marca.isNotEmpty) {
            _marcaController.text = pData.marca.trim();
          }
          if (pData.colecao.isNotEmpty) {
            _colecaoController.text = pData.colecao.trim();
          }
          if (pData.referencia.isNotEmpty) {
            _referenciaController.text = pData.referencia.trim();
          }
          if (pData.cor.isNotEmpty) {
            _corController.text = pData.cor.trim();
          }
        });

        if (_grupoSelecionado != null && _grupoSelecionado! > 0) {
          await _carregarSubgrupos(_grupoSelecionado);
          if (sub > 0) _subgrupoSelecionado = sub;
          await _carregarModelos(_grupoSelecionado, _subgrupoSelecionado);
          if (mod > 0) _modeloSelecionado = mod;
        }
      }
    } catch (_) {}
  }

  Future<void> _carregarTamanhosGlobais() async {
    try {
      final res = await TamanhoService().fetchTamanhos();
      if (mounted) setState(() => _tamanhosGlobais = res);
    } catch (_) {}
  }

  Future<void> _carregarGradesProduto(int codProduto) async {
    try {
      final res = await GradeService().fetchGradesProduto(codProduto);
      if (!mounted) return;
      setState(() => _gradesProduto = res);
    } catch (_) {}
  }

  Future<void> _carregarFotoProdutoExistente(int codigo) async {
    setState(() => _carregandoFoto = true);
    try {
      final foto = await _produtoService.fetchFotoProduto(codigo);
      if (mounted && foto != null && foto.isNotEmpty) {
        setState(() => _imagemBase64Original = foto);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _carregandoFoto = false);
    }
  }

  int _getFornecedorCodigo(Map<String, dynamic> f) {
    for (var key in ['FOR_CODIGO', 'codigo', 'FOR_COD', 'id']) {
      if (f.containsKey(key)) {
        final val = int.tryParse(f[key].toString());
        if (val != null && val > 0) return val;
      }
    }
    return 1;
  }

  String _getFornecedorNome(Map<String, dynamic> f, int cod) {
    for (var key in ['razao', 'FOR_RAZAO', 'nome', 'FOR_NOME', 'fantasia']) {
      if (f.containsKey(key)) {
        final str = f[key]?.toString().trim();
        if (str != null && str.isNotEmpty && str != 'null') return str;
      }
    }
    return 'Fornecedor #$cod';
  }

  int _getTamanhoCodigo(Map<String, dynamic> t) {
    for (var key in ['TAM_CODIGO', 'codigo', 'id', 'tam']) {
      if (t.containsKey(key)) {
        final val = int.tryParse(t[key].toString());
        if (val != null && val > 0) return val;
      }
    }
    return 1;
  }

  String _getTamanhoNome(Map<String, dynamic> t, int cod) {
    for (var key in ['TAM_TAMANHO', 'tamanho', 'sigla', 'TAM_SIGLA', 'nome']) {
      if (t.containsKey(key)) {
        final str = t[key]?.toString().trim();
        if (str != null && str.isNotEmpty && str != 'null') return str;
      }
    }
    return 'Tamanho #$cod';
  }

  double _parseNum(String val) =>
      double.tryParse(val.replaceAll('.', '').replaceAll(',', '.')) ?? 0.0;
  int _parseInt(String val) => int.tryParse(val.replaceAll(',', '.')) ?? 0;

  Future<void> _abrirCadastroRapidoModelo() async {
    final txtNome = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final primColor = _getPrimaryColor();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.style, color: primColor),
            const SizedBox(width: 10),
            const Text('Novo Modelo',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cadastre um modelo para classificar seus produtos (ex: Wide Leg, Skinny, Flare, Midi, Boxer, Casual).',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: txtNome,
                autofocus: true,
                inputFormatters: [UpperCaseTextFormatter()],
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Nome do Modelo *',
                  hintText: 'Ex: WIDE LEG',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Informe o nome do modelo' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: primColor),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                final payload = {
                  'nome': txtNome.text.trim().toUpperCase(),
                  'grupo': _grupoSelecionado ?? 0,
                  'subgrupo': _subgrupoSelecionado ?? 0,
                };
                final res = await _modeloService.criarModelo(payload);
                Navigator.pop(ctx);
                await _carregarModelos(
                    _grupoSelecionado, _subgrupoSelecionado);
                if (res != null) {
                  final novoId = int.tryParse(
                      (res['codigo'] ?? res['MOD_CODIGO'] ?? 0).toString());
                  if (novoId != null && novoId > 0) {
                    setState(() => _modeloSelecionado = novoId);
                  }
                }
                _mostrarSucesso('Modelo cadastrado com sucesso!');
              } catch (e) {
                _mostrarErro('Erro ao salvar modelo: $e');
              }
            },
            child: const Text('Salvar Modelo',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirCadastroRapidoFornecedor() async {
    final txtRazao = TextEditingController();
    final txtFantasia = TextEditingController();
    final txtCnpj = TextEditingController();
    final txtFone = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Novo Fornecedor',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: txtRazao,
                  decoration: const InputDecoration(
                      labelText: 'Razão Social *', border: OutlineInputBorder()),
                  validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: txtFantasia,
                  decoration: const InputDecoration(
                      labelText: 'Nome Fantasia', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: txtCnpj,
                  decoration: const InputDecoration(
                      labelText: 'CNPJ / CPF', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: txtFone,
                  decoration: const InputDecoration(
                      labelText: 'Telefone', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child:
                  const Text('Cancelar', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _getPrimaryColor()),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                final novoCod = await DatasetService.obterProximoCodigo(
                    'FORNECEDORES', 'FOR_CODIGO');
                final sql =
                    "INSERT INTO FORNECEDORES (FOR_CODIGO, FOR_NOME, FOR_RAZAO_SOCIAL, FOR_FANTASIA, FOR_CNPJ, FOR_FONE) VALUES ($novoCod, '${txtRazao.text.trim().replaceAll("'", "''")}', '${txtRazao.text.trim().replaceAll("'", "''")}', '${txtFantasia.text.trim().replaceAll("'", "''")}', '${txtCnpj.text.trim()}', '${txtFone.text.trim()}')";
                await DatasetService.execute(sql);
                await _carregarFornecedores();
                setState(() {
                  _fornecedorSelecionadoCodigo = novoCod;
                });
                if (mounted) Navigator.pop(ctx);
                _mostrarSucesso('Fornecedor cadastrado com sucesso!');
              } catch (e) {
                _mostrarErro('Erro ao salvar fornecedor: $e');
              }
            },
            child: const Text('Salvar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _selecionarImagem() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png'],
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        final filePath = result.files.single.path!;
        final file = io.File(filePath);
        final bytes = await file.readAsBytes();
        final base64String = base64Encode(bytes);
        final extension = filePath.split('.').last.toLowerCase();

        setState(() {
          _imagemBase64Nova = base64String;
          _extensaoNova = extension;
        });
      }
    } catch (e) {
      _mostrarErro("Erro ao selecionar imagem: $e");
    }
  }

  Future<void> _abrirAdicionarVariacaoGrade() async {
    if (widget.produtoEdicao == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Salve o produto antes de adicionar variações de grade.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_tamanhosGlobais.isEmpty) {
      await _carregarTamanhosGlobais();
    }

    if (_tamanhosGlobais.isEmpty) {
      _mostrarErro('Nenhum tamanho global cadastrado.');
      return;
    }

    int? tamanhoSelecionado = _getTamanhoCodigo(_tamanhosGlobais.first);
    final txtValorVista = TextEditingController(text: _precoVistaController.text);
    final txtValorDinheiro =
        TextEditingController(text: _precoDinheiroController.text);
    final txtValorPrazo = TextEditingController(text: _precoPrazoController.text);
    final txtQuantidade = TextEditingController(text: '1.00');
    final txtCor = TextEditingController(text: _corController.text.trim());
    bool permissaoQtdConcedida = false;
    final formKey = GlobalKey<FormState>();

    final proCod = widget.produtoEdicao!.codigo;
    final txtCodBarra = TextEditingController(
      text: ZebraPrinterService.gerarEan13(
          proCodigo: proCod, tamCodigo: tamanhoSelecionado),
    );

    await showDialog(
      context: context,
      builder: (ctx) {
        final primColor = _getPrimaryColor();
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Adicionar Variação de Grade',
              style: TextStyle(fontWeight: FontWeight.bold)),
          content: StatefulBuilder(builder: (context, setDialogState) {
            return Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Builder(
                      builder: (context) {
                        final List<DropdownMenuItem<int>> itensTam = [];
                        final Set<int> idsTam = {};
                        for (var t in _tamanhosGlobais) {
                          final int cod = _getTamanhoCodigo(t);
                          if (cod > 0 && !idsTam.contains(cod)) {
                            idsTam.add(cod);
                            final String label = _getTamanhoNome(t, cod);
                            itensTam.add(DropdownMenuItem<int>(
                              value: cod,
                              child: Text(label,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                            ));
                          }
                        }
                        if (tamanhoSelecionado != null &&
                            tamanhoSelecionado! > 0 &&
                            !idsTam.contains(tamanhoSelecionado!)) {
                          itensTam.insert(
                              0,
                              DropdownMenuItem<int>(
                                value: tamanhoSelecionado,
                                child: Text('Tamanho #$tamanhoSelecionado',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                              ));
                          idsTam.add(tamanhoSelecionado!);
                        }
                        final int? valorValido = (tamanhoSelecionado != null &&
                                idsTam.contains(tamanhoSelecionado!))
                            ? tamanhoSelecionado
                            : (itensTam.isNotEmpty
                                ? itensTam.first.value
                                : null);

                        return DropdownButtonFormField<int>(
                          key: ValueKey('dd_modal_tamanho_${valorValido}_${itensTam.length}'),
                          value: valorValido,
                          decoration: const InputDecoration(
                              labelText: 'Tamanho *',
                              border: OutlineInputBorder()),
                          items: itensTam,
                          onChanged: (v) {
                            setDialogState(() {
                              tamanhoSelecionado = v;
                              if (v != null &&
                                  (txtCodBarra.text.isEmpty ||
                                      txtCodBarra.text.startsWith('789'))) {
                                txtCodBarra.text =
                                    ZebraPrinterService.gerarEan13(
                                        proCodigo: proCod, tamCodigo: v);
                              }
                            });
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: txtCor,
                      decoration: const InputDecoration(
                        labelText: 'Cor da Variação (ex: Azul, Preto, Branco)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: txtCodBarra,
                      decoration: InputDecoration(
                        labelText: 'Código de Barras Específico da Grade',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.qr_code),
                          tooltip: 'Gerar EAN-13 Único',
                          onPressed: () {
                            setDialogState(() {
                              txtCodBarra.text = ZebraPrinterService.gerarEan13(
                                proCodigo: proCod,
                                tamCodigo: tamanhoSelecionado,
                              );
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: txtValorVista,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Preço à Vista *',
                          prefixText: 'R\$ ',
                          border: OutlineInputBorder()),
                      validator: (v) =>
                          v!.trim().isEmpty ? 'Obrigatório' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: txtValorDinheiro,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Preço Dinheiro *',
                          prefixText: 'R\$ ',
                          border: OutlineInputBorder()),
                      validator: (v) =>
                          v!.trim().isEmpty ? 'Obrigatório' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: txtValorPrazo,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Preço à Prazo *',
                          prefixText: 'R\$ ',
                          border: OutlineInputBorder()),
                      validator: (v) =>
                          v!.trim().isEmpty ? 'Obrigatório' : null,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: txtQuantidade,
                            keyboardType: TextInputType.number,
                            readOnly: !permissaoQtdConcedida,
                            decoration: InputDecoration(
                              labelText: 'Quantidade / Estoque (Permissão)',
                              border: const OutlineInputBorder(),
                              filled: !permissaoQtdConcedida,
                              fillColor: !permissaoQtdConcedida
                                  ? Colors.grey.shade200
                                  : Colors.white,
                              suffixIcon: Icon(
                                permissaoQtdConcedida
                                    ? Icons.lock_open
                                    : Icons.lock,
                                color: permissaoQtdConcedida
                                    ? Colors.green
                                    : Colors.red,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(
                            permissaoQtdConcedida
                                ? Icons.lock_open_rounded
                                : Icons.lock_rounded,
                            color: permissaoQtdConcedida
                                ? Colors.green
                                : Colors.red,
                          ),
                          tooltip: 'Autorizar Alteração de Estoque',
                          onPressed: () async {
                            final autorizou =
                                await AuthPermissionDialog.checkPermission(
                              context,
                              'PERM_ALTERAR_ESTOQUE',
                              title: 'Permissão para Alterar Estoque da Grade',
                            );
                            if (autorizou) {
                              setDialogState(() {
                                permissaoQtdConcedida = true;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child:
                  const Text('Cancelar', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primColor),
              onPressed: () async {
                if (!formKey.currentState!.validate() ||
                    tamanhoSelecionado == null) return;
                final valVista = _parseNum(txtValorVista.text);
                final valDinheiro = _parseNum(txtValorDinheiro.text);
                final valPrazo = _parseNum(txtValorPrazo.text);
                final qtdVal = _parseNum(txtQuantidade.text);
                final corVal = txtCor.text.trim();

                Navigator.pop(ctx);
                try {
                  final proCod = widget.produtoEdicao!.codigo;
                  final gCodBarra = txtCodBarra.text.trim().isNotEmpty
                      ? txtCodBarra.text.trim()
                      : ZebraPrinterService.gerarEan13(
                          proCodigo: proCod,
                          tamCodigo: tamanhoSelecionado!);

                  await GradeService().salvarGrade({
                    'codigo': 0,
                    'pro': proCod,
                    'tam': tamanhoSelecionado,
                    'cor': corVal,
                    'gra_cor': corVal,
                    'valor': valVista,
                    'valor_dinheiro': valDinheiro,
                    'valor_prazo': valPrazo,
                    'quantidade': qtdVal,
                    'gra_quantidade': qtdVal,
                    'codbarra': gCodBarra,
                    'gra_codbarra': gCodBarra,
                  });

                  _mostrarSucesso('Variação de grade adicionada.');
                  _carregarGradesProduto(proCod);
                } catch (e) {
                  _mostrarErro('Erro ao adicionar variação: $e');
                }
              },
              child: const Text('Adicionar',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _abrirEditarVariacaoGrade(Map<String, dynamic> g) async {
    final int graCodigo = int.tryParse(
            (g['GRA_CODIGO'] ?? g['gra_codigo'] ?? g['codigo'] ?? 0).toString()) ??
        0;
    final int tamId = int.tryParse(
            (g['GRA_TAM'] ?? g['tam'] ?? g['TAM_CODIGO'] ?? 1).toString()) ??
        1;
    final String tamanhoNome =
        (g['TAM_TAMANHO'] ?? g['tamanho'] ?? 'Tamanho').toString();

    final double valorVista = (g['valor'] ?? g['GRA_VALOR'] ?? 0.0).toDouble();
    final double valorDinheiro =
        (g['valor_dinheiro'] ?? g['GRA_VALOR_DINHEIRO'] ?? 0.0).toDouble();
    final double valorPrazo =
        (g['valor_prazo'] ?? g['GRA_VALOR_PRAZO'] ?? 0.0).toDouble();
    final double qtdOriginal =
        (g['quantidade'] ?? g['GRA_QUANTIDADE'] ?? 1.0).toDouble();
    final String codBarraOriginal =
        (g['codbarra'] ?? g['GRA_CODBARRA'] ?? '').toString();
    final String corOriginal =
        (g['cor'] ?? g['GRA_COR'] ?? '').toString();

    final txtValorVista = TextEditingController(
        text: valorVista.toStringAsFixed(2).replaceAll('.', ','));
    final txtValorDinheiro = TextEditingController(
        text: valorDinheiro.toStringAsFixed(2).replaceAll('.', ','));
    final txtValorPrazo = TextEditingController(
        text: valorPrazo.toStringAsFixed(2).replaceAll('.', ','));
    final txtQuantidade = TextEditingController(
        text: qtdOriginal.toStringAsFixed(2).replaceAll('.', ','));
    final txtCodBarra = TextEditingController(text: codBarraOriginal);
    final txtCor = TextEditingController(text: corOriginal);

    bool permissaoQtdConcedida = false;
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) {
        final primColor = _getPrimaryColor();
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Editar Variação ($tamanhoNome)',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          content: StatefulBuilder(builder: (context, setDialogState) {
            return Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: txtCor,
                      decoration: const InputDecoration(
                        labelText: 'Cor da Variação (ex: Azul, Preto, Branco)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: txtCodBarra,
                      decoration: InputDecoration(
                        labelText: 'Código de Barras Específico',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.qr_code),
                          onPressed: () {
                            setDialogState(() {
                              txtCodBarra.text = ZebraPrinterService.gerarEan13(
                                proCodigo: widget.produtoEdicao!.codigo,
                                tamCodigo: tamId,
                              );
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: txtValorVista,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Preço à Vista *',
                          prefixText: 'R\$ ',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: txtValorDinheiro,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Preço Dinheiro *',
                          prefixText: 'R\$ ',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: txtValorPrazo,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Preço à Prazo *',
                          prefixText: 'R\$ ',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: txtQuantidade,
                            keyboardType: TextInputType.number,
                            readOnly: !permissaoQtdConcedida,
                            decoration: InputDecoration(
                              labelText: 'Quantidade / Estoque (Permissão)',
                              border: const OutlineInputBorder(),
                              filled: !permissaoQtdConcedida,
                              fillColor: !permissaoQtdConcedida
                                  ? Colors.grey.shade200
                                  : Colors.white,
                              suffixIcon: Icon(
                                permissaoQtdConcedida
                                    ? Icons.lock_open
                                    : Icons.lock,
                                color: permissaoQtdConcedida
                                    ? Colors.green
                                    : Colors.red,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(
                            permissaoQtdConcedida
                                ? Icons.lock_open_rounded
                                : Icons.lock_rounded,
                            color: permissaoQtdConcedida
                                ? Colors.green
                                : Colors.red,
                          ),
                          tooltip: 'Autorizar Alteração de Estoque',
                          onPressed: () async {
                            final autorizou =
                                await AuthPermissionDialog.checkPermission(
                              context,
                              'PERM_ALTERAR_ESTOQUE',
                              title: 'Permissão para Alterar Estoque da Grade',
                            );
                            if (autorizou) {
                              setDialogState(() {
                                permissaoQtdConcedida = true;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child:
                  const Text('Cancelar', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primColor),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final vVista = _parseNum(txtValorVista.text);
                final vDin = _parseNum(txtValorDinheiro.text);
                final vPrazo = _parseNum(txtValorPrazo.text);
                final qVal = _parseNum(txtQuantidade.text);
                final corVal = txtCor.text.trim();

                Navigator.pop(ctx);
                try {
                  final proCod = widget.produtoEdicao!.codigo;
                  await GradeService().salvarGrade({
                    'codigo': graCodigo,
                    'pro': proCod,
                    'tam': tamId,
                    'cor': corVal,
                    'gra_cor': corVal,
                    'valor': vVista,
                    'valor_dinheiro': vDin,
                    'valor_prazo': vPrazo,
                    'quantidade': qVal,
                    'gra_quantidade': qVal,
                    'codbarra': txtCodBarra.text.trim(),
                    'gra_codbarra': txtCodBarra.text.trim(),
                  });
                  _mostrarSucesso('Variação de grade atualizada.');
                  _carregarGradesProduto(proCod);
                } catch (e) {
                  _mostrarErro('Erro ao atualizar variação: $e');
                }
              },
              child: const Text('Salvar',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _removerGradeItem(int graCodigo) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir Variação'),
        content: const Text(
            'Deseja realmente remover esta variação de tamanho do produto?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child:
                  const Text('Cancelar', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red[700]),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      await GradeService().deletarGrade(graCodigo);
      _mostrarSucesso('Variação de grade removida.');
      _carregarGradesProduto(widget.produtoEdicao!.codigo);
    } catch (e) {
      _mostrarErro('Erro ao excluir variação: $e');
    }
  }

  Future<void> _salvar({bool fecharAposSalvar = true}) async {
    if (!_formKey.currentState!.validate()) {
      _mostrarErro("Verifique os campos obrigatórios em vermelho.");
      return;
    }
    if (_subgrupoSelecionado == null) {
      _mostrarErro('Por favor, selecione um Subgrupo.');
      return;
    }

    setState(() => _isSaving = true);

    int codigoAtual = widget.produtoEdicao?.codigo ??
        int.tryParse(_codigoController.text.trim()) ??
        0;
    if (codigoAtual <= 0) {
      if (widget.produtoEdicao == null) {
        codigoAtual =
            await DatasetService.obterProximoCodigo('PRODUTOS', 'PRO_CODIGO');
        _codigoController.text = codigoAtual.toString();
      } else {
        _mostrarErro('O código do produto deve ser maior que 0.');
        setState(() => _isSaving = false);
        return;
      }
    }

    final dataHoje = DateFormat('yyyy-MM-dd').format(DateTime.now());

    final payload = {
      "Codigo": codigoAtual,
      "pro_codigo": codigoAtual,
      "Est": 0,
      "CodFor": _fornecedorSelecionadoCodigo ?? 1,
      "Fabricante": _marcaController.text.trim(),
      "Quantidadem": _parseNum(_quantMinimaController.text),
      "Quantidade": _parseNum(_quantidadeController.text),
      "Valorv": _parseNum(_precoVistaController.text),
      "Valorcm": _parseNum(_custoMedioController.text),
      "Valorc": _parseNum(_custoController.text),
      "Valorl": 0,
      "Valorf": 0,
      "Quantidadef": 0,
      "Local": _localController.text.trim(),
      "Embalagem": _unidadeSelecionada,
      "Datauc": dataHoje,
      "Gru": _subgrupoSelecionado,
      "pro_gru": _subgrupoSelecionado,
      "pro_grupo1": _grupoSelecionado ?? 0,
      "pro_modelo": _modeloSelecionado ?? 0,
      "pro_marca": _marcaController.text.trim(),
      "pro_colecao": _colecaoController.text.trim(),
      "pro_referencia": _referenciaController.text.trim(),
      "Descricao": _nomeController.text.trim(),
      "Dataua": dataHoje,
      "Abc": _abcController.text.trim(),
      "Codbarra": _codBarraController.text.trim(),
      "Valors": _parseNum(_precoSugeridoController.text),
      "CodTotalizador": 1,
      "Nome": _nomeController.text.trim(),
      "Estado": _estadoSelecionado,
      "Gtin": _gtinController.text.trim().isEmpty
          ? 'SEM GTIN'
          : _gtinController.text.trim(),
      "Iat": "A",
      "Ippt": "T",
      "Sit_trib": "",
      "Aliqicms_opint": 0,
      "Perc_red_opint": 0,
      "Um": 1,
      "Cst": "",
      "Genero": 0,
      "Tt": 0,
      "Ncm": _ncmController.text.trim(),
      "Cfop": _cfopController.text.trim(),
      "Estoque": "S",
      "Caminho": "",
      "Tipo": "0",
      "Cest": _cestController.text.trim(),
      "Fcp": "",
      "Excecao_ncm": 0,
      "Tipo_item": "00",
      "Balanca": _balancaSelecionada,
      "Dias_validade": _parseInt(_validadeController.text),
      "Valorv_prazo": _parseNum(_precoPrazoController.text),
      "Valorp": _parseNum(_precoPrazoController.text),
      "pro_valorp": _parseNum(_precoPrazoController.text),
      "Valor_dinheiro": _parseNum(_precoDinheiroController.text),
      "pro_valor_dinheiro": _parseNum(_precoDinheiroController.text),
      "Texto_semente_tratada": "",
      "Caminho_imagem": "",
      "Pro_cod_fiscal": int.tryParse(_proCodFiscalController.text.trim()) ?? 0,
      "pro_cod_fiscal": int.tryParse(_proCodFiscalController.text.trim()) ?? 0,
      "Desc_fiscal": _descFiscalController.text.trim(),
      "Pro_fiscal_gerar": _proFiscalGerar,
      "Pro_emitir_negativo": _proEmitirNegativo,
    };

    try {
      bool sucesso;
      int codigoGravado = widget.produtoEdicao?.codigo ?? 0;

      if (widget.produtoEdicao == null) {
        final resCriacao = await _produtoService.criarProduto(payload);
        sucesso = resCriacao != null;
        if (sucesso) {
          final codRaw = resCriacao!['pro_codigo'] ??
              resCriacao['Codigo'] ??
              resCriacao['codigo'] ??
              0;
          codigoGravado = int.tryParse(codRaw.toString()) ?? 0;
        }
      } else {
        sucesso = await _produtoService.atualizarProduto(payload);
        codigoGravado = codigoAtual;
      }

      if (sucesso && _imagemBase64Nova != null && codigoGravado > 0) {
        try {
          await _produtoService.enviarFotoProduto(
            codigoGravado,
            _imagemBase64Nova!,
            extensao: _extensaoNova ?? 'jpg',
          );
        } catch (_) {}
      }

      if (!mounted) return;

      if (sucesso) {
        _mostrarSucesso('Produto salvo com sucesso!');
        if (fecharAposSalvar) {
          Navigator.pop(context, true);
        } else {
          // Limpa para novo produto
          setState(() {
            _isSaving = false;
            _codigoController.text = 'NOVO';
            _nomeController.clear();
            _codBarraController.clear();
            _referenciaController.clear();
            _corController.clear();
            _precoVistaController.text = '0.00';
            _custoController.text = '0.00';
            _precoDinheiroController.text = '0.00';
            _precoPrazoController.text = '0.00';
            _quantidadeController.text = '0.00';
            _imagemBase64Nova = null;
            _imagemBase64Original = null;
            _gradesProduto.clear();
          });
        }
      } else {
        _mostrarErro('O servidor recusou o salvamento do produto.');
        setState(() => _isSaving = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _mostrarErro(e.toString());
    }
  }

  void _mostrarErro(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
                child: Text(msg.replaceFirst('Exception: ', ''),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontSize: 15))),
          ],
        ),
        backgroundColor: Colors.red[700],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _mostrarSucesso(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
                child: Text(msg,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontSize: 15))),
          ],
        ),
        backgroundColor: Colors.green[800],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _abrirLookupVinculoFiscal() async {
    final searchCtrl = TextEditingController();
    List<Produtos> prodList = [];
    bool loading = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> buscar(String term) async {
              setDialogState(() => loading = true);
              try {
                final list = await _produtoService.fetchProdutos(
                  limit: 50,
                  busca: term.isEmpty ? null : term,
                );
                setDialogState(() {
                  prodList = list;
                  loading = false;
                });
              } catch (_) {
                setDialogState(() => loading = false);
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: const [
                  Icon(Icons.link, color: Colors.blue),
                  SizedBox(width: 10),
                  Text('F12 - Corrigir Vínculo Fiscal',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: 550,
                height: 420,
                child: Column(
                  children: [
                    TextField(
                      controller: searchCtrl,
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText:
                            'Buscar por código ou descrição do produto master...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.arrow_forward),
                          onPressed: () => buscar(searchCtrl.text.trim()),
                        ),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onSubmitted: (v) => buscar(v.trim()),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: loading
                          ? const Center(child: CircularProgressIndicator())
                          : prodList.isEmpty
                              ? const Center(
                                  child: Text(
                                      'Digite o código ou nome e pressione Enter para buscar'))
                              : ListView.separated(
                                  itemCount: prodList.length,
                                  separatorBuilder: (_, __) =>
                                      const Divider(height: 1),
                                  itemBuilder: (context, index) {
                                    final item = prodList[index];
                                    return ListTile(
                                      title: Text(
                                        '${item.codigo} - ${item.nome}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold),
                                      ),
                                      subtitle: Text(
                                          'NCM: ${item.ncm} | CFOP: ${item.cfop} | Est: ${item.quantidade}'),
                                      trailing: const Icon(
                                          Icons.arrow_forward_ios,
                                          size: 14),
                                      onTap: () async {
                                        setState(() {
                                          _proCodFiscalController.text =
                                              item.codigo.toString();
                                          _descFiscalController.text =
                                              (item.descFiscal != null &&
                                                      item.descFiscal!.isNotEmpty)
                                                  ? item.descFiscal!
                                                  : item.nome;
                                        });

                                        final codCurrent =
                                            widget.produtoEdicao?.codigo;
                                        if (codCurrent != null &&
                                            codCurrent > 0) {
                                          await ConciliacaoFiscalService()
                                              .vincularCodigoFiscal(
                                                  codCurrent, item.codigo);
                                        }

                                        Navigator.pop(dialogCtx);
                                      },
                                    );
                                  },
                                ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancelar',
                      style: TextStyle(color: Colors.grey)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _abrirComparativoEstoqueItem() {
    final codFiscalInt = int.tryParse(_proCodFiscalController.text.trim()) ??
        widget.produtoEdicao?.codigo ??
        0;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RelatorioComparativoEstoquePage(
          initialFilterCodigo: codFiscalInt > 0 ? codFiscalInt : null,
        ),
      ),
    );
  }

  Future<void> _abrirDialogImpressaoZebra() async {
    final codProd = widget.produtoEdicao?.codigo ??
        int.tryParse(_codigoController.text) ??
        0;
    final nomeProd = _nomeController.text.trim().isEmpty
        ? 'PRODUTO'
        : _nomeController.text.trim().toUpperCase();
    final valPrazo = _parseNum(_precoPrazoController.text);
    final valVista = _parseNum(_precoVistaController.text);
    final valDinheiro = _parseNum(_precoDinheiroController.text);
    final codBarraProd = _codBarraController.text.trim();

    if (_gradesProduto.isNotEmpty && codProd > 0) {
      final itensGrade = _gradesProduto.map((g) {
        final tamCod = int.tryParse(
                (g['tam'] ?? g['TAM_CODIGO'] ?? 0).toString()) ??
            0;
        final tamDesc = (g['tamanho'] ??
                g['TAM_TAMANHO'] ??
                g['sigla'] ??
                g['TAM_SIGLA'] ??
                '')
            .toString()
            .toUpperCase();
        final rawCodBarra =
            (g['codbarra'] ?? g['GRA_CODBARRA'] ?? '').toString().trim();
        final codBarra = rawCodBarra.isNotEmpty
            ? rawCodBarra
            : ZebraPrinterService.gerarEan13(
                proCodigo: codProd, tamCodigo: tamCod > 0 ? tamCod : null);
        final vVista = double.tryParse(
                (g['valor'] ?? g['GRA_VALOR'] ?? valVista).toString()) ??
            valVista;
        final vDin = double.tryParse((g['valor_dinheiro'] ??
                g['GRA_VALOR_DINHEIRO'] ??
                valDinheiro)
            .toString()) ??
            valDinheiro;
        final vPrz = double.tryParse((g['valor_prazo'] ??
                g['GRA_VALOR_PRAZO'] ??
                valPrazo)
            .toString()) ??
            valPrazo;

        return {
          'codigo': codProd,
          'nome': (tamDesc.isNotEmpty && !nomeProd.contains(tamDesc))
              ? '$nomeProd $tamDesc'.trim()
              : nomeProd,
          'tamanho': tamDesc,
          'tam': tamCod,
          'codbarra': codBarra,
          'valorPrazo': vPrz,
          'valorVista': vVista,
          'valorDinheiro': vDin,
          'qtd': 1,
        };
      }).toList();

      await ImpressaoEtiquetasZebraDialog.exibir(
        context,
        itensIniciais: itensGrade,
      );
      return;
    }

    final produtoPayload = <String, dynamic>{
      'codigo': codProd,
      'nome': nomeProd,
      'codbarra': codBarraProd.isEmpty
          ? (codProd > 0
              ? codProd.toString().padLeft(13, '7890000000000')
              : '7896000000026')
          : codBarraProd,
      'valorPrazo': valPrazo,
      'valorVista': valVista,
      'valorDinheiro': valDinheiro,
      'qtd': 1,
    };

    await ImpressaoEtiquetasZebraDialog.exibir(
      context,
      produtoInicial: produtoPayload,
    );
  }

  // ==========================================
  // WIDGETS DO NOVO DESIGN SYSTEM
  // ==========================================

  Widget _buildTopHeader(Color primaryColor, Color textOnPrimary) {
    final isEdicao = widget.produtoEdicao != null;
    final breadcrumb = isEdicao
        ? 'Início  >  Cadastros  >  Produtos  >  Edição #${widget.produtoEdicao!.codigo}'
        : 'Início  >  Cadastros  >  Produtos  >  Novo Produto';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cadastro de Produto',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                breadcrumb,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade500,
                ),
              ),
            ],
          ),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  side: BorderSide(color: Colors.grey.shade300),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (c) => const CadastroProdutoPage(),
                    ),
                  );
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Novo',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  side: BorderSide(color: Colors.grey.shade300),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () {
                  _codigoController.text = 'NOVO';
                  _nomeController.text = '${_nomeController.text} (CÓPIA)';
                  _mostrarSucesso('Produto duplicado! Altere e salve.');
                },
                icon: const Icon(Icons.copy_outlined, size: 18),
                label: const Text('Duplicar',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: textOnPrimary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  elevation: 1,
                ),
                onPressed: _isSaving ? null : () => _salvar(fecharAposSalvar: true),
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Salvar (F2)',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(Color primaryColor) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: TabBar(
        controller: _tabController,
        labelColor: primaryColor,
        unselectedLabelColor: Colors.grey.shade600,
        indicatorColor: primaryColor,
        indicatorWeight: 3,
        labelStyle:
            const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        tabs: const [
          Tab(icon: Icon(Icons.info_outline, size: 18), text: 'Dados Gerais'),
          Tab(
              icon: Icon(Icons.inventory_2_outlined, size: 18),
              text: 'Estoque / Preços'),
          Tab(icon: Icon(Icons.image_outlined, size: 18), text: 'Imagens'),
          Tab(
              icon: Icon(Icons.tune_outlined, size: 18),
              text: 'Outros & Fiscal'),
        ],
      ),
    );
  }

  // =========================================================
  // TAB 1: DADOS GERAIS (LAYOUT CONFORME MOCKUP DE REFERÊNCIA)
  // =========================================================
  Widget _buildTabDadosGerais(Color primaryColor) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // COLUNA ESQUERDA: FORMULÁRIO PRINCIPAL
          Expanded(
            flex: 7,
            child: Card(
              elevation: 1,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.grey.shade200)),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.layers_outlined, color: primaryColor),
                        const SizedBox(width: 10),
                        const Text(
                          'Dados do Produto',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Selecione a classificação hierárquica (Grupo > Subgrupo > Modelo) e preencha as informações do produto.',
                      style:
                          TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                    const Divider(height: 28),

                    // LINHA 1: CLASSIFICAÇÃO EM CASCATA (GRUPO -> SUBGRUPO -> MODELO)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Grupo *
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Grupo *',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              Builder(
                                  builder: (context) {
                                    final List<DropdownMenuItem<int>> itensGrupo = [];
                                    final Set<int> idsGrupo = {};
                                    for (var g in _grupos) {
                                      final id = int.tryParse(
                                              (g['codigo'] ?? g['G1_CODIGO'] ?? 0)
                                                  .toString()) ??
                                          0;
                                      if (id > 0 && !idsGrupo.contains(id)) {
                                        idsGrupo.add(id);
                                        final nome = (g['nome'] ??
                                                g['G1_NOME'] ??
                                                'Grupo #$id')
                                            .toString();
                                        itensGrupo.add(DropdownMenuItem<int>(
                                          value: id,
                                          child: Text(nome,
                                              overflow: TextOverflow.ellipsis),
                                        ));
                                      }
                                    }
                                    if (_grupoSelecionado != null &&
                                        _grupoSelecionado! > 0 &&
                                        !idsGrupo.contains(_grupoSelecionado!)) {
                                      itensGrupo.insert(
                                          0,
                                          DropdownMenuItem<int>(
                                            value: _grupoSelecionado,
                                            child: Text(
                                                'Grupo #${_grupoSelecionado}',
                                                overflow: TextOverflow.ellipsis),
                                          ));
                                      idsGrupo.add(_grupoSelecionado!);
                                    }
                                    final int? valorValido = (_grupoSelecionado != null &&
                                            idsGrupo.contains(_grupoSelecionado!))
                                        ? _grupoSelecionado
                                        : (itensGrupo.isNotEmpty
                                            ? itensGrupo.first.value
                                            : null);

                                    return DropdownButtonFormField<int>(
                                      key: ValueKey('dd_grupo_${valorValido}_${itensGrupo.length}'),
                                      isExpanded: true,
                                      value: valorValido,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 12),
                                        border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(8)),
                                      ),
                                      items: itensGrupo,
                                      onChanged: (v) {
                                        setState(() {
                                          _grupoSelecionado = v;
                                          _subgrupoSelecionado = null;
                                          _modeloSelecionado = null;
                                        });
                                        _carregarSubgrupos(v);
                                      },
                                      validator: (v) =>
                                          v == null ? 'Obrigatório' : null,
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Subgrupo *
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Subgrupo *',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              Builder(
                                builder: (context) {
                                  final List<DropdownMenuItem<int>> itensSubgrupo = [];
                                  final Set<int> idsSubgrupo = {};
                                  for (var s in _subgrupos) {
                                    final id = int.tryParse(
                                            (s['codigo'] ?? s['GRU_CODIGO'] ?? 0)
                                                .toString()) ??
                                        0;
                                    if (id > 0 && !idsSubgrupo.contains(id)) {
                                      idsSubgrupo.add(id);
                                      final nome = (s['nome'] ??
                                              s['GRU_NOME'] ??
                                              'Subgrupo #$id')
                                          .toString();
                                      itensSubgrupo.add(DropdownMenuItem<int>(
                                        value: id,
                                        child: Text(nome,
                                            overflow: TextOverflow.ellipsis),
                                      ));
                                    }
                                  }
                                  if (_subgrupoSelecionado != null &&
                                      _subgrupoSelecionado! > 0 &&
                                      !idsSubgrupo.contains(_subgrupoSelecionado!)) {
                                    itensSubgrupo.insert(
                                        0,
                                        DropdownMenuItem<int>(
                                          value: _subgrupoSelecionado,
                                          child: Text(
                                              'Subgrupo #${_subgrupoSelecionado}',
                                              overflow: TextOverflow.ellipsis),
                                        ));
                                    idsSubgrupo.add(_subgrupoSelecionado!);
                                  }
                                  final int? valorValido =
                                      (_subgrupoSelecionado != null &&
                                              idsSubgrupo.contains(
                                                  _subgrupoSelecionado!))
                                          ? _subgrupoSelecionado
                                          : (itensSubgrupo.isNotEmpty
                                              ? itensSubgrupo.first.value
                                              : null);

                                  return DropdownButtonFormField<int>(
                                    key: ValueKey('dd_subgrupo_${valorValido}_${itensSubgrupo.length}'),
                                    isExpanded: true,
                                    value: valorValido,
                                    decoration: InputDecoration(
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 12),
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                    ),
                                    items: itensSubgrupo,
                                    onChanged: (v) {
                                      setState(() {
                                        _subgrupoSelecionado = v;
                                        _modeloSelecionado = null;
                                      });
                                      _carregarModelos(_grupoSelecionado, v);
                                    },
                                    validator: (v) =>
                                        v == null ? 'Obrigatório' : null,
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Modelo (com botão +)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Modelo',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13)),
                                  InkWell(
                                    onTap: _abrirCadastroRapidoModelo,
                                    child: Text('+ Novo',
                                        style: TextStyle(
                                            color: primaryColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: Builder(
                                      builder: (context) {
                                        final List<DropdownMenuItem<int?>> itensModelo = [
                                          const DropdownMenuItem<int?>(
                                            value: null,
                                            child: Text('(Nenhum Modelo)',
                                                style: TextStyle(
                                                    color: Colors.grey)),
                                          ),
                                        ];
                                        final Set<int> idsModelo = {};
                                        for (var m in _modelos) {
                                          final id = int.tryParse((m['codigo'] ??
                                                      m['MOD_CODIGO'] ??
                                                      0)
                                                  .toString()) ??
                                              0;
                                          if (id > 0 && !idsModelo.contains(id)) {
                                            idsModelo.add(id);
                                            final nome = (m['nome'] ??
                                                    m['MOD_NOME'] ??
                                                    'Modelo #$id')
                                                .toString();
                                            itensModelo.add(DropdownMenuItem<int?>(
                                              value: id,
                                              child: Text(nome,
                                                  overflow:
                                                      TextOverflow.ellipsis),
                                            ));
                                          }
                                        }
                                        if (_modeloSelecionado != null &&
                                            _modeloSelecionado! > 0 &&
                                            !idsModelo.contains(_modeloSelecionado!)) {
                                          itensModelo.add(DropdownMenuItem<int?>(
                                            value: _modeloSelecionado,
                                            child: Text(
                                                'Modelo #${_modeloSelecionado}',
                                                overflow:
                                                    TextOverflow.ellipsis),
                                          ));
                                          idsModelo.add(_modeloSelecionado!);
                                        }
                                        final int? valorValido =
                                            (_modeloSelecionado != null &&
                                                    idsModelo.contains(
                                                        _modeloSelecionado!))
                                                ? _modeloSelecionado
                                                : null;

                                        return DropdownButtonFormField<int?>(
                                          key: ValueKey('dd_modelo_${valorValido}_${itensModelo.length}'),
                                          isExpanded: true,
                                          value: valorValido,
                                          decoration: InputDecoration(
                                            hintText: 'Selecione ou adicione',
                                            isDense: true,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 12, vertical: 12),
                                            border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8)),
                                          ),
                                          items: itensModelo,
                                          onChanged: (v) => setState(
                                              () => _modeloSelecionado = v),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton(
                                    icon: Icon(Icons.add_circle,
                                        color: primaryColor, size: 28),
                                    tooltip: 'Criar Novo Modelo',
                                    onPressed: _abrirCadastroRapidoModelo,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // LINHA 2: DESCRIÇÃO DO PRODUTO *
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Descrição do Produto *',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _nomeController,
                          inputFormatters: [UpperCaseTextFormatter()],
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(
                            hintText:
                                'Ex: CALÇA JEANS FEMININA WIDE LEG 100% ALGODÃO',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'A descrição é obrigatória'
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // LINHA 3: MARCA | COLEÇÃO | REFERÊNCIA / CÓDIGO
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Marca',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _marcaController,
                                inputFormatters: [UpperCaseTextFormatter()],
                                textCapitalization: TextCapitalization.characters,
                                decoration: InputDecoration(
                                  hintText: 'Ex: LEVIS, COCA COLA, PRÓPRIA',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Coleção',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _colecaoController,
                                decoration: InputDecoration(
                                  hintText: 'Ex: Verão 2025',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Referência / Código',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _referenciaController,
                                decoration: InputDecoration(
                                  hintText: 'Ex: CJWL-001',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // LINHA 4: COR | TAMANHOS (GRADE) | CÓDIGO DE BARRAS (EAN)
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Cor Principal',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _corController,
                                decoration: InputDecoration(
                                  hintText: 'Ex: Azul Claro, Preto, Branco',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Tamanhos (Grade)',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13)),
                                  if (_gradesProduto.isNotEmpty)
                                    Text('${_gradesProduto.length} var.',
                                        style: TextStyle(
                                            color: primaryColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () => _tabController.animateTo(1),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(8),
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _gradesProduto.isEmpty
                                              ? 'Grade Padrão (Sem Grade)'
                                              : _gradesProduto
                                                  .map((g) => (g['TAM_SIGLA'] ??
                                                          g['TAM_TAMANHO'] ??
                                                          g['tamanho'] ??
                                                          '')
                                                      .toString())
                                                  .join(', '),
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13),
                                        ),
                                      ),
                                      Icon(Icons.edit_note,
                                          size: 18, color: primaryColor),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Código de Barras (EAN)',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _codBarraController,
                                decoration: InputDecoration(
                                  hintText: 'EAN-13 ou Código',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                  suffixIcon: IconButton(
                                    icon: const Icon(Icons.qr_code, size: 20),
                                    tooltip: 'Gerar Código de Barras',
                                    onPressed: () {
                                      final cod = int.tryParse(
                                              _codigoController.text) ??
                                          1;
                                      _codBarraController.text =
                                          ZebraPrinterService.gerarEan13(
                                              proCodigo: cod);
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // LINHA 5: FORNECEDOR | PREÇO DE CUSTO | PREÇO DE VENDA | MARGEM (%)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Fornecedor
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Fornecedor',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13)),
                                  InkWell(
                                    onTap: _abrirCadastroRapidoFornecedor,
                                    child: Text('+ Novo',
                                        style: TextStyle(
                                            color: primaryColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Builder(
                                builder: (context) {
                                  final List<DropdownMenuItem<int>> itensFornecedor = [];
                                  final Set<int> idsFornecedor = {};
                                  for (var f in _fornecedores) {
                                    final cod = _getFornecedorCodigo(f);
                                    if (cod > 0 && !idsFornecedor.contains(cod)) {
                                      idsFornecedor.add(cod);
                                      final razao = _getFornecedorNome(f, cod);
                                      itensFornecedor.add(DropdownMenuItem<int>(
                                        value: cod,
                                        child: Text(razao,
                                            overflow: TextOverflow.ellipsis),
                                      ));
                                    }
                                  }
                                  if (_fornecedorSelecionadoCodigo != null &&
                                      _fornecedorSelecionadoCodigo! > 0 &&
                                      !idsFornecedor.contains(_fornecedorSelecionadoCodigo!)) {
                                    itensFornecedor.insert(
                                        0,
                                        DropdownMenuItem<int>(
                                          value: _fornecedorSelecionadoCodigo,
                                          child: Text(
                                              'Fornecedor #${_fornecedorSelecionadoCodigo}',
                                              overflow: TextOverflow.ellipsis),
                                        ));
                                    idsFornecedor.add(_fornecedorSelecionadoCodigo!);
                                  }
                                  final int? valorValido =
                                      (_fornecedorSelecionadoCodigo != null &&
                                              idsFornecedor.contains(
                                                  _fornecedorSelecionadoCodigo!))
                                          ? _fornecedorSelecionadoCodigo
                                          : (itensFornecedor.isNotEmpty
                                              ? itensFornecedor.first.value
                                              : null);

                                  return DropdownButtonFormField<int>(
                                    key: ValueKey('dd_fornecedor_${valorValido}_${itensFornecedor.length}'),
                                    isExpanded: true,
                                    value: valorValido,
                                    decoration: InputDecoration(
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 12),
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                    ),
                                    items: itensFornecedor,
                                    onChanged: (v) => setState(
                                        () => _fornecedorSelecionadoCodigo = v),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Preço de Custo (R$)
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Preço de Custo',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _custoController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: InputDecoration(
                                  prefixText: 'R\$ ',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Preço de Venda (R$)
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Preço de Venda *',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _precoVistaController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: InputDecoration(
                                  prefixText: 'R\$ ',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                                validator: (v) => v == null || v.trim().isEmpty
                                    ? 'Obrigatório'
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Margem (%) Badge
                        Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: _margemCalculada > 0
                                ? Colors.green.shade50
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _margemCalculada > 0
                                  ? Colors.green.shade300
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Margem',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey.shade700)),
                              Text(
                                '${_margemCalculada >= 0 ? '+' : ''}${_margemCalculada.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: _margemCalculada > 0
                                      ? Colors.green.shade800
                                      : (_margemCalculada < 0
                                          ? Colors.red
                                          : Colors.black87),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // LINHA 6: NCM | UNIDADE | SITUAÇÃO
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('NCM',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _ncmController,
                                decoration: InputDecoration(
                                  hintText: 'Ex: 6204.62.00',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Unidade',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              Builder(
                                builder: (context) {
                                  final standardUnits = [
                                    'UN',
                                    'PC',
                                    'PAR',
                                    'KG',
                                    'MT',
                                    'CX',
                                    'LT',
                                    'PCT',
                                    'M2',
                                    'FD',
                                    'RO'
                                  ];
                                  final currentUnit =
                                      _unidadeSelecionada.trim().isNotEmpty
                                          ? _unidadeSelecionada
                                              .trim()
                                              .toUpperCase()
                                          : 'UN';
                                  final units = <String>{
                                    ...standardUnits,
                                    currentUnit
                                  }.toList();

                                  return DropdownButtonFormField<String>(
                                    value: currentUnit,
                                    decoration: InputDecoration(
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 12),
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                    ),
                                    items: units
                                        .map((u) => DropdownMenuItem(
                                            value: u, child: Text(u)))
                                        .toList(),
                                    onChanged: (v) => setState(
                                        () => _unidadeSelecionada = v ?? 'UN'),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Situação',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 6),
                              Builder(
                                builder: (context) {
                                  final currentEstado = (_estadoSelecionado
                                              .toUpperCase() ==
                                          'INATIVO')
                                      ? 'INATIVO'
                                      : 'ATIVO';

                                  return DropdownButtonFormField<String>(
                                    value: currentEstado,
                                    decoration: InputDecoration(
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 12),
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                    ),
                                    items: const [
                                      DropdownMenuItem(
                                          value: 'ATIVO',
                                          child: Text('Ativo',
                                              style: TextStyle(
                                                  color: Colors.green,
                                                  fontWeight:
                                                      FontWeight.bold))),
                                      DropdownMenuItem(
                                          value: 'INATIVO',
                                          child: Text('Inativo',
                                              style: TextStyle(
                                                  color: Colors.red,
                                                  fontWeight:
                                                      FontWeight.bold))),
                                    ],
                                    onChanged: (v) => setState(
                                        () => _estadoSelecionado =
                                            v ?? 'ATIVO'),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 20),

          // COLUNA DIREITA: SIDEBAR "ESTRUTURA DE CADASTRO" (IDÊNTICA AO MOCKUP)
          Expanded(
            flex: 3,
            child: Column(
              children: [
                // Card de Estrutura
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: Colors.grey.shade200)),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.account_tree_outlined,
                                color: primaryColor, size: 20),
                            const SizedBox(width: 8),
                            const Text(
                              'Estrutura de Cadastro',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        _buildGuiaNivel(
                          'GRUPO',
                          'Define a linha ou público principal',
                          'Ex: Feminino, Masculino, Infantil, Calçados',
                          Colors.blue.shade700,
                        ),
                        const SizedBox(height: 12),
                        _buildGuiaNivel(
                          'SUBGRUPO',
                          'Define o que é o produto',
                          'Ex: Calça Jeans, Vestido, Cueca, Tênis, Sandália',
                          Colors.purple.shade700,
                        ),
                        const SizedBox(height: 12),
                        _buildGuiaNivel(
                          'MODELO',
                          'Detalha a modelagem ou corte',
                          'Ex: Wide Leg, Skinny, Flare, Midi, Boxer, Casual',
                          Colors.teal.shade700,
                        ),
                        const Divider(height: 24),
                        const Text(
                          'Exemplos Práticos:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade200),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Table(
                            columnWidths: const {
                              0: FlexColumnWidth(1.2),
                              1: FlexColumnWidth(1.2),
                              2: FlexColumnWidth(1.4),
                            },
                            children: [
                              TableRow(
                                decoration: BoxDecoration(
                                    color: Colors.grey.shade100),
                                children: const [
                                  Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Text('Grupo',
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11))),
                                  Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Text('Subgrupo',
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11))),
                                  Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Text('Modelo',
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11))),
                                ],
                              ),
                              _buildExemploRow(
                                  'Feminino', 'Calça Jeans', 'Wide Leg / Skinny'),
                              _buildExemploRow('Feminino', 'Vestido', 'Midi / Longo'),
                              _buildExemploRow(
                                  'Masculino', 'Cueca', 'Boxer / Slip'),
                              _buildExemploRow(
                                  'Calçados', 'Tênis', 'Casual / Esportivo'),
                              _buildExemploRow(
                                  'Calçados', 'Sandália', 'Salto Bloco / Rasteira'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Card de Dica
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade200),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lightbulb_outline,
                          color: Colors.amber.shade900, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Dica: Mantenha a padronização dos Modelos. Isso facilita buscas instantâneas no PDV e melhora o controle de estoque por variação.',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.amber.shade900,
                              fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  TableRow _buildExemploRow(String g, String sub, String mod) {
    return TableRow(
      children: [
        Padding(
            padding: const EdgeInsets.all(6),
            child: Text(g, style: const TextStyle(fontSize: 11))),
        Padding(
            padding: const EdgeInsets.all(6),
            child: Text(sub, style: const TextStyle(fontSize: 11))),
        Padding(
            padding: const EdgeInsets.all(6),
            child: Text(mod,
                style: const TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w600))),
      ],
    );
  }

  Widget _buildGuiaNivel(
      String tag, String descricao, String exemplos, Color cor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: cor.withOpacity(0.12),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            tag,
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 11, color: cor),
          ),
        ),
        const SizedBox(height: 4),
        Text(descricao,
            style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Colors.black87)),
        Text(exemplos,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }

  // =========================================================
  // TAB 2: ESTOQUE E PREÇOS (COM GRADE COMPLETA)
  // =========================================================
  Widget _buildTabEstoquePrecos(Color primaryColor) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          // Card de Preços Detalhados
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade200)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.payments_outlined, color: primaryColor),
                      const SizedBox(width: 10),
                      const Text('Tabela de Preços e Condições',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const Divider(height: 24),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _buildTextFieldSmall(
                          'Preço de Custo', _custoController, 'R\$ '),
                      _buildTextFieldSmall(
                          'Custo Médio', _custoMedioController, 'R\$ '),
                      _buildTextFieldSmall(
                          'Preço Sugerido', _precoSugeridoController, 'R\$ '),
                      _buildTextFieldSmall(
                          'Preço À Vista *', _precoVistaController, 'R\$ '),
                      _buildTextFieldSmall(
                          'Preço Dinheiro', _precoDinheiroController, 'R\$ '),
                      _buildTextFieldSmall(
                          'Preço À Prazo', _precoPrazoController, 'R\$ '),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Card de Controle de Estoque
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade200)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.inventory_outlined, color: primaryColor),
                      const SizedBox(width: 10),
                      const Text('Estoque e Localização',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const Divider(height: 24),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _buildTextFieldSmall(
                          'Qtd Estoque Atual', _quantidadeController, ''),
                      _buildTextFieldSmall(
                          'Estoque Mínimo', _quantMinimaController, ''),
                      _buildTextFieldSmall(
                          'Local no Estoque', _localController, ''),
                      _buildTextFieldSmall(
                          'Validade (Dias)', _validadeController, ''),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Card de Variações de Grade com Cores
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade200)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.grid_on_outlined, color: primaryColor),
                          const SizedBox(width: 10),
                          const Text('Grade de Variações (Tamanhos e Cores)',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (c) => const TamanhosPage())),
                            icon: const Icon(Icons.straighten, size: 16),
                            label: const Text('Gerenciar Tamanhos Globais',
                                style: TextStyle(fontSize: 12)),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.blue.shade700,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: _abrirDialogImpressaoZebra,
                            icon: const Icon(Icons.print, size: 16),
                            label: const Text('F5 - Etiquetas Zebra',
                                style: TextStyle(fontSize: 12)),
                          ),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: _abrirAdicionarVariacaoGrade,
                            icon: const Icon(Icons.add,
                                size: 16, color: Colors.white),
                            label: const Text('Adicionar Variação',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(height: 24),

                  if (_gradesProduto.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: const [
                          Icon(Icons.info_outline, color: Colors.grey),
                          SizedBox(width: 12),
                          Text(
                            'Nenhuma variação de grade configurada. O produto será vendido com o tamanho/código padrão.',
                            style: TextStyle(
                                color: Colors.grey, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade200),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Table(
                        columnWidths: const {
                          0: FlexColumnWidth(1.8),
                          1: FlexColumnWidth(1.0),
                          2: FlexColumnWidth(1.3),
                          3: FlexColumnWidth(0.9),
                          4: FlexColumnWidth(1.4),
                          5: FlexColumnWidth(1.4),
                          6: FlexColumnWidth(1.4),
                          7: FlexColumnWidth(1.2),
                        },
                        children: [
                          TableRow(
                            decoration:
                                BoxDecoration(color: Colors.grey.shade100),
                            children: const [
                              Padding(
                                  padding: EdgeInsets.all(10),
                                  child: Text('Tamanho',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              Padding(
                                  padding: EdgeInsets.all(10),
                                  child: Text('Sigla',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              Padding(
                                  padding: EdgeInsets.all(10),
                                  child: Text('Cor',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              Padding(
                                  padding: EdgeInsets.all(10),
                                  child: Text('Qtd',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              Padding(
                                  padding: EdgeInsets.all(10),
                                  child: Text('Preço Vista',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              Padding(
                                  padding: EdgeInsets.all(10),
                                  child: Text('Preço Dinheiro',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              Padding(
                                  padding: EdgeInsets.all(10),
                                  child: Text('Preço Prazo',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                              Padding(
                                  padding: EdgeInsets.all(10),
                                  child: Text('Ações',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12))),
                            ],
                          ),
                          ..._gradesProduto.map((g) {
                            final graCodigo = int.tryParse(
                                    (g['GRA_CODIGO'] ?? g['gra_codigo'] ?? 0)
                                        .toString()) ??
                                0;
                            final tamDesc = (g['TAM_TAMANHO'] ??
                                    g['TAM_SIGLA'] ??
                                    g['tamanho'] ??
                                    'Tamanho')
                                .toString();
                            final tamSigla = (g['TAM_SIGLA'] ??
                                    g['TAM_TAMANHO'] ??
                                    g['sigla'] ??
                                    '-')
                                .toString();
                            final corNome =
                                (g['cor'] ?? g['GRA_COR'] ?? '').toString();
                            final double qtdVal =
                                (g['quantidade'] ?? g['GRA_QUANTIDADE'] ?? 1.0)
                                    .toDouble();
                            final valorVista =
                                (g['valor'] ?? g['GRA_VALOR'] ?? 0.0).toDouble();
                            final valorDinheiro = (g['valor_dinheiro'] ??
                                    g['GRA_VALOR_DINHEIRO'] ??
                                    0.0)
                                .toDouble();
                            final valorPrazo = (g['valor_prazo'] ??
                                    g['GRA_VALOR_PRAZO'] ??
                                    0.0)
                                .toDouble();

                            return TableRow(
                              children: [
                                Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Text(tamDesc,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12))),
                                Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Text(tamSigla,
                                        style: const TextStyle(fontSize: 12))),
                                Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Text(
                                        corNome.isEmpty ? '-' : corNome,
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.purple.shade700))),
                                Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Text(qtdVal.toStringAsFixed(0),
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.blue.shade700))),
                                Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Text(_money.format(valorVista),
                                        style: const TextStyle(fontSize: 12))),
                                Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Text(_money.format(valorDinheiro),
                                        style: const TextStyle(fontSize: 12))),
                                Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Text(_money.format(valorPrazo),
                                        style: const TextStyle(fontSize: 12))),
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.edit,
                                            color: Colors.blue, size: 18),
                                        tooltip: 'Editar Variação',
                                        onPressed: () =>
                                            _abrirEditarVariacaoGrade(g),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete,
                                            color: Colors.red, size: 18),
                                        tooltip: 'Excluir Variação',
                                        onPressed: () =>
                                            _removerGradeItem(graCodigo),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // TAB 3: IMAGENS
  // =========================================================
  Widget _buildTabImagens(Color primaryColor) {
    final hasNewImage = _imagemBase64Nova != null;
    final hasOriginalImage = _imagemBase64Original != null;

    Widget imageWidget;
    if (_carregandoFoto) {
      imageWidget = const Center(child: CircularProgressIndicator());
    } else if (hasNewImage) {
      imageWidget = Image.memory(
        base64Decode(_imagemBase64Nova!),
        fit: BoxFit.cover,
      );
    } else if (hasOriginalImage) {
      imageWidget = Image.memory(
        base64Decode(_imagemBase64Original!),
        fit: BoxFit.cover,
      );
    } else {
      imageWidget = Container(
        color: Colors.grey.shade100,
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.image_not_supported_outlined,
                  color: Colors.grey, size: 48),
              SizedBox(height: 8),
              Text('Sem Foto Cadastrada',
                  style: TextStyle(color: Colors.grey, fontSize: 13)),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.photo_library_outlined, color: primaryColor),
                  const SizedBox(width: 10),
                  const Text('Foto do Produto',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              const Divider(height: 24),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: imageWidget,
                    ),
                  ),
                  const SizedBox(width: 24),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: _selecionarImagem,
                        icon: const Icon(Icons.add_photo_alternate_outlined,
                            size: 20, color: Colors.white),
                        label: const Text('Selecionar Imagem do Computador...',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                      if (hasNewImage || hasOriginalImage) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red.shade700,
                            side: BorderSide(color: Colors.red.shade300),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () {
                            setState(() {
                              _imagemBase64Nova = null;
                              _imagemBase64Original = null;
                              _extensaoNova = null;
                            });
                          },
                          icon: const Icon(Icons.delete_outline, size: 20),
                          label: const Text('Remover Foto',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ]
                    ],
                  )
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // TAB 4: OUTROS & FISCAL
  // =========================================================
  Widget _buildTabOutrosFiscal(Color primaryColor) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade200)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.receipt_long_outlined, color: primaryColor),
                      const SizedBox(width: 10),
                      const Text('Tributação e Conciliação Fiscal',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const Divider(height: 24),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _buildTextFieldSmall('Código Fiscal Master (proCodFiscal)',
                          _proCodFiscalController, ''),
                      _buildTextFieldSmall('Descrição Fiscal (descFiscal)',
                          _descFiscalController, '',
                          width: 320),
                      _buildTextFieldSmall('NCM', _ncmController, ''),
                      _buildTextFieldSmall('CFOP Padrão', _cfopController, ''),
                      _buildTextFieldSmall('CEST', _cestController, ''),
                      _buildTextFieldSmall(
                          'Código GTIN / EAN Fiscal', _gtinController, '',
                          width: 220),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      SizedBox(
                        width: 160,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Gerar Fiscal',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: (_proFiscalGerar.toUpperCase() == 'N')
                                  ? 'N'
                                  : 'S',
                              decoration: InputDecoration(
                                isDense: true,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'S', child: Text('Sim')),
                                DropdownMenuItem(value: 'N', child: Text('Não')),
                              ],
                              onChanged: (v) =>
                                  setState(() => _proFiscalGerar = v ?? 'S'),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 160,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Emitir Negativo',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: (_proEmitirNegativo.toUpperCase() == 'S')
                                  ? 'S'
                                  : 'N',
                              decoration: InputDecoration(
                                isDense: true,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'S', child: Text('Sim')),
                                DropdownMenuItem(value: 'N', child: Text('Não')),
                              ],
                              onChanged: (v) =>
                                  setState(() => _proEmitirNegativo = v ?? 'N'),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 160,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Balança?',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: (_balancaSelecionada.toUpperCase() == 'S')
                                  ? 'S'
                                  : 'N',
                              decoration: InputDecoration(
                                isDense: true,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'S', child: Text('Sim')),
                                DropdownMenuItem(value: 'N', child: Text('Não')),
                              ],
                              onChanged: (v) =>
                                  setState(() => _balancaSelecionada = v ?? 'N'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: _abrirLookupVinculoFiscal,
                        icon: const Icon(Icons.link,
                            size: 18, color: Colors.white),
                        label: const Text('F12 - Vincular Master Fiscal',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade800,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: _abrirComparativoEstoqueItem,
                        icon: const Icon(Icons.compare_arrows,
                            size: 18, color: Colors.white),
                        label: const Text('Ctrl+F - Comparativo',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextFieldSmall(
      String label, TextEditingController ctrl, String prefix,
      {double width = 180}) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 6),
          TextFormField(
            controller: ctrl,
            decoration: InputDecoration(
              prefixText: prefix.isNotEmpty ? prefix : null,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // BOTTOM BAR
  // =========================================================
  Widget _buildBottomBar(Color primaryColor, Color textOnPrimary) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar (Esc)',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryColor,
                  side: BorderSide(color: primaryColor),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed:
                    _isSaving ? null : () => _salvar(fecharAposSalvar: false),
                icon: const Icon(Icons.add_task, size: 18),
                label: const Text('Salvar e Novo (F3)',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: textOnPrimary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  elevation: 2,
                ),
                onPressed:
                    _isSaving ? null : () => _salvar(fecharAposSalvar: true),
                icon: _isSaving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            color: textOnPrimary, strokeWidth: 2))
                    : const Icon(Icons.check_circle_outline, size: 18),
                label: Text(
                  widget.produtoEdicao != null
                      ? 'Salvar Alterações (F2)'
                      : 'Salvar Produto (F2)',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();
    final textOnPrimary = _getTextColorForBackground(primaryColor);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.pop(context),
        const SingleActivator(LogicalKeyboardKey.f2): () =>
            _salvar(fecharAposSalvar: true),
        const SingleActivator(LogicalKeyboardKey.f3): () =>
            _salvar(fecharAposSalvar: false),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: const Color(0xFFF4F6F9),
          body: _isLoadingDados
              ? const Center(child: CircularProgressIndicator())
              : Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      _buildTopHeader(primaryColor, textOnPrimary),
                      _buildTabBar(primaryColor),
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildTabDadosGerais(primaryColor),
                            _buildTabEstoquePrecos(primaryColor),
                            _buildTabImagens(primaryColor),
                            _buildTabOutrosFiscal(primaryColor),
                          ],
                        ),
                      ),
                      _buildBottomBar(primaryColor, textOnPrimary),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
