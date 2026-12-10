import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Pages/GrupoSubGrupo_page.dart';
import 'package:pdv_portal/Pages/Tamanhos_page.dart';
import 'package:pdv_portal/Services/DatasetService.dart';
import 'package:pdv_portal/Services/GrupoSubGrupoService.dart';
import 'package:pdv_portal/Services/FornecedorService.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Services/TamanhoService.dart';
import 'package:pdv_portal/Services/GradeService.dart';
import 'package:pdv_portal/Services/ZebraPrinterService.dart';
import 'package:pdv_portal/Utils/UpperCaseTextFormatter.dart';
import 'package:pdv_portal/Components/ImpressaoEtiquetasZebraDialog.dart';
import 'package:pdv_portal/Components/AuthPermissionDialog.dart';

class CadastroProdutoRapidoPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  final dynamic produtoEdicao;

  const CadastroProdutoRapidoPage({
    Key? key,
    this.onOpenDrawer,
    this.produtoEdicao,
  }) : super(key: key);

  @override
  State<CadastroProdutoRapidoPage> createState() => _CadastroProdutoRapidoPageState();
}

class _CadastroProdutoRapidoPageState extends State<CadastroProdutoRapidoPage> {
  final _formKey = GlobalKey<FormState>();
  final _produtoService = ProdutosService();
  final _grupoService = GrupoSubGrupoService();
  final _tamanhoService = TamanhoService();
  final _gradeService = GradeService();

  final _codigoController = TextEditingController();
  final _nomeController = TextEditingController();
  final _custoController = TextEditingController(text: '0,00');
  final _precoVistaController = TextEditingController(text: '0,00');
  final _precoDinheiroController = TextEditingController(text: '0,00');
  final _precoPrazoController = TextEditingController(text: '0,00');

  int? _subgrupoSelecionadoId;
  int? _fornecedorSelecionadoId;

  List<Map<String, dynamic>> _subgrupos = [];
  List<Map<String, dynamic>> _fornecedores = [];
  List<Map<String, dynamic>> _tamanhosGlobais = [];
  List<Map<String, dynamic>> _gradesProduto = [];

  bool _isLoading = false;
  bool _isSaving = false;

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
    _carregarDados();
  }

  Future<void> _carregarDados() async {
    setState(() => _isLoading = true);
    try {
      // 1. Carrega Subgrupos da API REST
      final listSub = await _grupoService.fetchSubgrupos();
      _subgrupos = listSub;
      if (_subgrupos.isNotEmpty) {
        _subgrupoSelecionadoId = int.tryParse((_subgrupos.first['codigo'] ?? _subgrupos.first['GRU_CODIGO'] ?? 1).toString()) ?? 1;
      }

      // 2. Carrega Fornecedores via FornecedorService REST
      try {
        final resFor = await FornecedorService().fetchFornecedores();
        _fornecedores = resFor;
        if (_fornecedores.isNotEmpty) {
          final firstCod = int.tryParse((_fornecedores.first['codigo'] ?? _fornecedores.first['FOR_CODIGO'] ?? 1).toString()) ?? 1;
          _fornecedorSelecionadoId = firstCod;
        }
      } catch (_) {
        _fornecedores = [
          {'codigo': 1, 'FOR_CODIGO': 1, 'razao': 'FORNECEDOR GERAL', 'FOR_RAZAO': 'FORNECEDOR GERAL'}
        ];
        _fornecedorSelecionadoId = 1;
      }

      // 3. Carrega Tamanhos Globais
      try {
        _tamanhosGlobais = await _tamanhoService.fetchTamanhos();
      } catch (_) {}

      // 4. Preenche com dados de Edição se produtoEdicao for fornecido
      if (widget.produtoEdicao != null) {
        _preencherCamposProdutoEdicao();
      } else {
        // Se for NOVO produto: Gera código sequencial
        final proximoCod = await DatasetService.obterProximoCodigo('PRODUTOS', 'PRO_CODIGO');
        _codigoController.text = proximoCod.toString();
      }

    } catch (e) {
      _mostrarErro('Erro ao carregar dados iniciais: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _preencherCamposProdutoEdicao() {
    final p = widget.produtoEdicao;
    if (p == null) return;

    int cod = 0;
    String nome = '';
    double vCusto = 0.0;
    double vVista = 0.0;
    double vDinheiro = 0.0;
    double vPrazo = 0.0;
    int cat = 0;
    int forCod = 0;

    if (p is Produtos) {
      cod = p.codigo;
      nome = p.nome.toUpperCase();
      vCusto = p.valorc;
      vVista = p.valor;
      vDinheiro = p.valor_dinheiro > 0 ? p.valor_dinheiro : p.valor;
      vPrazo = p.valorv_prazo > 0 ? p.valorv_prazo : p.valor;
      cat = p.categoria > 0 ? p.categoria : p.grupo;
      forCod = p.pro_for;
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

      cod = int.tryParse((map['codigo'] ?? map['Codigo'] ?? map['PRO_CODIGO'] ?? map['pro_codigo'] ?? 0).toString()) ?? 0;
      nome = (map['nome'] ?? map['Nome'] ?? map['PRO_NOME'] ?? map['pro_nome'] ?? '').toString().toUpperCase();
      vCusto = double.tryParse((map['valorc'] ?? map['Valorc'] ?? map['PRO_VALORC'] ?? map['pro_valorc'] ?? 0.0).toString()) ?? 0.0;
      vVista = double.tryParse((map['valor'] ?? map['Valor'] ?? map['Valorv'] ?? map['valorv'] ?? map['PRO_VALOR'] ?? map['pro_valor'] ?? 0.0).toString()) ?? 0.0;
      vDinheiro = double.tryParse((map['valor_dinheiro'] ?? map['Valor_dinheiro'] ?? map['pro_valor_dinheiro'] ?? map['PRO_VALOR_DINHEIRO'] ?? vVista).toString()) ?? vVista;
      vPrazo = double.tryParse((map['valorv_prazo'] ?? map['Valorv_prazo'] ?? map['pro_valorv_prazo'] ?? map['PRO_VALORV_PRAZO'] ?? map['pro_valorp'] ?? map['Valorp'] ?? vVista).toString()) ?? vVista;
      cat = int.tryParse((map['categoria'] ?? map['Categoria'] ?? map['grupo'] ?? map['Grupo'] ?? map['Gru'] ?? map['PRO_CATEGORIA'] ?? 0).toString()) ?? 0;
      forCod = int.tryParse((map['pro_for'] ?? map['Pro_for'] ?? map['PRO_FOR'] ?? map['Codfor'] ?? map['CodFor'] ?? 0).toString()) ?? 0;
    }

    setState(() {
      _codigoController.text = cod > 0 ? cod.toString() : '';
      _nomeController.text = nome;
      _custoController.text = vCusto.toStringAsFixed(2).replaceAll('.', ',');
      _precoVistaController.text = vVista.toStringAsFixed(2).replaceAll('.', ',');
      _precoDinheiroController.text = vDinheiro.toStringAsFixed(2).replaceAll('.', ',');
      _precoPrazoController.text = vPrazo.toStringAsFixed(2).replaceAll('.', ',');

      if (cat > 0) _subgrupoSelecionadoId = cat;
      if (forCod > 0) _fornecedorSelecionadoId = forCod;
    });

    // Busca as variações de grade cadastradas para esta mercadoria
    if (cod > 0) {
      _gradeService.fetchGradesProduto(cod).then((grades) {
        if (mounted && grades.isNotEmpty) {
          setState(() {
            _gradesProduto = grades;
          });
        }
      });
    }
  }

  Future<void> _abrirAdicionarVariacaoGradeModal({Map<String, dynamic>? itemEdicao, int? indexEdicao}) async {
    if (_tamanhosGlobais.isEmpty) {
      try {
        final service = TamanhoService();
        _tamanhosGlobais = await service.fetchTamanhos();
      } catch (_) {}
    }

    if (_tamanhosGlobais.isEmpty) {
      _mostrarErro('Nenhum tamanho cadastrado. Pressione F3 para cadastrar tamanhos.');
      return;
    }

    int? tamanhoSelecionado = itemEdicao != null
        ? int.tryParse((itemEdicao['tam'] ?? itemEdicao['TAM_CODIGO'] ?? 1).toString()) ?? 1
        : int.tryParse((_tamanhosGlobais.first['codigo'] ?? _tamanhosGlobais.first['TAM_CODIGO'] ?? 1).toString()) ?? 1;

    final txtValorVista = TextEditingController(
        text: itemEdicao != null
            ? (itemEdicao['valor'] ?? 0.0).toDouble().toStringAsFixed(2).replaceAll('.', ',')
            : _precoVistaController.text);
    final txtValorDinheiro = TextEditingController(
        text: itemEdicao != null
            ? (itemEdicao['valor_dinheiro'] ?? 0.0).toDouble().toStringAsFixed(2).replaceAll('.', ',')
            : _precoDinheiroController.text);
    final txtValorPrazo = TextEditingController(
        text: itemEdicao != null
            ? (itemEdicao['valor_prazo'] ?? 0.0).toDouble().toStringAsFixed(2).replaceAll('.', ',')
            : _precoPrazoController.text);
    final txtQuantidade = TextEditingController(
        text: itemEdicao != null
            ? (itemEdicao['quantidade'] ?? itemEdicao['GRA_QUANTIDADE'] ?? 1.0).toString()
            : '1');
    final txtCor = TextEditingController(
        text: (itemEdicao?['cor'] ?? itemEdicao?['GRA_COR'] ?? '').toString());

    final proCodAtual = int.tryParse(_codigoController.text.trim()) ?? 0;
    final txtCodBarra = TextEditingController(
      text: (itemEdicao?['codbarra'] ?? itemEdicao?['GRA_CODBARRA'] ?? '').toString().isNotEmpty
          ? (itemEdicao?['codbarra'] ?? itemEdicao?['GRA_CODBARRA']).toString()
          : ZebraPrinterService.gerarEan13(proCodigo: proCodAtual, tamCodigo: tamanhoSelecionado),
    );

    bool permissaoQtdConcedida = false;
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) {
        final primColor = _getPrimaryColor();
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            itemEdicao != null ? 'Editar Variação de Grade' : 'Adicionar Variação de Grade (Tamanho)',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: StatefulBuilder(
            builder: (context, setDialogState) {
              return Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<int>(
                        value: tamanhoSelecionado,
                        decoration: const InputDecoration(labelText: 'Tamanho *', border: OutlineInputBorder()),
                        items: _tamanhosGlobais.map((t) {
                          final int cod = int.tryParse((t['codigo'] ?? t['TAM_CODIGO'] ?? 0).toString()) ?? 0;
                          final String desc = (t['tamanho'] ?? t['TAM_TAMANHO'] ?? '').toString().toUpperCase();
                          final String sigla = (t['sigla'] ?? t['TAM_SIGLA'] ?? '').toString().toUpperCase();
                          final String label = sigla.isNotEmpty ? '$desc ($sigla)' : desc;
                          return DropdownMenuItem<int>(
                            value: cod,
                            child: Text(label.isEmpty ? 'Tamanho #$cod' : label, style: const TextStyle(fontWeight: FontWeight.bold)),
                          );
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() {
                              tamanhoSelecionado = v;
                              if (txtCodBarra.text.isEmpty || txtCodBarra.text.startsWith('789')) {
                                txtCodBarra.text = ZebraPrinterService.gerarEan13(proCodigo: proCodAtual, tamCodigo: v);
                              }
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: txtCor,
                        keyboardType: TextInputType.text,
                        decoration: const InputDecoration(
                          labelText: 'Cor da Variação (ex: Azul, Preto, Branco)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: txtCodBarra,
                        keyboardType: TextInputType.text,
                        decoration: InputDecoration(
                          labelText: 'Código de Barras Específico da Grade',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.qr_code),
                            tooltip: 'Gerar EAN-13 Único',
                            onPressed: () {
                              setDialogState(() {
                                txtCodBarra.text = ZebraPrinterService.gerarEan13(
                                  proCodigo: proCodAtual,
                                  tamCodigo: tamanhoSelecionado,
                                );
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: txtValorVista,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Preço À Vista (R\$)', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: txtValorDinheiro,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Preço Dinheiro (R\$)', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: txtValorPrazo,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Preço À Prazo (R\$)', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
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
                                fillColor: !permissaoQtdConcedida ? Colors.grey.shade200 : Colors.white,
                                suffixIcon: Icon(
                                  permissaoQtdConcedida ? Icons.lock_open : Icons.lock,
                                  color: permissaoQtdConcedida ? Colors.green : Colors.red,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: Icon(
                              permissaoQtdConcedida ? Icons.lock_open_rounded : Icons.lock_rounded,
                              color: permissaoQtdConcedida ? Colors.green : Colors.red,
                            ),
                            tooltip: 'Autorizar Alteração de Estoque',
                            onPressed: () async {
                              final autorizou = await AuthPermissionDialog.checkPermission(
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
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primColor),
              onPressed: () {
                final tamObj = _tamanhosGlobais.firstWhere(
                  (t) => (int.tryParse((t['codigo'] ?? t['TAM_CODIGO'] ?? 0).toString()) ?? 0) == tamanhoSelecionado,
                  orElse: () => _tamanhosGlobais.first,
                );

                final int tamCod = int.tryParse((tamObj['codigo'] ?? tamObj['TAM_CODIGO'] ?? 0).toString()) ?? 0;
                final String tamDesc = (tamObj['tamanho'] ?? tamObj['TAM_TAMANHO'] ?? '').toString().toUpperCase();
                final String tamSigla = (tamObj['sigla'] ?? tamObj['TAM_SIGLA'] ?? '').toString().toUpperCase();

                final double vVista = double.tryParse(txtValorVista.text.replaceAll('.', '').replaceAll(',', '.')) ?? 0.0;
                final double vDinheiro = double.tryParse(txtValorDinheiro.text.replaceAll('.', '').replaceAll(',', '.')) ?? 0.0;
                final double vPrazo = double.tryParse(txtValorPrazo.text.replaceAll('.', '').replaceAll(',', '.')) ?? 0.0;
                final double qtdVal = double.tryParse(txtQuantidade.text.replaceAll('.', '').replaceAll(',', '.')) ?? 1.0;
                final String corVal = txtCor.text.trim();

                final int proCod = int.tryParse(_codigoController.text.trim()) ?? 0;
                final String graCodBarra = txtCodBarra.text.trim().isNotEmpty
                    ? txtCodBarra.text.trim()
                    : (itemEdicao?['codbarra'] ??
                        itemEdicao?['GRA_CODBARRA'] ??
                        ZebraPrinterService.gerarEan13(proCodigo: proCod, tamCodigo: tamCod));

                final mapaGrade = {
                  'tam': tamCod,
                  'TAM_CODIGO': tamCod,
                  'tamanho': tamDesc,
                  'TAM_TAMANHO': tamDesc,
                  'sigla': tamSigla,
                  'TAM_SIGLA': tamSigla,
                  'cor': corVal,
                  'GRA_COR': corVal,
                  'valor': vVista,
                  'valor_dinheiro': vDinheiro,
                  'valor_prazo': vPrazo,
                  'quantidade': qtdVal,
                  'GRA_QUANTIDADE': qtdVal,
                  'codbarra': graCodBarra,
                  'GRA_CODBARRA': graCodBarra,
                };

                setState(() {
                  if (indexEdicao != null && indexEdicao >= 0 && indexEdicao < _gradesProduto.length) {
                    _gradesProduto[indexEdicao] = mapaGrade;
                  } else {
                    _gradesProduto.add(mapaGrade);
                  }
                });

                Navigator.pop(ctx);
              },
              child: Text(itemEdicao != null ? 'Salvar' : 'Adicionar', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _calcularDescontosPreco(String valPrazoText) {
    final valPrazo = double.tryParse(valPrazoText.replaceAll('.', '').replaceAll(',', '.')) ?? 0.0;
    if (valPrazo > 0) {
      final vista = valPrazo * 0.95;
      final dinheiro = valPrazo * 0.90;
      setState(() {
        _precoVistaController.text = vista.toStringAsFixed(2).replaceAll('.', ',');
        _precoDinheiroController.text = dinheiro.toStringAsFixed(2).replaceAll('.', ',');
      });
    }
  }

  void _mostrarErro(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red[800]),
    );
  }

  void _mostrarSucesso(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.green[800]),
    );
  }

  double _parseMoney(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return 0.0;
    if (clean.contains(',')) {
      final normalized = clean.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(normalized) ?? 0.0;
    }
    return double.tryParse(clean) ?? 0.0;
  }

  Future<void> _salvarProdutoRapido() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final cod = int.tryParse(_codigoController.text.trim()) ?? 0;
      final nome = _nomeController.text.trim().toUpperCase();
      final valCusto = _parseMoney(_custoController.text);
      final valVista = _parseMoney(_precoVistaController.text);
      final valDinheiro = _parseMoney(_precoDinheiroController.text);
      final valPrazo = _parseMoney(_precoPrazoController.text);

      final payload = {
        "codigo": cod,
        "Pro_codigo": cod,
        "pro_codigo": cod,
        "Nome": nome,
        "nome": nome,
        "Pro_nome": nome,
        "Codbarra": ZebraPrinterService.gerarEan13(proCodigo: cod),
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
        "Categoria": _subgrupoSelecionadoId ?? 1,
        "Grupo": _subgrupoSelecionadoId ?? 1,
        "grupo": _subgrupoSelecionadoId ?? 1,
        "pro_gru": _subgrupoSelecionadoId ?? 1,
        "Pro_for": _fornecedorSelecionadoId ?? 1,
        "pro_for": _fornecedorSelecionadoId ?? 1,
        "fornecedor": _fornecedorSelecionadoId ?? 1,
        "codfor": _fornecedorSelecionadoId ?? 1,
        "CodFor": _fornecedorSelecionadoId ?? 1,
        "PRO_FOR": _fornecedorSelecionadoId ?? 1,
        "Estado": "ATIVO",
        "Quantidade": 1.0,
      };

      bool salvou = false;
      if (widget.produtoEdicao != null) {
        salvou = await _produtoService.atualizarProduto(payload);
        if (!salvou) {
          final res = await _produtoService.criarProduto(payload);
          salvou = res != null;
        }
      } else {
        final res = await _produtoService.criarProduto(payload);
        salvou = res != null;
      }

      if (salvou) {
        if (_gradesProduto.isNotEmpty && cod > 0) {
          for (var itemGrade in _gradesProduto) {
            final int tamId = itemGrade['tam'] ?? itemGrade['TAM_CODIGO'] ?? 1;
            final double qtdVal = (itemGrade['quantidade'] ?? itemGrade['GRA_QUANTIDADE'] ?? 1.0).toDouble();
            final String gCodBarra = itemGrade['codbarra'] ??
                itemGrade['GRA_CODBARRA'] ??
                ZebraPrinterService.gerarEan13(proCodigo: cod, tamCodigo: tamId);

            await _gradeService.salvarGrade({
              'pro': cod,
              'tam': tamId,
              'valor': itemGrade['valor'] ?? valVista,
              'valor_dinheiro': itemGrade['valor_dinheiro'] ?? valDinheiro,
              'valor_prazo': itemGrade['valor_prazo'] ?? valPrazo,
              'quantidade': qtdVal,
              'gra_quantidade': qtdVal,
              'codbarra': gCodBarra,
              'gra_codbarra': gCodBarra,
            });
          }
        }

        _mostrarSucesso('Produto "$nome" ${widget.produtoEdicao != null ? "atualizado" : "cadastrado"} com sucesso!');

        if (Navigator.canPop(context)) {
          Navigator.pop(context, true);
        } else {
          _limparFormulario();
        }
      } else {
        _mostrarErro('Falha ao salvar produto.');
      }
    } catch (e) {
      _mostrarErro('Erro ao salvar produto: $e');
    } finally {
      setState(() => _isSaving = false);
    }
  }

  void _limparFormulario() {
    _nomeController.clear();
    _custoController.text = '0,00';
    _precoVistaController.text = '0,00';
    _precoDinheiroController.text = '0,00';
    _precoPrazoController.text = '0,00';
    setState(() {
      _gradesProduto.clear();
    });
    _carregarDados();
  }

  Future<void> _abrirImprimirEtiquetaModal() async {
    final nome = _nomeController.text.trim().toUpperCase();
    final codStr = _codigoController.text.trim();
    final cod = int.tryParse(codStr) ?? 0;
    final valVista = _parseMoney(_precoVistaController.text);
    final valDinheiro = _parseMoney(_precoDinheiroController.text);
    final valPrazo = _parseMoney(_precoPrazoController.text);

    if (_gradesProduto.isNotEmpty && cod > 0) {
      final itensGrade = _gradesProduto.map((g) {
        final tamCod = int.tryParse((g['tam'] ?? g['TAM_CODIGO'] ?? 0).toString()) ?? 0;
        final tamDesc = (g['tamanho'] ?? g['TAM_TAMANHO'] ?? g['sigla'] ?? g['TAM_SIGLA'] ?? '').toString().toUpperCase();
        final rawCodBarra = (g['codbarra'] ?? g['GRA_CODBARRA'] ?? '').toString().trim();
        final codBarra = rawCodBarra.isNotEmpty
            ? rawCodBarra
            : ZebraPrinterService.gerarEan13(proCodigo: cod, tamCodigo: tamCod > 0 ? tamCod : null);
        final vVista = double.tryParse((g['valor'] ?? g['GRA_VALOR'] ?? valVista).toString()) ?? valVista;
        final vDin = double.tryParse((g['valor_dinheiro'] ?? g['GRA_VALOR_DINHEIRO'] ?? valDinheiro).toString()) ?? valDinheiro;
        final vPrz = double.tryParse((g['valor_prazo'] ?? g['GRA_VALOR_PRAZO'] ?? valPrazo).toString()) ?? valPrazo;

        return {
          'codigo': cod,
          'nome': (tamDesc.isNotEmpty && !nome.contains(tamDesc)) ? '$nome $tamDesc'.trim() : nome,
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

    final prodPayload = <String, dynamic>{
      'codigo': cod,
      'nome': nome.isNotEmpty ? nome : 'PRODUTO NOVO',
      'codbarra': ZebraPrinterService.gerarEan13(proCodigo: cod),
      'valorPrazo': valPrazo,
      'valorVista': valVista,
      'valorDinheiro': valDinheiro,
      'qtd': 1,
    };

    await ImpressaoEtiquetasZebraDialog.exibir(
      context,
      produtoInicial: prodPayload,
    );
  }

  @override
  Widget build(BuildContext context) {
    final primColor = _getPrimaryColor();

    return RawKeyboardListener(
      focusNode: FocusNode(),
      autofocus: true,
      onKey: (event) {
        if (event is RawKeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.f2) {
            // F2 - Grade de Tamanhos (Adicionar Variação)
            _abrirAdicionarVariacaoGradeModal();
          } else if (event.logicalKey == LogicalKeyboardKey.f3) {
            // F3 - Tamanhos
            Navigator.push(context, MaterialPageRoute(builder: (c) => const TamanhosPage()));
          } else if (event.logicalKey == LogicalKeyboardKey.f4) {
            // F4 - Grupos/Subgrupos
            Navigator.push(context, MaterialPageRoute(builder: (c) => const GrupoSubGrupoPage()));
          } else if (event.logicalKey == LogicalKeyboardKey.f5) {
            // F5 - Impressão Zebra
            _abrirImprimirEtiquetaModal();
          } else if (event.logicalKey == LogicalKeyboardKey.f10) {
            // F10 - Salvar Produto / Atualizar Produto
            _salvarProdutoRapido();
          }
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FA),
        appBar: AppBar(
          title: const Text('Cadastro Rápido de Produtos', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: primColor,
          elevation: 0,
          leading: widget.onOpenDrawer != null
              ? IconButton(icon: const Icon(Icons.menu), onPressed: widget.onOpenDrawer)
              : null,
          actions: [
            IconButton(
              icon: const Icon(Icons.qr_code_2_rounded),
              tooltip: 'F5 - Imprimir Etiquetas Zebra',
              onPressed: _abrirImprimirEtiquetaModal,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Barra de Atalhos Diretos
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: primColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: primColor.withOpacity(0.2)),
                        ),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.start,
                          children: [
                            ActionChip(
                              avatar: const Icon(Icons.grid_on_rounded, size: 18),
                              label: const Text('F2 - Grade de Tamanhos', style: TextStyle(fontWeight: FontWeight.bold)),
                              onPressed: _abrirAdicionarVariacaoGradeModal,
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.straighten_rounded, size: 18),
                              label: const Text('F3 - Tamanhos', style: TextStyle(fontWeight: FontWeight.bold)),
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => const TamanhosPage())),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.folder_copy_rounded, size: 18),
                              label: const Text('F4 - Grupos/Subgrupos', style: TextStyle(fontWeight: FontWeight.bold)),
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => const GrupoSubGrupoPage())),
                            ),
                            ActionChip(
                              backgroundColor: Colors.blue.shade100,
                              avatar: const Icon(Icons.print_rounded, size: 18, color: Colors.blue),
                              label: const Text('F5 - Etiquetas Zebra', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                              onPressed: _abrirImprimirEtiquetaModal,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Card Principal do Formulário
                      Card(
                        elevation: 3,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Dados Básicos da Mercadoria', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              const Divider(height: 24),

                              Row(
                                children: [
                                  // Código
                                  SizedBox(
                                    width: 140,
                                    child: TextFormField(
                                      controller: _codigoController,
                                      decoration: const InputDecoration(
                                        labelText: 'Código *',
                                        border: OutlineInputBorder(),
                                      ),
                                      validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
                                    ),
                                  ),
                                  const SizedBox(width: 16),

                                  // Nome do Produto (Caixa Alta Automática)
                                  Expanded(
                                    child: TextFormField(
                                      controller: _nomeController,
                                      autofocus: true,
                                      inputFormatters: [UpperCaseTextFormatter()],
                                      textCapitalization: TextCapitalization.characters,
                                      decoration: const InputDecoration(
                                        labelText: 'Descrição / Nome do Produto *',
                                        hintText: 'Ex: CAMISETA POLO MASCULINA G',
                                        border: OutlineInputBorder(),
                                      ),
                                      validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),

                              Row(
                                children: [
                                  // Subgrupo
                                  Expanded(
                                    child: DropdownButtonFormField<int>(
                                      value: _subgrupoSelecionadoId,
                                      decoration: const InputDecoration(
                                        labelText: 'Subgrupo / Categoria *',
                                        border: OutlineInputBorder(),
                                      ),
                                      items: _subgrupos.map((sg) {
                                        final cod = int.tryParse((sg['codigo'] ?? sg['GRU_CODIGO'] ?? 0).toString()) ?? 0;
                                        final nome = (sg['nome'] ?? sg['GRU_NOME'] ?? '').toString().toUpperCase();
                                        return DropdownMenuItem<int>(
                                          value: cod,
                                          child: Text(nome.isEmpty ? 'Subgrupo #$cod' : nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                                        );
                                      }).toList(),
                                      onChanged: (val) => setState(() => _subgrupoSelecionadoId = val),
                                    ),
                                  ),
                                  const SizedBox(width: 16),

                                  // Fornecedor
                                  Expanded(
                                    child: DropdownButtonFormField<int>(
                                      value: _fornecedorSelecionadoId,
                                      decoration: const InputDecoration(
                                        labelText: 'Fornecedor *',
                                        border: OutlineInputBorder(),
                                      ),
                                      items: _fornecedores.map((f) {
                                        final cod = int.tryParse((f['codigo'] ?? f['FOR_CODIGO'] ?? f['for_codigo'] ?? 0).toString()) ?? 0;
                                        final nome = (f['nome'] ?? f['FOR_NOME'] ?? f['razao'] ?? f['FOR_RAZAO'] ?? f['fantasia'] ?? f['FOR_FANTASIA'] ?? '').toString().toUpperCase();
                                        return DropdownMenuItem<int>(
                                          value: cod,
                                          child: Text(nome.isEmpty ? 'FORNECEDOR #$cod' : nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                                        );
                                      }).toList(),
                                      onChanged: (val) => setState(() => _fornecedorSelecionadoId = val),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),

                              const Text('Valores de Custo e Precificação (R\$)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              const Divider(height: 24),

                              Row(
                                children: [
                                  // Preço Custo
                                  Expanded(
                                    child: TextFormField(
                                      controller: _custoController,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Valor Custo (R\$)',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),

                                  // Preço A Prazo (Calcula os demais automaticamente)
                                  Expanded(
                                    child: TextFormField(
                                      controller: _precoPrazoController,
                                      keyboardType: TextInputType.number,
                                      onChanged: _calcularDescontosPreco,
                                      decoration: const InputDecoration(
                                        labelText: 'Preço A Prazo (10x) *',
                                        border: OutlineInputBorder(),
                                      ),
                                      validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
                                    ),
                                  ),
                                  const SizedBox(width: 12),

                                  // Preço À Vista (Débito/PIX)
                                  Expanded(
                                    child: TextFormField(
                                      controller: _precoVistaController,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Preço À Vista (PIX/Débito) *',
                                        border: OutlineInputBorder(),
                                      ),
                                      validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
                                    ),
                                  ),
                                  const SizedBox(width: 12),

                                  // Preço Dinheiro (Espécie)
                                  Expanded(
                                    child: TextFormField(
                                      controller: _precoDinheiroController,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Preço Dinheiro (Espécie) *',
                                        border: OutlineInputBorder(),
                                      ),
                                      validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
                                    ),
                                  ),
                                ],
                              ),
                                const SizedBox(height: 24),

                                // Seção de Grade de Tamanhos (Variações)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text('Grade de Tamanhos (Variações do Produto)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: primColor,
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      ),
                                      onPressed: _abrirAdicionarVariacaoGradeModal,
                                      icon: const Icon(Icons.add, size: 18, color: Colors.white),
                                      label: const Text('Adicionar Variação (F2)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ),
                                const Divider(height: 20),

                                if (_gradesProduto.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade100,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: Colors.grey.shade300),
                                      ),
                                      child: const Row(
                                        children: [
                                          Icon(Icons.info_outline, color: Colors.grey),
                                          SizedBox(width: 10),
                                          Text('Nenhuma variação de grade adicionada. Clique em "+ Adicionar Variação (F2)" para configurar tamanhos.', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),
                                  )
                                else
                                  Table(
                                     columnWidths: const {
                                       0: FlexColumnWidth(1.8),
                                       1: FlexColumnWidth(1),
                                       2: FlexColumnWidth(1.4),
                                       3: FlexColumnWidth(0.9),
                                       4: FlexColumnWidth(1.4),
                                       5: FlexColumnWidth(1.4),
                                       6: FlexColumnWidth(1.4),
                                       7: FlexColumnWidth(1.3),
                                     },
                                     border: TableBorder.all(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(8)),
                                     children: [
                                       TableRow(
                                         decoration: BoxDecoration(color: Colors.grey.shade100),
                                         children: const [
                                           TableCell(child: Padding(padding: EdgeInsets.all(8), child: Text('Tamanho', style: TextStyle(fontWeight: FontWeight.bold)))),
                                           TableCell(child: Padding(padding: EdgeInsets.all(8), child: Text('Sigla', style: TextStyle(fontWeight: FontWeight.bold)))),
                                           TableCell(child: Padding(padding: EdgeInsets.all(8), child: Text('Cor', style: TextStyle(fontWeight: FontWeight.bold)))),
                                           TableCell(child: Padding(padding: EdgeInsets.all(8), child: Text('Qtd', style: TextStyle(fontWeight: FontWeight.bold)))),
                                           TableCell(child: Padding(padding: EdgeInsets.all(8), child: Text('Preço Vista', style: TextStyle(fontWeight: FontWeight.bold)))),
                                           TableCell(child: Padding(padding: EdgeInsets.all(8), child: Text('Preço Dinheiro', style: TextStyle(fontWeight: FontWeight.bold)))),
                                           TableCell(child: Padding(padding: EdgeInsets.all(8), child: Text('Preço Prazo', style: TextStyle(fontWeight: FontWeight.bold)))),
                                           TableCell(child: Padding(padding: EdgeInsets.all(8), child: Text('Ações', style: TextStyle(fontWeight: FontWeight.bold)))),
                                         ],
                                       ),
                                       ..._gradesProduto.asMap().entries.map((entry) {
                                         final idx = entry.key;
                                         final g = entry.value;
                                         final tamDesc = (g['tamanho'] ?? g['TAM_TAMANHO'] ?? 'Tamanho').toString();
                                         final tamSigla = (g['sigla'] ?? g['TAM_SIGLA'] ?? '-').toString();
                                         final corNome = (g['cor'] ?? g['GRA_COR'] ?? '').toString();
                                         final double qtdVal = (g['quantidade'] ?? g['GRA_QUANTIDADE'] ?? 1.0).toDouble();
                                         final double vVista = (g['valor'] ?? 0.0).toDouble();
                                         final double vDin = (g['valor_dinheiro'] ?? 0.0).toDouble();
                                         final double vPrazo = (g['valor_prazo'] ?? 0.0).toDouble();

                                         return TableRow(
                                           children: [
                                             TableCell(child: Padding(padding: const EdgeInsets.all(8), child: Text(tamDesc, style: const TextStyle(fontWeight: FontWeight.bold)))),
                                             TableCell(child: Padding(padding: const EdgeInsets.all(8), child: Text(tamSigla))),
                                             TableCell(child: Padding(padding: const EdgeInsets.all(8), child: Text(corNome.isEmpty ? '-' : corNome, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.purple)))),
                                             TableCell(child: Padding(padding: const EdgeInsets.all(8), child: Text(qtdVal.toStringAsFixed(0), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)))),
                                             TableCell(child: Padding(padding: const EdgeInsets.all(8), child: Text('R\$ ${vVista.toStringAsFixed(2).replaceAll(".", ",")}'))),
                                             TableCell(child: Padding(padding: const EdgeInsets.all(8), child: Text('R\$ ${vDin.toStringAsFixed(2).replaceAll(".", ",")}'))),
                                             TableCell(child: Padding(padding: const EdgeInsets.all(8), child: Text('R\$ ${vPrazo.toStringAsFixed(2).replaceAll(".", ",")}'))),
                                             TableCell(
                                               child: Row(
                                                 mainAxisSize: MainAxisSize.min,
                                                 children: [
                                                   IconButton(
                                                     icon: const Icon(Icons.edit_outlined, color: Colors.blue, size: 20),
                                                     tooltip: 'Editar Variação',
                                                     onPressed: () => _abrirAdicionarVariacaoGradeModal(itemEdicao: g, indexEdicao: idx),
                                                   ),
                                                   IconButton(
                                                     icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                                     tooltip: 'Excluir Variação',
                                                     onPressed: () {
                                                       setState(() {
                                                         _gradesProduto.removeAt(idx);
                                                       });
                                                     },
                                                   ),
                                                 ],
                                               ),
                                             ),
                                           ],
                                         );
                                       }).toList(),
                                     ],
                                   ),

                                const SizedBox(height: 32),

                              // Botões de Ação
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _limparFormulario,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text('Limpar'),
                                  ),
                                  const SizedBox(width: 16),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primColor,
                                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                                    ),
                                    onPressed: _isSaving ? null : _salvarProdutoRapido,
                                    icon: _isSaving
                                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                        : const Icon(Icons.save_rounded, color: Colors.white),
                                    label: const Text('SALVAR PRODUTO (F10)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
