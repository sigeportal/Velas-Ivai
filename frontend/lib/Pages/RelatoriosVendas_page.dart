import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Services/ClienteService.dart';
import 'package:pdv_portal/Services/GrupoSubGrupoService.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:dio/dio.dart';
import 'package:pdv_portal/Services/RelatoriosVendasService.dart';
import 'package:pdv_portal/Services/DatasetService.dart';
import 'package:pdv_portal/Utils/dio_client.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class RelatoriosVendasPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const RelatoriosVendasPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<RelatoriosVendasPage> createState() => _RelatoriosVendasPageState();
}

class _RelatoriosVendasPageState extends State<RelatoriosVendasPage> {
  final NumberFormat _money =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final DateFormat _date = DateFormat('dd/MM/yyyy');

  DateTime _dataInicio = DateTime.now().subtract(const Duration(days: 30));
  DateTime _dataFim = DateTime.now();
  bool _carregando = false;
  int _relatorioIndex = 0; // 0 a 8

  // Dados carregados
  Map<String, dynamic> _dadosAtuais = {};

  // Filtros Contextuais
  int? _grupoSelecionado;
  int? _produtoSelecionado;
  String _produtoNomeSelecionado = '';
  int? _clienteSelecionado;
  String _clienteNomeSelecionado = '';
  int? _vendedorSelecionado;

  // Listas de apoio para seletores
  List<Map<String, dynamic>> _grupos = [];
  List<Map<String, dynamic>> _vendedores = [];

  final List<Map<String, dynamic>> _tiposRelatorio = [
    {
      'id': 0,
      'titulo': '1. Vendas & Formas de Pagamento',
      'subtitulo': 'Vendas diárias e totais por pagamento',
      'icone': Icons.calendar_today_rounded,
    },
    {
      'id': 6,
      'titulo': '2. Vendas por Vendedor',
      'subtitulo': 'Vendas realizadas por vendedor',
      'icone': Icons.badge_rounded,
    },
    {
      'id': 7,
      'titulo': '3. Comissões Detalhadas',
      'subtitulo': 'Apuração de comissões líquidas',
      'icone': Icons.monetization_on_rounded,
    },
    {
      'id': 4,
      'titulo': '4. Extrato por Produto',
      'subtitulo': 'Extrato de vendas de um produto',
      'icone': Icons.inventory_2_rounded,
    },
  ];

  @override
  void initState() {
    super.initState();
    _carregarAuxiliares();
    _carregarRelatorio();
  }

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  Future<void> _carregarAuxiliares() async {
    try {
      final grps = await GrupoSubGrupoService().fetchGrupos();
      if (mounted) setState(() => _grupos = grps);
    } catch (_) {}

    List<Map<String, dynamic>> vends = [];
    try {
      final dio = await DioClient.createDio();
      Response? res;
      try {
        res = await dio.get('/v1/funcionarios');
      } catch (_) {
        try {
          res = await dio.get('/v1/vendedores');
        } catch (_) {}
      }

      if (res != null) {
        final d = res.data;
        if (d is List) {
          vends = d.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        } else if (d is Map<String, dynamic> && d['data'] is List) {
          vends = (d['data'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      }
    } catch (_) {}

    if (vends.isEmpty) {
      try {
        final sqlVendedores = await DatasetService.query(
            "SELECT FUN_CODIGO AS codigo, FUN_NOME AS nome FROM FUNCIONARIOS WHERE (FUN_ESTADO IS NULL OR UPPER(TRIM(FUN_ESTADO)) NOT IN ('INATIVO', 'INATIVOS', 'DEMITIDO')) ORDER BY FUN_NOME");
        if (sqlVendedores.isNotEmpty) {
          vends = sqlVendedores;
        } else {
          final sqlTodos = await DatasetService.query(
              'SELECT FUN_CODIGO AS codigo, FUN_NOME AS nome FROM FUNCIONARIOS ORDER BY FUN_NOME');
          if (sqlTodos.isNotEmpty) vends = sqlTodos;
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() => _vendedores = vends);
    }
  }

  Future<void> _carregarRelatorio() async {
    setState(() => _carregando = true);
    try {
      Map<String, dynamic> res = {};
      final tipoId = _tiposRelatorio[_relatorioIndex]['id'] as int;
      switch (tipoId) {
        case 0:
          res = await RelatoriosVendasService.carregarVendasDiario(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
          );
          break;
        case 1:
          res = await RelatoriosVendasService.carregarVendasAnalitico(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
            cliente: _clienteSelecionado,
            grupo: _grupoSelecionado,
            vendedor: _vendedorSelecionado,
          );
          break;
        case 2:
          res = await RelatoriosVendasService.carregarVendasPorGrupo(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
          );
          break;
        case 3:
          res = await RelatoriosVendasService.carregarVendasPorGrupoEspecifico(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
            grupo: _grupoSelecionado ?? 0,
          );
          break;
        case 4:
          res = await RelatoriosVendasService.carregarVendasPorProduto(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
            produto: _produtoSelecionado ?? 0,
          );
          break;
        case 5:
          res = await RelatoriosVendasService.carregarVendasPorCliente(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
            cliente: _clienteSelecionado ?? 0,
          );
          break;
        case 6:
          res = await RelatoriosVendasService.carregarVendasPorVendedor(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
            vendedor: _vendedorSelecionado,
          );
          break;
        case 7:
          res = await RelatoriosVendasService.carregarComissaoVendedor(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
            vendedor: _vendedorSelecionado,
          );
          break;
        case 8:
          res = await RelatoriosVendasService.carregarMediaTickets(
            dataInicio: _dataInicio,
            dataFim: _dataFim,
          );
          break;
      }

      if (mounted) {
        setState(() => _dadosAtuais = res);
      }
    } catch (e) {
      _mostrarErro(e.toString());
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _mostrarErro(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.red.shade800,
        behavior: SnackBarBehavior.floating,
        content: Text(msg.replaceFirst('Exception: ', ''),
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }

  void _definirPeriodoRapido(int dias) {
    setState(() {
      if (dias == 0) {
        // Hoje
        _dataInicio = DateTime.now();
        _dataFim = DateTime.now();
      } else if (dias == 1) {
        // Ontem
        final ontem = DateTime.now().subtract(const Duration(days: 1));
        _dataInicio = ontem;
        _dataFim = ontem;
      } else if (dias == 99) {
        // Mês Atual
        final now = DateTime.now();
        _dataInicio = DateTime(now.year, now.month, 1);
        _dataFim = now;
      } else {
        _dataInicio = DateTime.now().subtract(Duration(days: dias));
        _dataFim = DateTime.now();
      }
    });
    _carregarRelatorio();
  }

  Future<void> _selecionarData({required bool inicio}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: inicio ? _dataInicio : _dataFim,
      firstDate: DateTime(2010),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: _getPrimaryColor(),
              onPrimary: Colors.white,
              onSurface: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (inicio) {
          _dataInicio = picked;
        } else {
          _dataFim = picked;
        }
      });
      _carregarRelatorio();
    }
  }

  // DIÁLOGO DE SELEÇÃO DE CLIENTE
  Future<void> _abrirBuscaCliente() async {
    final TextEditingController txtBusca = TextEditingController();
    List<dynamic> clientesEncontrados = [];
    bool buscando = false;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.person_search, color: Colors.blueAccent),
                  SizedBox(width: 8),
                  Text('Buscar Cliente',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: 500,
                height: 400,
                child: Column(
                  children: [
                    TextField(
                      controller: txtBusca,
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: 'Digite o nome do cliente ou CPF/CNPJ...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.send),
                          onPressed: () async {
                            setModalState(() => buscando = true);
                            try {
                              final lista = await ClienteService.obterClientes(
                                  busca: txtBusca.text.trim());
                              setModalState(() {
                                clientesEncontrados = lista;
                                buscando = false;
                              });
                            } catch (_) {
                              setModalState(() => buscando = false);
                            }
                          },
                        ),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onSubmitted: (v) async {
                        setModalState(() => buscando = true);
                        try {
                          final lista =
                              await ClienteService.obterClientes(busca: v.trim());
                          setModalState(() {
                            clientesEncontrados = lista;
                            buscando = false;
                          });
                        } catch (_) {
                          setModalState(() => buscando = false);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    if (buscando)
                      const LinearProgressIndicator()
                    else
                      Expanded(
                        child: clientesEncontrados.isEmpty
                            ? const Center(
                                child: Text('Nenhum cliente encontrado.',
                                    style: TextStyle(color: Colors.grey)))
                            : ListView.separated(
                                itemCount: clientesEncontrados.length,
                                separatorBuilder: (_, __) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, i) {
                                  final cli = clientesEncontrados[i];
                                  final id = cli.codigo ?? cli.id ?? 0;
                                  final nome = cli.nome ?? cli.razao ?? '';
                                  return ListTile(
                                    title: Text(nome,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    subtitle: Text('Código: $id'),
                                    onTap: () {
                                      setState(() {
                                        _clienteSelecionado = id;
                                        _clienteNomeSelecionado = nome;
                                      });
                                      Navigator.pop(ctx);
                                      _carregarRelatorio();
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
                  onPressed: () {
                    setState(() {
                      _clienteSelecionado = null;
                      _clienteNomeSelecionado = '';
                    });
                    Navigator.pop(ctx);
                    _carregarRelatorio();
                  },
                  child: const Text('Limpar Filtro',
                      style: TextStyle(color: Colors.red)),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Fechar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // DIÁLOGO DE SELEÇÃO DE PRODUTO
  Future<void> _abrirBuscaProduto() async {
    final TextEditingController txtBusca = TextEditingController();
    List<Produtos> produtosEncontrados = [];
    bool buscando = false;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.search, color: Colors.blueAccent),
                  SizedBox(width: 8),
                  Text('Buscar Produto',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: 500,
                height: 400,
                child: Column(
                  children: [
                    TextField(
                      controller: txtBusca,
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: 'Digite o nome, código ou referência...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.send),
                          onPressed: () async {
                            setModalState(() => buscando = true);
                            try {
                              final lista = await ProdutosService()
                                  .fetchProdutos(busca: txtBusca.text.trim(), limit: 30);
                              setModalState(() {
                                produtosEncontrados = lista;
                                buscando = false;
                              });
                            } catch (_) {
                              setModalState(() => buscando = false);
                            }
                          },
                        ),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onSubmitted: (v) async {
                        setModalState(() => buscando = true);
                        try {
                          final lista = await ProdutosService()
                              .fetchProdutos(busca: v.trim(), limit: 30);
                          setModalState(() {
                            produtosEncontrados = lista;
                            buscando = false;
                          });
                        } catch (_) {
                          setModalState(() => buscando = false);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    if (buscando)
                      const LinearProgressIndicator()
                    else
                      Expanded(
                        child: produtosEncontrados.isEmpty
                            ? const Center(
                                child: Text('Nenhum produto encontrado.',
                                    style: TextStyle(color: Colors.grey)))
                            : ListView.separated(
                                itemCount: produtosEncontrados.length,
                                separatorBuilder: (_, __) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, i) {
                                  final prod = produtosEncontrados[i];
                                  return ListTile(
                                    title: Text(prod.nome,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold)),
                                    subtitle: Text(
                                        'Código: ${prod.codigo}  •  Preço: ${_money.format(prod.valor)}'),
                                    onTap: () {
                                      setState(() {
                                        _produtoSelecionado = prod.codigo;
                                        _produtoNomeSelecionado = prod.nome;
                                      });
                                      Navigator.pop(ctx);
                                      _carregarRelatorio();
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
                  onPressed: () {
                    setState(() {
                      _produtoSelecionado = null;
                      _produtoNomeSelecionado = '';
                    });
                    Navigator.pop(ctx);
                    _carregarRelatorio();
                  },
                  child: const Text('Limpar Filtro',
                      style: TextStyle(color: Colors.red)),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Fechar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // IMPRESSÃO / EXPORTAÇÃO EM PDF DO RELATÓRIO
  Future<void> _imprimirRelatorio() async {
    final pdf = pw.Document();
    final tituloRelatorio = _tiposRelatorio[_relatorioIndex]['titulo'] as String;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context ctx) {
          return [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('PDV NOVO — SISTEMA DE GESTÃO',
                    style: pw.TextStyle(
                        fontSize: 14, fontWeight: pw.FontWeight.bold)),
                pw.Text(
                    'Emissão: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
                    style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
            pw.Divider(thickness: 1),
            pw.SizedBox(height: 8),
            pw.Text(tituloRelatorio.toUpperCase(),
                style:
                    pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            pw.Text(
                'Período: ${_date.format(_dataInicio)} a ${_date.format(_dataFim)}',
                style: const pw.TextStyle(fontSize: 11)),
            pw.SizedBox(height: 16),
            pw.Text(
                'Relatório processado com sucesso com ${_dadosAtuais.length} blocos de dados.',
                style: const pw.TextStyle(fontSize: 10)),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Relatorio_${_tiposRelatorio[_relatorioIndex]['titulo']}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 800;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Column(
          children: [
            // CABEÇALHO SUPERIOR RESPONSIVO
            _buildCustomHeader(primaryColor, isMobile: isMobile),

            // SELETOR HORIZONTAL EXCLUSIVO PARA MOBILE
            if (isMobile) ...[
              _buildMobileReportSelector(primaryColor),
              const SizedBox(height: 6),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildFilterBar(primaryColor),
                      const SizedBox(height: 10),
                      Expanded(
                        child: _carregando
                            ? Center(
                                child: CircularProgressIndicator(
                                    color: primaryColor))
                            : _buildRelatorioContent(primaryColor),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              // CONTEÚDO PRINCIPAL DESKTOP (SPLIT: MENU LATERAL + PAINEL)
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSidebarMenu(primaryColor),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(0, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildFilterBar(primaryColor),
                            const SizedBox(height: 12),
                            Expanded(
                              child: _carregando
                                  ? Center(
                                      child: CircularProgressIndicator(
                                          color: primaryColor))
                                  : _buildRelatorioContent(primaryColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // CABEÇALHO SUPERIOR PADRONIZADO E RESPONSIVO
  Widget _buildCustomHeader(Color primaryColor, {bool isMobile = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 12 : 16, vertical: isMobile ? 8 : 12),
      margin: EdgeInsets.fromLTRB(
          isMobile ? 12 : 16, isMobile ? 10 : 16, isMobile ? 12 : 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: isMobile
          ? Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.menu, color: Colors.black87, size: 24),
                  tooltip: 'Menu Principal',
                  onPressed: () {
                    if (widget.onOpenDrawer != null) {
                      widget.onOpenDrawer!();
                    } else {
                      Scaffold.maybeOf(context)?.openDrawer();
                    }
                  },
                ),
                const SizedBox(width: 4),
                Icon(Icons.assessment_rounded, color: primaryColor, size: 24),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Relatórios',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.print_outlined, size: 22),
                  tooltip: 'Imprimir / PDF',
                  onPressed: _imprimirRelatorio,
                ),
                IconButton(
                  icon: Icon(Icons.refresh, size: 22, color: primaryColor),
                  tooltip: 'Atualizar',
                  onPressed: _carregarRelatorio,
                ),
              ],
            )
          : Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.menu, color: Colors.black87, size: 26),
                  tooltip: 'Menu Principal',
                  onPressed: () {
                    if (widget.onOpenDrawer != null) {
                      widget.onOpenDrawer!();
                    } else {
                      Scaffold.maybeOf(context)?.openDrawer();
                    }
                  },
                ),
                const SizedBox(width: 10),
                Icon(Icons.assessment_rounded, color: primaryColor, size: 28),
                const SizedBox(width: 10),
                const Text(
                  'Central de Relatórios de Vendas',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _imprimirRelatorio,
                  icon: const Icon(Icons.print_outlined, size: 18),
                  label: const Text('Imprimir / PDF',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _carregarRelatorio,
                  icon: const Icon(Icons.refresh, size: 18, color: Colors.white),
                  label: const Text('Atualizar',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
    );
  }

  // SELETOR HORIZONTAL EM CHIPS PARA MOBILE
  Widget _buildMobileReportSelector(Color primaryColor) {
    return Container(
      height: 48,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _tiposRelatorio.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = _tiposRelatorio[index];
          final selecionado = _relatorioIndex == index;
          return ChoiceChip(
            avatar: Icon(
              item['icone'] as IconData,
              size: 16,
              color: selecionado ? Colors.white : primaryColor,
            ),
            label: Text(
              item['titulo'] as String,
              style: TextStyle(
                fontWeight: selecionado ? FontWeight.bold : FontWeight.w600,
                fontSize: 12,
                color: selecionado ? Colors.white : Colors.black87,
              ),
            ),
            selected: selecionado,
            selectedColor: primaryColor,
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: selecionado ? primaryColor : Colors.grey.shade300,
              ),
            ),
            onSelected: (_) {
              setState(() {
                _relatorioIndex = index;
              });
              _carregarRelatorio();
            },
          );
        },
      ),
    );
  }

  // MENU LATERAL COM OS 9 RELATÓRIOS
  Widget _buildSidebarMenu(Color primaryColor) {
    return Container(
      width: 280,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.08),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Icon(Icons.tune, color: primaryColor, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'Menu de Vendas',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.black87),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: _tiposRelatorio.length,
              itemBuilder: (context, index) {
                final item = _tiposRelatorio[index];
                final selecionado = _relatorioIndex == index;

                return Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      setState(() {
                        _relatorioIndex = index;
                      });
                      _carregarRelatorio();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: selecionado
                            ? primaryColor.withOpacity(0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        border: selecionado
                            ? Border.all(color: primaryColor.withOpacity(0.3))
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            item['icone'] as IconData,
                            size: 20,
                            color: selecionado
                                ? primaryColor
                                : Colors.grey.shade600,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item['titulo'] as String,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: selecionado
                                        ? FontWeight.bold
                                        : FontWeight.w600,
                                    color: selecionado
                                        ? primaryColor
                                        : Colors.black87,
                                  ),
                                ),
                                Text(
                                  item['subtitulo'] as String,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          if (selecionado)
                            Icon(Icons.chevron_right,
                                size: 18, color: primaryColor),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // BARRA DE FILTROS SUPERIOR
  Widget _buildFilterBar(Color primaryColor) {
    final tipoId = _tiposRelatorio[_relatorioIndex]['id'] as int;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ATALHOS RÁPIDOS DE DATA
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Período:',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Colors.black87)),
              _buildFilterChip('Hoje', () => _definirPeriodoRapido(0)),
              _buildFilterChip('Ontem', () => _definirPeriodoRapido(1)),
              _buildFilterChip('7 Dias', () => _definirPeriodoRapido(7)),
              _buildFilterChip('30 Dias', () => _definirPeriodoRapido(30)),
              _buildFilterChip('Mês Atual', () => _definirPeriodoRapido(99)),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => _selecionarData(inicio: true),
                icon: const Icon(Icons.calendar_today, size: 14),
                label: Text(_date.format(_dataInicio),
                    style: const TextStyle(fontSize: 12)),
              ),
              const Text('até', style: TextStyle(color: Colors.grey)),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => _selecionarData(inicio: false),
                icon: const Icon(Icons.calendar_today, size: 14),
                label: Text(_date.format(_dataFim),
                    style: const TextStyle(fontSize: 12)),
              ),
            ],
          ),

          // FILTROS CONTEXTUAIS ADICIONAIS CONFORME O RELATÓRIO
          if (tipoId == 4 || // Por Produto
              tipoId == 6 || // Por Vendedor
              tipoId == 7) // Comissão
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Seletor de Produto
                  if (tipoId == 4)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: _abrirBuscaProduto,
                      icon: const Icon(Icons.inventory_2, size: 16),
                      label: Text(
                        _produtoSelecionado != null
                            ? 'Produto: $_produtoNomeSelecionado'
                            : 'Selecionar Produto...',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),

                  // Seletor de Vendedor
                  if (tipoId == 6 || tipoId == 7)
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<int?>(
                        value: _vendedorSelecionado,
                        decoration: InputDecoration(
                          labelText: 'Vendedor',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 10),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        items: [
                          const DropdownMenuItem(
                              value: null, child: Text('Todos os Vendedores')),
                          ...() {
                            final Map<int, String> uniqueVends = {};
                            for (final v in _vendedores) {
                              final rawId = v['codigo'] ?? v['FUN_CODIGO'] ?? v['id'];
                              final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
                              final nome = (v['nome'] ?? v['FUN_NOME'] ?? '').toString();
                              if (id != null && id > 0 && nome.isNotEmpty) {
                                uniqueVends[id] = nome;
                              }
                            }
                            return uniqueVends.entries.map((e) => DropdownMenuItem<int?>(
                              value: e.key,
                              child: Text(e.value),
                            ));
                          }(),
                        ],
                        onChanged: (v) {
                          setState(() => _vendedorSelecionado = v);
                          _carregarRelatorio();
                        },
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, VoidCallback onTap) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      onPressed: onTap,
      backgroundColor: Colors.grey.shade100,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    );
  }

  // RENDERIZAÇÃO DO RELATÓRIO ATIVO
  Widget _buildRelatorioContent(Color primaryColor) {
    final totais = _dadosAtuais['totais'] as Map<String, dynamic>? ?? {};

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // CARDS DE KPI / TOTAIS NO TOPO DO RELATÓRIO
          _buildKpisHeader(totais, primaryColor),

          const Divider(height: 1),

          // TABELA / DETALHAMENTO
          Expanded(
            child: _buildTabelaPorTipo(primaryColor),
          ),
        ],
      ),
    );
  }

  // KPIS HEADER
  Widget _buildKpisHeader(Map<String, dynamic> totais, Color primaryColor) {
    final totalGeral =
        (totais['total_geral'] ?? totais['total_faturamento'] ?? 0.0)
            .toDouble();
    final totalLucro = (totais['total_lucro'] ?? 0.0).toDouble();
    final totalVista = (totais['total_vista'] ?? 0.0).toDouble();
    final totalPrazo = (totais['total_prazo'] ?? 0.0).toDouble();
    final totalComissao = (totais['total_comissao'] ?? 0.0).toDouble();
    final qtdVendas =
        (totais['quantidade_vendas'] ?? totais['total_tickets'] ?? 0);
    final ticketMedio = (totais['ticket_medio_geral'] ?? 0.0).toDouble();

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 700;
    final cardWidth = isMobile ? ((screenWidth - 60) / 2).clamp(135.0, 200.0) : 170.0;

    final cards = [
      _buildKpiCard('Faturamento Total', _money.format(totalGeral),
          Colors.blue.shade700, Icons.monetization_on, isMobile ? 180.0 : 170.0),
      if (totalLucro > 0)
        _buildKpiCard('Lucro Total', _money.format(totalLucro),
            const Color(0xFF059669), Icons.trending_up, isMobile ? 160.0 : 170.0),
      if (totalVista > 0)
        _buildKpiCard('Total à Vista', _money.format(totalVista),
            Colors.teal.shade700, Icons.payments, isMobile ? 160.0 : 170.0),
      if (totalPrazo > 0)
        _buildKpiCard('Total a Prazo', _money.format(totalPrazo),
            Colors.indigo.shade700, Icons.schedule, isMobile ? 160.0 : 170.0),
      if (totalComissao > 0)
        _buildKpiCard('Total Comissões', _money.format(totalComissao),
            Colors.purple.shade700, Icons.percent, isMobile ? 160.0 : 170.0),
      if (qtdVendas > 0)
        _buildKpiCard('Qtd Vendas / Cupons', qtdVendas.toString(),
            Colors.orange.shade800, Icons.shopping_bag, isMobile ? 150.0 : 170.0),
      if (ticketMedio > 0)
        _buildKpiCard('Ticket Médio', _money.format(ticketMedio),
            Colors.cyan.shade800, Icons.pie_chart, isMobile ? 160.0 : 170.0),
    ];

    if (isMobile) {
      return Container(
        height: 75,
        margin: const EdgeInsets.symmetric(vertical: 8),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: cards.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, index) => cards[index],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: cards,
      ),
    );
  }

  Widget _buildKpiCard(
      String label, String value, Color color, IconData icon, [double width = 170.0]) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: color)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // TABELAS CONFORME O RELATÓRIO SELECIONADO
  Widget _buildTabelaPorTipo(Color primaryColor) {
    final tipoId = _tiposRelatorio[_relatorioIndex]['id'] as int;
    switch (tipoId) {
      case 0:
        return _buildTabelaDiario();
      case 1:
        return _buildTabelaAnalitico();
      case 2:
        return _buildTabelaPorGrupo();
      case 3:
        return _buildTabelaGrupoEspecifico();
      case 4:
        return _buildTabelaPorProduto();
      case 5:
        return _buildTabelaPorCliente();
      case 6:
        return _buildTabelaPorVendedor();
      case 7:
        return _buildTabelaComissao();
      case 8:
        return _buildTabelaMediaTickets();
      default:
        return const Center(child: Text('Selecione um relatório'));
    }
  }

  // 1. DIÁRIO
  Widget _buildTabelaDiario() {
    final dias = (_dadosAtuais['dias'] as List?) ?? [];
    if (dias.isEmpty) return _buildVazio();

    final isMobile = MediaQuery.of(context).size.width < 700;
    if (isMobile) {
      return ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: dias.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final d = dias[i];
          final data = d['data_formatada'] ?? d['data'] ?? '';
          final qtd = d['quantidade_vendas'] ?? 0;
          final total = (d['total_valor'] ?? 0.0).toDouble();
          final maior = (d['maior_venda'] ?? 0.0).toDouble();
          final lucro = (d['total_lucro'] ?? 0.0).toDouble();

          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.calendar_today_rounded, size: 16, color: Colors.blue.shade700),
                        const SizedBox(width: 6),
                        Text(
                          data,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$qtd ${qtd == 1 ? "venda" : "vendas"}',
                        style: TextStyle(
                          color: Colors.blue.shade800,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total Faturado', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                        Text(
                          _money.format(total),
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.green.shade800),
                        ),
                      ],
                    ),
                    if (lucro > 0)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Lucro Estimado', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                          Text(
                            _money.format(lucro),
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.blueGrey.shade700),
                          ),
                        ],
                      ),
                  ],
                ),
                if (maior > 0) ...[
                  const SizedBox(height: 4),
                  Text('Maior Venda: ${_money.format(maior)}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                ],
              ],
            ),
          );
        },
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
          columns: const [
            DataColumn(
                label: Text('DATA',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('QTD VENDAS',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('TOTAL FATURADO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('MAIOR VENDA',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('LUCRO ESTIMADO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
          ],
          rows: dias.map((d) {
            final data = d['data_formatada'] ?? d['data'] ?? '';
            final qtd = d['quantidade_vendas'] ?? 0;
            final total = (d['total_valor'] ?? 0.0).toDouble();
            final maior = (d['maior_venda'] ?? 0.0).toDouble();
            final lucro = (d['total_lucro'] ?? 0.0).toDouble();

            return DataRow(cells: [
              DataCell(Text(data,
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text('$qtd')),
              DataCell(Text(_money.format(total),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.blue))),
              DataCell(Text(_money.format(maior))),
              DataCell(Text(_money.format(lucro),
                  style: TextStyle(color: Colors.green.shade800))),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  // 2. ANALÍTICO
  Widget _buildTabelaAnalitico() {
    final vendas = (_dadosAtuais['vendas'] as List?) ?? [];
    if (vendas.isEmpty) return _buildVazio();

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: vendas.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final v = vendas[i];
        final itens = (v['itens'] as List?) ?? [];
        final cod = v['codigo'] ?? 0;
        final total = (v['total'] ?? 0.0).toDouble();
        final vendedor = v['vendedor'] ?? '';
        final cliente = v['cliente_nome'] ?? 'CONSUMIDOR';
        final data = v['data'] ?? '';
        final hora = v['hora'] ?? '';

        return Card(
          elevation: 0.5,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: Colors.grey.shade200)),
          child: ExpansionTile(
            title: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(6)),
                  child: Text('Venda #$cod',
                      style: TextStyle(
                          color: Colors.blue.shade800,
                          fontWeight: FontWeight.bold,
                          fontSize: 12)),
                ),
                const SizedBox(width: 12),
                Text('$data $hora',
                    style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600)),
                const SizedBox(width: 16),
                Expanded(
                  child: Text('Cliente: $cliente',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis),
                ),
                Text(_money.format(total),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.black87)),
              ],
            ),
            subtitle: Text('Vendedor: $vendedor  •  ${itens.length} itens',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            children: [
              Container(
                color: Colors.grey.shade50,
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: itens.map((it) {
                    final pCod = it['codigo'] ?? 0;
                    final pDesc = it['descricao'] ?? '';
                    final pRef = it['referencia'] ?? '';
                    final pTam = it['tamanho'] ?? '';
                    final pQtd = (it['quantidade'] ?? 0.0).toDouble();
                    final pUnit = (it['valor_unitario'] ?? 0.0).toDouble();
                    final pTot = (it['total'] ?? 0.0).toDouble();

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Text('[$pCod]',
                              style: TextStyle(
                                  color: Colors.grey.shade600, fontSize: 12)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                                '$pDesc ${pRef.isNotEmpty ? "Ref: $pRef" : ""} ${pTam.isNotEmpty ? "(Tam: $pTam)" : ""}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 12)),
                          ),
                          Text('${pQtd.toStringAsFixed(0)} un x ${_money.format(pUnit)} = ',
                              style: TextStyle(
                                  color: Colors.grey.shade700, fontSize: 12)),
                          Text(_money.format(pTot),
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // 3. POR GRUPO
  Widget _buildTabelaPorGrupo() {
    final grupos = (_dadosAtuais['grupos'] as List?) ?? [];
    if (grupos.isEmpty) return _buildVazio();

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
          columns: const [
            DataColumn(
                label: Text('CÓDIGO',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('GRUPO / CATEGORIA',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('QTD VENDIDA',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('TOTAL FATURADO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('LUCRO ESTIMADO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
          ],
          rows: grupos.map((g) {
            final cod = g['codigo'] ?? 0;
            final nome = g['nome'] ?? '';
            final qtd = (g['quantidade'] ?? 0.0).toDouble();
            final total = (g['total_valor'] ?? 0.0).toDouble();
            final lucro = (g['total_lucro'] ?? 0.0).toDouble();

            return DataRow(cells: [
              DataCell(Text('$cod')),
              DataCell(Text(nome,
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(qtd.toStringAsFixed(0))),
              DataCell(Text(_money.format(total),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.blue))),
              DataCell(Text(_money.format(lucro),
                  style: TextStyle(color: Colors.green.shade800))),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  // 4. GRUPO ESPECÍFICO (GRUPO E)
  Widget _buildTabelaGrupoEspecifico() {
    final prods = (_dadosAtuais['produtos'] as List?) ?? [];
    if (prods.isEmpty) return _buildVazio();

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
          columns: const [
            DataColumn(
                label: Text('CÓDIGO',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('PRODUTO',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('TAMANHO',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('QUANTIDADE',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('TOTAL (R\$)',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('LUCRO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
          ],
          rows: prods.map((p) {
            final cod = p['codigo'] ?? 0;
            final nome = p['nome'] ?? p['descricao'] ?? '';
            final tam = p['tamanho'] ?? '-';
            final qtd = (p['quantidade'] ?? 0.0).toDouble();
            final total = (p['total_valor'] ?? 0.0).toDouble();
            final lucro = (p['total_lucro'] ?? 0.0).toDouble();

            return DataRow(cells: [
              DataCell(Text('$cod')),
              DataCell(Text(nome,
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(tam)),
              DataCell(Text(qtd.toStringAsFixed(0))),
              DataCell(Text(_money.format(total),
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(_money.format(lucro),
                  style: TextStyle(color: Colors.green.shade800))),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  // 5. POR PRODUTO
  Widget _buildTabelaPorProduto() {
    final vendas = (_dadosAtuais['vendas'] as List?) ?? [];
    if (vendas.isEmpty) return _buildVazio();

    final isMobile = MediaQuery.of(context).size.width < 700;
    if (isMobile) {
      return ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: vendas.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final v = vendas[i];
          final cod = v['venda_codigo'] ?? 0;
          final data = '${v['data'] ?? ""} ${v['hora'] ?? ""}';
          final prod = v['produto_nome'] ?? '';
          final cli = v['cliente'] ?? 'CONSUMIDOR';
          final tam = v['tamanho'] ?? '-';
          final qtd = (v['quantidade'] ?? 0.0).toDouble();
          final unit = (v['valor_unitario'] ?? 0.0).toDouble();
          final total = (v['total'] ?? 0.0).toDouble();

          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text('Venda #$cod', style: TextStyle(color: Colors.blue.shade800, fontWeight: FontWeight.bold, fontSize: 11)),
                    ),
                    Text(data, style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  prod + (tam != '-' ? ' (Tam: $tam)' : ''),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                Text('Cliente: $cli', style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                const Divider(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${qtd.toStringAsFixed(0)} un x ${_money.format(unit)}',
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                    ),
                    Text(
                      _money.format(total),
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.blue.shade800),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
          columns: const [
            DataColumn(
                label: Text('VENDA',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('DATA / HORA',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('PRODUTO',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('CLIENTE',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('TAMANHO',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('QUANTIDADE',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('UNITÁRIO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('TOTAL',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
          ],
          rows: vendas.map((v) {
            final cod = v['venda_codigo'] ?? 0;
            final data = '${v['data'] ?? ""} ${v['hora'] ?? ""}';
            final prod = v['produto_nome'] ?? '';
            final cli = v['cliente'] ?? 'CONSUMIDOR';
            final tam = v['tamanho'] ?? '-';
            final qtd = (v['quantidade'] ?? 0.0).toDouble();
            final unit = (v['valor_unitario'] ?? 0.0).toDouble();
            final total = (v['total'] ?? 0.0).toDouble();

            return DataRow(cells: [
              DataCell(Text('#$cod',
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(data)),
              DataCell(Text(prod,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
              DataCell(Text(cli)),
              DataCell(Text(tam)),
              DataCell(Text(qtd.toStringAsFixed(0))),
              DataCell(Text(_money.format(unit))),
              DataCell(Text(_money.format(total),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.blue))),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  // 6. POR CLIENTE
  Widget _buildTabelaPorCliente() {
    final vendas = (_dadosAtuais['vendas'] as List?) ?? [];
    if (vendas.isEmpty) return _buildVazio();

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
          columns: const [
            DataColumn(
                label: Text('DATA',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('VENDA',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('PRODUTO',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('TAMANHO',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('QTD', style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('TOTAL',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
          ],
          rows: vendas.map((v) {
            final data = v['data'] ?? '';
            final cod = v['venda_codigo'] ?? 0;
            final prod = v['produto_nome'] ?? '';
            final tam = v['tamanho'] ?? '-';
            final qtd = (v['quantidade'] ?? 0.0).toDouble();
            final total = (v['total_valor'] ?? 0.0).toDouble();

            return DataRow(cells: [
              DataCell(Text(data)),
              DataCell(Text('#$cod')),
              DataCell(Text(prod,
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(tam)),
              DataCell(Text(qtd.toStringAsFixed(0))),
              DataCell(Text(_money.format(total),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.blue))),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  // 7. POR VENDEDOR
  Widget _buildTabelaPorVendedor() {
    final vendas = (_dadosAtuais['vendas'] as List?) ?? [];
    if (vendas.isEmpty) return _buildVazio();

    final isMobile = MediaQuery.of(context).size.width < 700;
    if (isMobile) {
      return ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: vendas.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final v = vendas[i];
          final cod = v['venda_codigo'] ?? 0;
          final data = v['data'] ?? '';
          final vend = v['vendedor_nome'] ?? '';
          final cli = v['cliente'] ?? 'CONSUMIDOR';
          final valor = (v['valor'] ?? 0.0).toDouble();
          final comissao = (v['valor_comissao'] ?? 0.0).toDouble();

          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.badge_outlined, size: 16, color: Colors.blue.shade700),
                        const SizedBox(width: 6),
                        Text(vend, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                    Text(data, style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Venda #$cod • Cliente: $cli', style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
                const Divider(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _money.format(valor),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87),
                    ),
                    if (comissao > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Comissão: ${_money.format(comissao)}',
                          style: TextStyle(color: Colors.purple.shade800, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
          columns: const [
            DataColumn(
                label: Text('VENDA',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('DATA',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('VENDEDOR',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('CLIENTE',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('VALOR',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('COMISSÃO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
          ],
          rows: vendas.map((v) {
            final cod = v['venda_codigo'] ?? 0;
            final data = v['data'] ?? '';
            final vend = v['vendedor_nome'] ?? '';
            final cli = v['cliente'] ?? 'CONSUMIDOR';
            final valor = (v['valor'] ?? 0.0).toDouble();
            final comissao = (v['valor_comissao'] ?? 0.0).toDouble();

            return DataRow(cells: [
              DataCell(Text('#$cod',
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(data)),
              DataCell(Text(vend,
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(cli)),
              DataCell(Text(_money.format(valor),
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(_money.format(comissao),
                  style: TextStyle(color: Colors.purple.shade700))),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  // 8. COMISSÃO POR VENDEDOR
  Widget _buildTabelaComissao() {
    final comissoes = (_dadosAtuais['comissoes'] as List?) ?? [];
    if (comissoes.isEmpty) return _buildVazio();

    final isMobile = MediaQuery.of(context).size.width < 700;
    if (isMobile) {
      return ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: comissoes.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final c = comissoes[i];
          final vend = c['vendedor_nome'] ?? '';
          final dtPgto = c['data_pagamento'] ?? '';
          final cli = c['cliente'] ?? '';
          final perc = (c['percentual_comissao'] ?? 0.0).toDouble();
          final recebido = (c['valor_recebido'] ?? 0.0).toDouble();
          final comissao = (c['valor_comissao'] ?? 0.0).toDouble();

          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(vend, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    Text(dtPgto, style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                  ],
                ),
                if (cli.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('Cliente: $cli', style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
                ],
                const Divider(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recebido: ${_money.format(recebido)} (${perc.toStringAsFixed(1)}%)',
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.purple.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _money.format(comissao),
                        style: TextStyle(color: Colors.purple.shade800, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
          columns: const [
            DataColumn(
                label: Text('VENDEDOR',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('DT PGTO',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('CLIENTE',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('% COMISSAO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('VLR RECEBIDO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('VLR COMISSÃO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
          ],
          rows: comissoes.map((c) {
            final vend = c['vendedor_nome'] ?? '';
            final dtPgto = c['data_pagamento'] ?? '';
            final cli = c['cliente'] ?? '';
            final perc = (c['percentual_comissao'] ?? 0.0).toDouble();
            final recebido = (c['valor_recebido'] ?? 0.0).toDouble();
            final comissao = (c['valor_comissao'] ?? 0.0).toDouble();

            return DataRow(cells: [
              DataCell(Text(vend,
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(dtPgto)),
              DataCell(Text(cli)),
              DataCell(Text('${perc.toStringAsFixed(1)}%')),
              DataCell(Text(_money.format(recebido))),
              DataCell(Text(_money.format(comissao),
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.purple.shade800))),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  // 9. MÉDIA POR TICKETS
  Widget _buildTabelaMediaTickets() {
    final diario = (_dadosAtuais['diario'] as List?) ?? [];
    if (diario.isEmpty) return _buildVazio();

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
          columns: const [
            DataColumn(
                label: Text('DATA',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(
                label: Text('QUANTIDADE DE TICKETS',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('TOTAL FATURADO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
            DataColumn(
                label: Text('TICKET MÉDIO',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                numeric: true),
          ],
          rows: diario.map((d) {
            final data = d['data_formatada'] ?? d['data'] ?? '';
            final qtd = d['quantidade_tickets'] ?? 0;
            final total = (d['total_valor'] ?? 0.0).toDouble();
            final ticketMedio = (d['ticket_medio'] ?? 0.0).toDouble();

            return DataRow(cells: [
              DataCell(Text(data,
                  style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text('$qtd tickets')),
              DataCell(Text(_money.format(total),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.blue))),
              DataCell(Text(_money.format(ticketMedio),
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade800))),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildVazio() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            'Nenhum registro encontrado para os filtros selecionados.',
            style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
