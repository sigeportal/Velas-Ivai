import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/Services/GradeService.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Services/ZebraPrinterService.dart';
import 'package:pdv_portal/Utils/UpperCaseTextFormatter.dart';

class ImpressaoEtiquetasZebraDialog extends StatefulWidget {
  final Map<String, dynamic>? produtoInicial;
  final List<Map<String, dynamic>>? itensIniciais;

  const ImpressaoEtiquetasZebraDialog({
    Key? key,
    this.produtoInicial,
    this.itensIniciais,
  }) : super(key: key);

  /// Método estático utilitário para exibir a modal uniformizada de etiquetas Zebra em qualquer tela do sistema
  static Future<void> exibir(
    BuildContext context, {
    Map<String, dynamic>? produtoInicial,
    List<Map<String, dynamic>>? itensIniciais,
  }) async {
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => ImpressaoEtiquetasZebraDialog(
        produtoInicial: produtoInicial,
        itensIniciais: itensIniciais,
      ),
    );
  }

  @override
  State<ImpressaoEtiquetasZebraDialog> createState() =>
      _ImpressaoEtiquetasZebraDialogState();
}

class _ImpressaoEtiquetasZebraDialogState
    extends State<ImpressaoEtiquetasZebraDialog> {
  final _f = NumberFormat('##0.00', 'pt_BR');
  final _gradeService = GradeService();

  // Controllers do Formulário de Entrada Superior
  final _txtCodigoSearch = TextEditingController();
  final _txtNomeSearch = TextEditingController();
  final _txtTamanhoSearch = TextEditingController();
  final _txtDinheiro = TextEditingController(text: '0,00');
  final _txtVista = TextEditingController(text: '0,00');
  final _txtPrazo = TextEditingController(text: '0,00');
  final _txtQtdInput = TextEditingController(text: '1');
  final _txtCodBarra = TextEditingController();

  // Controllers de Configuração de Impressão
  final _txtCaminhoIpImpressora = TextEditingController(text: '192.168.1.100');
  final _txtDensidade = TextEditingController(text: '15');
  bool _inverterImpressao = false;

  // Modelo de layout selecionado (padrão ACBr 2 Colunas)
  String _layoutSelecionado =
      'ZB 2 Colunas Dinheiro/Prazo/Vista Com Mensagem (ACBr)';

  final List<String> _opcoesLayout = [
    'ZB 2 Colunas Dinheiro/Prazo/Vista Com Mensagem (ACBr)',
    'ZB 2 Colunas Prazo/Vista',
    'ZB 3 Colunas',
    'ZB 1 Colunas Prazo/Vista',
    'ZB 2 Colunas Prazo/Vista Com Mensagem',
  ];

  // Lista de itens a serem impressos na batelada
  final List<Map<String, dynamic>> _itensImpressao = [];

  bool _isSearching = false;
  bool _isPrinting = false;

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return const Color(0xFFC81B1B);
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : const Color(0xFFC81B1B);
  }

  @override
  void initState() {
    super.initState();

    // 1. Alimenta com itens pré-passados (se houver)
    if (widget.itensIniciais != null && widget.itensIniciais!.isNotEmpty) {
      for (var item in widget.itensIniciais!) {
        _adicionarItemFormatado(item);
      }
    }

    // 2. Alimenta com produto inicial individual (se houver)
    if (widget.produtoInicial != null) {
      _adicionarItemFormatado(widget.produtoInicial!);
    }
  }

  static String gerarEan13({required int proCodigo, int? tamCodigo}) {
    return ZebraPrinterService.gerarEan13(proCodigo: proCodigo, tamCodigo: tamCodigo);
  }

  void _adicionarItemFormatado(Map<String, dynamic> raw) {
    final int cod = int.tryParse(
            (raw['codigo'] ?? raw['PRO_CODIGO'] ?? raw['pro_codigo'] ?? 0)
                .toString()) ??
        0;
    final int tamId = int.tryParse(
            (raw['tam'] ?? raw['TAM_CODIGO'] ?? raw['tam_codigo'] ?? raw['GRA_TAM'] ?? 0).toString()) ??
        0;
    final String nomeBase = (raw['nome'] ??
            raw['PRO_NOME'] ??
            raw['pro_nome'] ??
            raw['descricao'] ??
            'PRODUTO')
        .toString()
        .toUpperCase();

    final String tamDesc = (raw['tamanho'] ?? raw['TAM_TAMANHO'] ?? raw['sigla'] ?? raw['TAM_SIGLA'] ?? '').toString().toUpperCase();
    final String nome = (tamDesc.isNotEmpty && !nomeBase.contains(tamDesc))
        ? '$nomeBase $tamDesc'.trim()
        : nomeBase;

    final String rawCodBarra = (raw['codbarra'] ??
            raw['GRA_CODBARRA'] ??
            raw['gra_codbarra'] ??
            raw['PRO_CODBARRA'] ??
            raw['pro_codbarra'] ??
            raw['barcode'] ??
            '')
        .toString()
        .trim();

    final String codbarra = (rawCodBarra.isNotEmpty && rawCodBarra.length >= 8 && !rawCodBarra.contains('7890000000000'))
        ? rawCodBarra
        : gerarEan13(proCodigo: cod, tamCodigo: tamId > 0 ? tamId : null);

    final double valPrazo = (raw['valorPrazo'] ??
            raw['valor_prazo'] ??
            raw['GRA_VALOR_PRAZO'] ??
            raw['PRO_VALORV_PRAZO'] ??
            raw['pro_valorv_prazo'] ??
            raw['valor'] ??
            raw['preco'] ??
            0.0)
        .toDouble();

    final double valVista = (raw['valorVista'] ??
            raw['valor'] ??
            raw['GRA_VALOR'] ??
            raw['PRO_VALOR'] ??
            raw['pro_valor'] ??
            (valPrazo > 0 ? valPrazo * 0.95 : 0.0))
        .toDouble();

    final double valDinheiro = (raw['valorDinheiro'] ??
            raw['valor_dinheiro'] ??
            raw['GRA_VALOR_DINHEIRO'] ??
            raw['PRO_VALOR_DINHEIRO'] ??
            raw['pro_valor_dinheiro'] ??
            (valPrazo > 0 ? valPrazo * 0.90 : 0.0))
        .toDouble();

    final int qtd = int.tryParse(
            (raw['qtd'] ?? raw['quantidade'] ?? raw['QTD'] ?? 1).toString()) ??
        1;

    setState(() {
      _itensImpressao.add({
        'codigo': cod,
        'nome': nome,
        'tamanho': tamDesc,
        'tam': tamId,
        'codbarra': codbarra,
        'valorPrazo': valPrazo,
        'valorVista': valVista,
        'valorDinheiro': valDinheiro,
        'qtd': qtd < 1 ? 1 : qtd,
      });
    });
  }

  Future<void> _buscarProdutoPorCodigoOuNome({String? termoFiltro}) async {
    final termo = termoFiltro ?? _txtCodigoSearch.text.trim();

    setState(() => _isSearching = true);
    try {
      final produtosService = ProdutosService();
      final resultados = await produtosService.fetchProdutos(busca: termo, limit: 30);

      if (resultados.length == 1) {
        await _selecionarProduto(resultados.first);
      } else {
        await _abrirPopupBuscaProdutos(termoInicial: termo, resultadosIniciais: resultados);
      }
    } catch (e) {
      _mostrarAlerta('Erro ao buscar produtos: $e');
    } finally {
      setState(() => _isSearching = false);
    }
  }

  Future<void> _selecionarProduto(Produtos prod, {BuildContext? modalCtx}) async {
    // 1. Busca se o produto possui variações de grade cadastradas
    List<Map<String, dynamic>> grades = [];
    try {
      grades = await _gradeService.fetchGradesProduto(prod.codigo);
    } catch (_) {}

    if (grades.isNotEmpty) {
      if (modalCtx != null && Navigator.canPop(modalCtx)) {
        Navigator.pop(modalCtx);
      }
      if (!mounted) return;
      await _abrirModalSelecaoGradeEtiquetas(prod, grades);
      return;
    }

    // Se NÃO tem grade, preenche os campos do formulário superior com o produto simples
    final double valPrazo = prod.valorv_prazo > 0 ? prod.valorv_prazo : prod.valor;
    final double valVista = prod.valor;
    final double valDinheiro = prod.valor_dinheiro > 0 ? prod.valor_dinheiro : (valPrazo > 0 ? valPrazo * 0.90 : prod.valor);

    setState(() {
      _txtCodigoSearch.text = prod.codigo.toString();
      _txtNomeSearch.text = prod.nome.toUpperCase();
      _txtCodBarra.text = prod.codbarra.isNotEmpty ? prod.codbarra : ZebraPrinterService.gerarEan13(proCodigo: prod.codigo);
      _txtPrazo.text = valPrazo.toStringAsFixed(2).replaceAll('.', ',');
      _txtVista.text = valVista.toStringAsFixed(2).replaceAll('.', ',');
      _txtDinheiro.text = valDinheiro.toStringAsFixed(2).replaceAll('.', ',');
    });

    if (modalCtx != null && Navigator.canPop(modalCtx)) {
      Navigator.pop(modalCtx);
    }
  }

  Future<void> _abrirModalSelecaoGradeEtiquetas(
    Produtos prod,
    List<Map<String, dynamic>> grades,
  ) async {
    final primColor = _getPrimaryColor();

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: primColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.grid_view_rounded, color: primColor, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Opções de Grade da Mercadoria',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text(
                    '#${prod.codigo} - ${prod.nome.toUpperCase()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.grey),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
        content: SizedBox(
          width: 700,
          height: 480,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Barra de Ação Rápida Superior (Adicionar Todas as Grades)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Colors.blue, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Este produto tem ${grades.length} tamanhos cadastrados. Selecione uma variação individual ou inclua todas de uma só vez:',
                        style: TextStyle(fontSize: 12, color: Colors.blue.shade900),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.playlist_add_check_rounded, size: 18, color: Colors.white),
                      label: Text(
                        'Inserir Todas (${grades.length})',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12),
                      ),
                      onPressed: () {
                        for (final g in grades) {
                          _adicionarGradeItemNaBatelada(prod, g);
                        }
                        Navigator.pop(ctx);
                        _mostrarSucesso('${grades.length} variações da grade adicionadas à lista de impressão!');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Lista de Variações de Grade
              Expanded(
                child: ListView.separated(
                  itemCount: grades.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final g = grades[idx];
                    final int tamCod = int.tryParse((g['tam'] ?? g['TAM_CODIGO'] ?? g['tam_codigo'] ?? 0).toString()) ?? 0;
                    final String tamDesc = (g['tamanho'] ?? g['TAM_TAMANHO'] ?? g['sigla'] ?? g['TAM_SIGLA'] ?? 'UN').toString().toUpperCase();
                    final String sigla = (g['sigla'] ?? g['TAM_SIGLA'] ?? '').toString().toUpperCase();
                    final String labelTamanho = (sigla.isNotEmpty && sigla != tamDesc) ? '$tamDesc ($sigla)' : tamDesc;

                    final String rawCodBarra = (g['codbarra'] ?? g['GRA_CODBARRA'] ?? '').toString().trim();
                    final String codBarra = rawCodBarra.isNotEmpty
                        ? rawCodBarra
                        : ZebraPrinterService.gerarEan13(proCodigo: prod.codigo, tamCodigo: tamCod > 0 ? tamCod : null);

                    final double valPrazo = double.tryParse((g['valor_prazo'] ?? g['valorprazo'] ?? g['GRA_VALOR_PRAZO'] ?? prod.valorv_prazo).toString()) ?? (prod.valorv_prazo > 0 ? prod.valorv_prazo : prod.valor);
                    final double valVista = double.tryParse((g['valor'] ?? g['GRA_VALOR'] ?? prod.valor).toString()) ?? prod.valor;
                    final double valDinheiro = double.tryParse((g['valor_dinheiro'] ?? g['valordinheiro'] ?? g['GRA_VALOR_DINHEIRO'] ?? prod.valor_dinheiro).toString()) ?? (valPrazo > 0 ? valPrazo * 0.90 : valVista);
                    final double qtdEstoque = double.tryParse((g['quantidade'] ?? g['gra_quantidade'] ?? g['GRA_QUANTIDADE'] ?? 0.0).toString()) ?? 0.0;

                    return Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            // Badge do Tamanho
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: primColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                labelTamanho,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                            ),
                            const SizedBox(width: 14),

                            // Dados: Código de Barras e Preços
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.qr_code_rounded, size: 16, color: Colors.grey),
                                      const SizedBox(width: 4),
                                      Text(
                                        'EAN: $codBarra',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.5),
                                      ),
                                      const SizedBox(width: 12),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: qtdEstoque > 0 ? Colors.green.shade50 : Colors.red.shade50,
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: qtdEstoque > 0 ? Colors.green.shade200 : Colors.red.shade200),
                                        ),
                                        child: Text(
                                          'Estoque: ${qtdEstoque.toStringAsFixed(0)}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: qtdEstoque > 0 ? Colors.green.shade800 : Colors.red.shade800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 12,
                                    children: [
                                      Text('Prazo: R\$ ${_f.format(valPrazo)}', style: const TextStyle(fontSize: 12, color: Colors.blue, fontWeight: FontWeight.bold)),
                                      Text('Vista: R\$ ${_f.format(valVista)}', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                                      Text('Dinheiro: R\$ ${_f.format(valDinheiro)}', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Ação 1: Selecionar no Formulário Superior
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: () {
                                setState(() {
                                  _txtCodigoSearch.text = prod.codigo.toString();
                                  _txtNomeSearch.text = '${prod.nome} $tamDesc'.toUpperCase().trim();
                                  _txtCodBarra.text = codBarra;
                                  _txtPrazo.text = valPrazo.toStringAsFixed(2).replaceAll('.', ',');
                                  _txtVista.text = valVista.toStringAsFixed(2).replaceAll('.', ',');
                                  _txtDinheiro.text = valDinheiro.toStringAsFixed(2).replaceAll('.', ',');
                                });
                                Navigator.pop(ctx);
                              },
                              child: const Text('Editar/Form', style: TextStyle(fontSize: 12)),
                            ),
                            const SizedBox(width: 8),

                            // Ação 2: Adicionar Direto na Tabela
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primColor,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: const Icon(Icons.add_rounded, size: 16, color: Colors.white),
                              label: const Text('Inserir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                              onPressed: () {
                                _adicionarGradeItemNaBatelada(prod, g);
                                Navigator.pop(ctx);
                                _mostrarSucesso('Variação $labelTamanho adicionada à batelada!');
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _adicionarGradeItemNaBatelada(Produtos prod, Map<String, dynamic> g) {
    final int tamCod = int.tryParse((g['tam'] ?? g['TAM_CODIGO'] ?? g['tam_codigo'] ?? 0).toString()) ?? 0;
    final String tamDesc = (g['tamanho'] ?? g['TAM_TAMANHO'] ?? g['sigla'] ?? g['TAM_SIGLA'] ?? '').toString().toUpperCase();
    final String rawCodBarra = (g['codbarra'] ?? g['GRA_CODBARRA'] ?? '').toString().trim();
    final String codBarra = rawCodBarra.isNotEmpty
        ? rawCodBarra
        : ZebraPrinterService.gerarEan13(proCodigo: prod.codigo, tamCodigo: tamCod > 0 ? tamCod : null);

    final double valPrazo = double.tryParse((g['valor_prazo'] ?? g['valorprazo'] ?? g['GRA_VALOR_PRAZO'] ?? prod.valorv_prazo).toString()) ?? (prod.valorv_prazo > 0 ? prod.valorv_prazo : prod.valor);
    final double valVista = double.tryParse((g['valor'] ?? g['GRA_VALOR'] ?? prod.valor).toString()) ?? prod.valor;
    final double valDinheiro = double.tryParse((g['valor_dinheiro'] ?? g['valordinheiro'] ?? g['GRA_VALOR_DINHEIRO'] ?? prod.valor_dinheiro).toString()) ?? (valPrazo > 0 ? valPrazo * 0.90 : valVista);

    final String nomeExibicao = (tamDesc.isNotEmpty && !prod.nome.toUpperCase().contains(tamDesc))
        ? '${prod.nome} $tamDesc'.toUpperCase().trim()
        : prod.nome.toUpperCase().trim();

    _adicionarItemFormatado({
      'codigo': prod.codigo,
      'nome': nomeExibicao,
      'tamanho': tamDesc,
      'tam': tamCod,
      'codbarra': codBarra,
      'valorPrazo': valPrazo,
      'valorVista': valVista,
      'valorDinheiro': valDinheiro,
      'qtd': 1,
    });
  }

  Future<void> _abrirPopupBuscaProdutos({
    String termoInicial = '',
    List<Produtos>? resultadosIniciais,
  }) async {
    final produtosService = ProdutosService();
    final txtBuscaModal = TextEditingController(text: termoInicial);
    List<Produtos> lista = resultadosIniciais ?? [];
    bool carregando = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final primColor = _getPrimaryColor();

          Future<void> executarPesquisa(String q) async {
            setModalState(() => carregando = true);
            try {
              final res = await produtosService.fetchProdutos(busca: q.trim(), limit: 40);
              setModalState(() {
                lista = res;
              });
            } catch (e) {
              // fallback
            } finally {
              setModalState(() => carregando = false);
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Icon(Icons.search_rounded, color: primColor),
                const SizedBox(width: 8),
                const Text('Pesquisa de Produtos', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            content: SizedBox(
              width: 650,
              height: 480,
              child: Column(
                children: [
                  TextFormField(
                    controller: txtBuscaModal,
                    autofocus: true,
                    inputFormatters: [UpperCaseTextFormatter()],
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Digite Código, Nome ou Código de Barras...',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search),
                        onPressed: () => executarPesquisa(txtBuscaModal.text),
                      ),
                    ),
                    onFieldSubmitted: (v) => executarPesquisa(v),
                  ),
                  const SizedBox(height: 12),
                  if (carregando)
                    const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                  Expanded(
                    child: lista.isEmpty
                        ? const Center(
                            child: Text('Nenhum produto localizado com o filtro inserido.'),
                          )
                        : ListView.separated(
                            itemCount: lista.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final p = lista[index];
                              final valPrazo = p.valorv_prazo > 0 ? p.valorv_prazo : p.valor;
                              final valVista = p.valor;

                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: primColor.withOpacity(0.1),
                                  child: Text('#${p.codigo}', style: TextStyle(color: primColor, fontWeight: FontWeight.bold, fontSize: 11)),
                                ),
                                title: Text(p.nome.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                  'EAN: ${p.codbarra.isEmpty ? "N/A" : p.codbarra} | Vista: R\$ ${_f.format(valVista)} | Prazo: R\$ ${_f.format(valPrazo)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () {
                                  _selecionarProduto(p, modalCtx: ctx);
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
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _calcularPrecosAutomaticos(String valPrazoText) {
    final valPrazo =
        double.tryParse(valPrazoText.replaceAll('.', '').replaceAll(',', '.')) ?? 0.0;
    if (valPrazo > 0) {
      final vista = valPrazo * 0.95;
      final dinheiro = valPrazo * 0.90;
      setState(() {
        _txtVista.text = vista.toStringAsFixed(2).replaceAll('.', ',');
        _txtDinheiro.text = dinheiro.toStringAsFixed(2).replaceAll('.', ',');
      });
    }
  }

  void _adicionarManualNaLista() {
    final nome = _txtNomeSearch.text.trim().toUpperCase();
    final tamanho = _txtTamanhoSearch.text.trim().toUpperCase();
    if (nome.isEmpty) {
      _mostrarAlerta('Informe a descrição ou nome do produto.');
      return;
    }

    final cod = int.tryParse(_txtCodigoSearch.text.trim()) ?? 0;
    final codbarra = _txtCodBarra.text.trim().isEmpty
        ? gerarEan13(proCodigo: cod)
        : _txtCodBarra.text.trim();

    final valDin =
        double.tryParse(_txtDinheiro.text.replaceAll('.', '').replaceAll(',', '.')) ?? 0.0;
    final valVis =
        double.tryParse(_txtVista.text.replaceAll('.', '').replaceAll(',', '.')) ?? 0.0;
    final valPrz =
        double.tryParse(_txtPrazo.text.replaceAll('.', '').replaceAll(',', '.')) ?? 0.0;
    final qtd = int.tryParse(_txtQtdInput.text.trim()) ?? 1;

    setState(() {
      _itensImpressao.add({
        'codigo': cod,
        'nome': nome,
        'tamanho': tamanho,
        'codbarra': codbarra,
        'valorDinheiro': valDin,
        'valorVista': valVis,
        'valorPrazo': valPrz,
        'qtd': qtd < 1 ? 1 : qtd,
      });

      // Limpa os campos após inserir
      _txtCodigoSearch.clear();
      _txtNomeSearch.clear();
      _txtTamanhoSearch.clear();
      _txtCodBarra.clear();
      _txtDinheiro.text = '0,00';
      _txtVista.text = '0,00';
      _txtPrazo.text = '0,00';
      _txtQtdInput.text = '1';
    });
  }

  void _removerItem(int index) {
    setState(() {
      _itensImpressao.removeAt(index);
    });
  }

  void _alterarQtdItem(int index, int delta) {
    setState(() {
      final item = _itensImpressao[index];
      int atual = (item['qtd'] as int? ?? 1) + delta;
      if (atual < 1) atual = 1;
      item['qtd'] = atual;
    });
  }

  String _gerarCodigoZplFinal() {
    bool duasColunas = !_layoutSelecionado.contains('1 Colunas');
    return ZebraPrinterService.generateZplString(
      _itensImpressao,
      duasColunas: duasColunas,
    );
  }

  void _copiarZplClipboard() {
    if (_itensImpressao.isEmpty) {
      _mostrarAlerta('Adicione ao menos 1 produto na lista de impressão.');
      return;
    }
    final zpl = _gerarCodigoZplFinal();
    Clipboard.setData(ClipboardData(text: zpl));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Comandos ZPLII copiados para a Área de Transferência!'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  Future<void> _salvarArquivoTxt() async {
    if (_itensImpressao.isEmpty) {
      _mostrarAlerta('Adicione ao menos 1 produto na lista de impressão.');
      return;
    }
    final res = await ZebraPrinterService.saveProductLabelsToTxtFile(_itensImpressao);
    if (res['success'] == true) {
      _mostrarSucesso('Arquivo ZPL salvo com sucesso em: ${res['path']}');
    } else {
      _mostrarAlerta('Falha ao salvar arquivo ZPL: ${res['message']}');
    }
  }

  Future<void> _executarImpressao() async {
    if (_itensImpressao.isEmpty) {
      _mostrarAlerta('Adicione ao menos 1 produto na lista para imprimir.');
      return;
    }

    final destino = _txtCaminhoIpImpressora.text.trim();
    if (destino.isEmpty) {
      _mostrarAlerta('Informe o IP da impressora ou o caminho/driver do Spooler.');
      return;
    }

    setState(() => _isPrinting = true);
    try {
      final zplStr = _gerarCodigoZplFinal();
      bool isIpRede = RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$').hasMatch(destino);

      if (isIpRede) {
        final enviou = await ZebraPrinterService.sendRawZpl(zplStr, destino, 9100);
        if (enviou) {
          _mostrarSucesso('Etiquetas enviadas com sucesso para $destino:9100!');
        }
      } else {
        final enviou = await ZebraPrinterService.sendToWindowsSpooler(
          destino,
          utf8.encode(zplStr),
        );
        if (enviou) {
          _mostrarSucesso('Etiquetas enviadas com sucesso para a impressora $destino!');
        } else {
          _mostrarAlerta('Não foi possível enviar para a impressora $destino.');
        }
      }
    } catch (e) {
      _mostrarAlerta('Erro ao comunicar com a impressora Zebra: $e');
    } finally {
      setState(() => _isPrinting = false);
    }
  }

  void _mostrarAlerta(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red[800]),
    );
  }

  void _mostrarSucesso(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.green[800]),
    );
  }

  int get _totalEtiquetas {
    int total = 0;
    for (var item in _itensImpressao) {
      total += (item['qtd'] as int? ?? 1);
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: const Color(0xFFF5F7FA),
      child: Container(
        width: 1100,
        constraints: const BoxConstraints(maxHeight: 800),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Cabeçalho Modal alinhado com o tema corporativo
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.print_rounded, color: primaryColor, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Impressão de Etiquetas Zebra (ZPL)',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87),
                      ),
                      Text(
                        'Adicione mercadorias na batelada de impressão e configure o modelo ZPLII',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.grey),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 2. Card de Entrada Superior (Inserir Mercadoria)
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.shade200)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Dados do Produto para Inclusão',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        // Código
                        SizedBox(
                          width: 110,
                          child: TextFormField(
                            controller: _txtCodigoSearch,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Código / F12',
                              hintText: 'Cód.',
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                              suffixIcon: _isSearching
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2))
                                  : IconButton(
                                      icon: const Icon(Icons.search, size: 20),
                                      onPressed: () =>
                                          _buscarProdutoPorCodigoOuNome(),
                                    ),
                            ),
                            onFieldSubmitted: (val) =>
                                _buscarProdutoPorCodigoOuNome(),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Nome / Descrição do Produto
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: _txtNomeSearch,
                            inputFormatters: [UpperCaseTextFormatter()],
                            textCapitalization: TextCapitalization.characters,
                            decoration: InputDecoration(
                              labelText: 'Descrição / Nome do Produto',
                              hintText: 'Ex: BLUZA DE FRIO MASC.',
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Tamanho Destacado
                        SizedBox(
                          width: 100,
                          child: TextFormField(
                            controller: _txtTamanhoSearch,
                            inputFormatters: [UpperCaseTextFormatter()],
                            textCapitalization: TextCapitalization.characters,
                            decoration: InputDecoration(
                              labelText: 'Tamanho',
                              hintText: 'MEDIO, G, 36',
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Preço Dinheiro
                        Expanded(
                          flex: 1,
                          child: TextFormField(
                            controller: _txtDinheiro,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Preço Dinheiro',
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Preço À Vista
                        Expanded(
                          flex: 1,
                          child: TextFormField(
                            controller: _txtVista,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Preço à Vista',
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Preço A Prazo
                        Expanded(
                          flex: 1,
                          child: TextFormField(
                            controller: _txtPrazo,
                            keyboardType: TextInputType.number,
                            onChanged: _calcularPrecosAutomaticos,
                            decoration: InputDecoration(
                              labelText: 'Preço à Prazo',
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Qtd Etiq.
                        SizedBox(
                          width: 75,
                          child: TextFormField(
                            controller: _txtQtdInput,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Qtd',
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),

                        // Botão + Adicionar
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 15),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: _adicionarManualNaLista,
                          icon:
                              const Icon(Icons.add, size: 18, color: Colors.white),
                          label: const Text('Adicionar',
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
            const SizedBox(height: 14),

            // 3. Tabela de Batelada dos Produtos Adicionados
            Expanded(
              child: Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: Colors.grey.shade200)),
                child: _itensImpressao.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.format_list_bulleted_add,
                                size: 48, color: Colors.grey),
                            SizedBox(height: 10),
                            Text(
                              'Nenhum produto adicionado na batelada de impressão.',
                              style: TextStyle(
                                  color: Colors.grey,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15),
                            ),
                            Text(
                              'Busque um código acima ou digite os dados e clique em Adicionar.',
                              style:
                                  TextStyle(color: Colors.grey, fontSize: 13),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          // Cabeçalho da Tabela
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(14),
                                topRight: Radius.circular(14),
                              ),
                            ),
                            child: const Row(
                              children: [
                                SizedBox(
                                    width: 65,
                                    child: Text('CÓDIGO',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12))),
                                Expanded(
                                    flex: 3,
                                    child: Text('PRODUTO / DESCRIÇÃO',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12))),
                                SizedBox(
                                    width: 90,
                                    child: Text('TAMANHO',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12))),
                                Expanded(
                                    flex: 2,
                                    child: Text('COD_BARRA',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12))),
                                Expanded(
                                    flex: 1,
                                    child: Text('DINHEIRO',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12))),
                                Expanded(
                                    flex: 1,
                                    child: Text('VLR VISTA',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12))),
                                Expanded(
                                    flex: 1,
                                    child: Text('VLR PRAZO',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12))),
                                SizedBox(
                                    width: 90,
                                    child: Center(
                                        child: Text('QTD',
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12)))),
                                SizedBox(
                                    width: 50,
                                    child: Center(
                                        child: Text('AÇÕES',
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12)))),
                              ],
                            ),
                          ),
                          const Divider(height: 1),

                          // Conteúdo da Tabela
                          Expanded(
                            child: ListView.separated(
                              itemCount: _itensImpressao.length,
                              separatorBuilder: (_, __) => Divider(
                                  height: 1, color: Colors.grey.shade200),
                              itemBuilder: (context, index) {
                                final item = _itensImpressao[index];
                                final cod = item['codigo'] ?? 0;
                                final nome = item['nome'] ?? '';
                                final tamanho = (item['tamanho'] ?? '').toString();
                                final codbarra = item['codbarra'] ?? '';
                                final double din =
                                    (item['valorDinheiro'] ?? 0.0).toDouble();
                                final double vis =
                                    (item['valorVista'] ?? 0.0).toDouble();
                                final double prz =
                                    (item['valorPrazo'] ?? 0.0).toDouble();
                                final int qtd = (item['qtd'] as int? ?? 1);

                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 6),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 65,
                                        child: Text('#$cod',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13)),
                                      ),
                                      Expanded(
                                        flex: 3,
                                        child: Text(nome,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13)),
                                      ),
                                      SizedBox(
                                        width: 90,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: tamanho.isNotEmpty ? Colors.blue.shade50 : Colors.grey.shade100,
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: tamanho.isNotEmpty ? Colors.blue.shade200 : Colors.grey.shade300),
                                          ),
                                          child: Text(
                                            tamanho.isNotEmpty ? tamanho : '-',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: tamanho.isNotEmpty ? Colors.blue.shade800 : Colors.grey.shade600),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(codbarra,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey)),
                                      ),
                                      Expanded(
                                        flex: 1,
                                        child: Text('R\$ ${_f.format(din)}',
                                            style:
                                                const TextStyle(fontSize: 12)),
                                      ),
                                      Expanded(
                                        flex: 1,
                                        child: Text('R\$ ${_f.format(vis)}',
                                            style:
                                                const TextStyle(fontSize: 12)),
                                      ),
                                      Expanded(
                                        flex: 1,
                                        child: Text('R\$ ${_f.format(prz)}',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.blue)),
                                      ),

                                      // Controles de Qtd
                                      SizedBox(
                                        width: 90,
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            InkWell(
                                              onTap: () =>
                                                  _alterarQtdItem(index, -1),
                                              child: const Icon(
                                                  Icons.remove_circle_outline,
                                                  size: 18,
                                                  color: Colors.grey),
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6),
                                              child: Text('$qtd',
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 14)),
                                            ),
                                            InkWell(
                                              onTap: () =>
                                                  _alterarQtdItem(index, 1),
                                              child: const Icon(
                                                  Icons.add_circle_outline,
                                                  size: 18,
                                                  color: Colors.grey),
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Botão Excluir
                                      SizedBox(
                                        width: 50,
                                        child: IconButton(
                                          icon: const Icon(Icons.delete_outline,
                                              color: Colors.red, size: 20),
                                          tooltip: 'Remover da Lista',
                                          onPressed: () => _removerItem(index),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 14),

            // 4. Painel de Configurações de Impressora & Modelos ZPL
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.shade200)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Caminho / IP Impressora
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: _txtCaminhoIpImpressora,
                            decoration: InputDecoration(
                              labelText:
                                  'Caminho Impressora / IP (Rede TCP 9100 ou Driver Spooler)',
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Densidade
                        SizedBox(
                          width: 110,
                          child: TextFormField(
                            controller: _txtDensidade,
                            decoration: InputDecoration(
                              labelText: 'Densidade',
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Checkbox Inverter
                        Row(
                          children: [
                            Checkbox(
                              value: _inverterImpressao,
                              activeColor: primaryColor,
                              onChanged: (val) => setState(
                                  () => _inverterImpressao = val ?? false),
                            ),
                            const Text('Inverter',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const Spacer(),

                        // Resumo Total
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: primaryColor.withOpacity(0.2)),
                          ),
                          child: Text(
                            'Itens: ${_itensImpressao.length} | Total Etiquetas: $_totalEtiquetas',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: primaryColor),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Modelos de Layout ZPL
                    const Text('Modelo de Layout ZPLII:',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      children: _opcoesLayout.map((layout) {
                        final isSelected = _layoutSelecionado == layout;
                        return InkWell(
                          onTap: () =>
                              setState(() => _layoutSelecionado = layout),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Radio<String>(
                                value: layout,
                                groupValue: _layoutSelecionado,
                                activeColor: primaryColor,
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _layoutSelecionado = val);
                                  }
                                },
                              ),
                              Text(
                                layout,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: isSelected
                                      ? Colors.black87
                                      : Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 5. Barra Inferior de Ações e Botões
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Fechar',
                      style: TextStyle(color: Colors.grey, fontSize: 15)),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() => _itensImpressao.clear());
                  },
                  icon: const Icon(Icons.cleaning_services_outlined, size: 18),
                  label: const Text('Limpar Lista'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _copiarZplClipboard,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copiar ZPL'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _salvarArquivoTxt,
                  icon: const Icon(Icons.save_alt_rounded, size: 18),
                  label: const Text('Salvar .txt'),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _isPrinting ? null : _executarImpressao,
                  icon: _isPrinting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.print_rounded, color: Colors.white),
                  label: const Text(
                    'IMPRIMIR ZEBRA (ZPL)',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
