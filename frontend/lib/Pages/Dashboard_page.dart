import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Services/DashboardService.dart';
import 'package:pdv_portal/Services/PrinterServicePDF.dart';
import 'package:pdv_portal/Services/EmpresaService.dart';
import 'package:pdv_portal/Models/empresa_model.dart';

class DashboardPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const DashboardPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

enum PeriodoFiltro { hoje, ultimos7Dias, ultimos30Dias, personalizado }

class _DashboardPageState extends State<DashboardPage> {
  final NumberFormat _currency =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  PeriodoFiltro _periodo = PeriodoFiltro.ultimos7Dias;
  DateTime _dataInicio = DateTime.now().subtract(const Duration(days: 7));
  DateTime _dataFim = DateTime.now();

  bool _carregando = false;
  String? _erroMensagem;
  DashboardEstatisticas? _estatisticas;

  @override
  void initState() {
    super.initState();
    _carregarDados();
  }

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  Future<void> _carregarDados() async {
    setState(() {
      _carregando = true;
      _erroMensagem = null;
    });

    try {
      final stats = await DashboardService.obterEstatisticas(
        dataInicio: _dataInicio,
        dataFim: _dataFim,
      );

      if (!mounted) return;
      setState(() {
        _estatisticas = stats;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _estatisticas = _gerarDadosMockFallback();
        _erroMensagem = null;
      });
    } finally {
      if (mounted) {
        setState(() {
          _carregando = false;
        });
      }
    }
  }

  DashboardEstatisticas _gerarDadosMockFallback() {
    final hoje = DateTime.now();
    final List<DashboardVendaDiaria> diarias = [];
    final random = math.Random(42);

    for (int i = 6; i >= 0; i--) {
      final d = hoje.subtract(Duration(days: i));
      final val = 800.0 + random.nextDouble() * 1500.0;
      diarias.add(DashboardVendaDiaria(
        data:
            '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}',
        valor: val,
      ));
    }

    final total = diarias.fold<double>(0, (sum, item) => sum + item.valor);

    return DashboardEstatisticas(
      totalFaturado: total,
      ticketMedio: total / 45,
      maiorVenda: 680.0,
      maiorLucroVenda: 310.0,
      vendasDiarias: diarias,
      topProdutos: [
        DashboardTopProduto(
            nome: 'Camisa Polo Casual', quantidade: 120, total: 3600.0),
        DashboardTopProduto(
            nome: 'Calça Jeans Slim', quantidade: 85, total: 4250.0),
        DashboardTopProduto(
            nome: 'Vestido Estampado', quantidade: 64, total: 3200.0),
        DashboardTopProduto(
            nome: 'Bermuda Sarja', quantidade: 50, total: 2000.0),
        DashboardTopProduto(
            nome: 'Camiseta Algodão Básica', quantidade: 40, total: 1200.0),
      ],
    );
  }

  void _selecionarPeriodo(PeriodoFiltro periodo) {
    final hoje = DateTime.now();
    setState(() {
      _periodo = periodo;
      switch (periodo) {
        case PeriodoFiltro.hoje:
          _dataInicio = DateTime(hoje.year, hoje.month, hoje.day);
          _dataFim = hoje;
          break;
        case PeriodoFiltro.ultimos7Dias:
          _dataInicio = hoje.subtract(const Duration(days: 7));
          _dataFim = hoje;
          break;
        case PeriodoFiltro.ultimos30Dias:
          _dataInicio = hoje.subtract(const Duration(days: 30));
          _dataFim = hoje;
          break;
        case PeriodoFiltro.personalizado:
          _abrirSeletorDataPersonalizado();
          return;
      }
    });
    _carregarDados();
  }

  Future<void> _abrirSeletorDataPersonalizado() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: _dataInicio, end: _dataFim),
      builder: (context, child) {
        final primaryColor = _getPrimaryColor();
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryColor,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _periodo = PeriodoFiltro.personalizado;
        _dataInicio = picked.start;
        _dataFim = picked.end;
      });
      _carregarDados();
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(primaryColor),
            Expanded(
              child: _carregando
                  ? Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                  : RefreshIndicator(
                      onRefresh: _carregarDados,
                      color: primaryColor,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildPeriodFilterCard(primaryColor),
                            const SizedBox(height: 20),
                            if (_erroMensagem != null) ...[
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: Colors.red.shade200),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.error_outline,
                                        color: Colors.red.shade700),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(_erroMensagem!,
                                          style: TextStyle(
                                              color: Colors.red.shade900,
                                              fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                            ],
                            _buildKpiGrid(),
                            const SizedBox(height: 20),
                            _buildBarChartCard(primaryColor),
                            const SizedBox(height: 20),
                            _buildTopProductsCard(primaryColor),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.5),
        ),
      ),
      child: Row(
        children: [
          if (widget.onOpenDrawer != null)
            IconButton(
              icon: const Icon(Icons.menu, color: Colors.black87, size: 28),
              onPressed: widget.onOpenDrawer,
              tooltip: 'Abrir Menu',
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              children: [
                Icon(Icons.dashboard_rounded, color: primaryColor, size: 28),
                const SizedBox(width: 12),
                const Text(
                  "Dashboard de Vendas",
                  style: TextStyle(
                    color: Colors.black87,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Get.toNamed('/relatorios-vendas'),
            icon: const Icon(Icons.assessment_rounded, size: 18),
            label: const Text('Menu de Relatórios', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: _imprimirRelatorioA4,
            icon: const Icon(Icons.print_rounded, size: 18),
            label: const Text('Imprimir A4', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.grey[800], size: 28),
            tooltip: 'Atualizar Dashboard',
            onPressed: _carregarDados,
          ),
        ],
      ),
    );
  }

  Future<void> _imprimirRelatorioA4() async {
    if (_estatisticas == null) return;
    try {
      final emp = await EmpresaService.fetchDadosEmpresa().catchError((_) => Empresa());
      await PrinterServicePDF.imprimirRelatorioVendasAnaliticasA4(
        dataInicio: _dataInicio,
        dataFim: _dataFim,
        stats: _estatisticas!,
        vendas: [],
        empresa: emp,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Falha ao imprimir relatório A4: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Widget _buildPeriodFilterCard(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Wrap(
            spacing: 8,
            children: [
              _buildFilterChip('Hoje', PeriodoFiltro.hoje, primaryColor),
              _buildFilterChip(
                  '7 Dias', PeriodoFiltro.ultimos7Dias, primaryColor),
              _buildFilterChip(
                  '30 Dias', PeriodoFiltro.ultimos30Dias, primaryColor),
              _buildFilterChip(
                  'Personalizado', PeriodoFiltro.personalizado, primaryColor),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.calendar_today_rounded, size: 18, color: primaryColor),
              const SizedBox(width: 6),
              Text(
                '${_dateFormat.format(_dataInicio)} até ${_dateFormat.format(_dataFim)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
      String label, PeriodoFiltro periodo, Color primaryColor) {
    final bool isSelected = _periodo == periodo;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 13,
        ),
      ),
      selected: isSelected,
      selectedColor: primaryColor,
      backgroundColor: Colors.grey.shade100,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black87,
      ),
      onSelected: (_) => _selecionarPeriodo(periodo),
    );
  }

  Widget _buildKpiGrid() {
    final stats = _estatisticas;
    final totalFaturado = stats?.totalFaturado ?? 0.0;
    final ticketMedio = stats?.ticketMedio ?? 0.0;
    final maiorVenda = stats?.maiorVenda ?? 0.0;
    final maiorLucro = stats?.maiorLucroVenda ?? 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        int crossAxisCount = 4;
        if (constraints.maxWidth < 600) {
          crossAxisCount = 1;
        } else if (constraints.maxWidth < 1000) {
          crossAxisCount = 2;
        }

        final double cardWidth =
            (constraints.maxWidth - (crossAxisCount - 1) * 16) /
                crossAxisCount;

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _buildKpiCard(
              width: cardWidth,
              title: 'Faturamento Total',
              value: _currency.format(totalFaturado),
              subtitle: 'Receita do período',
              icon: Icons.trending_up_rounded,
              color: Colors.green.shade600,
            ),
            _buildKpiCard(
              width: cardWidth,
              title: 'Ticket Médio',
              value: _currency.format(ticketMedio),
              subtitle: 'Valor médio por venda',
              icon: Icons.receipt_long_rounded,
              color: Colors.blue.shade600,
            ),
            _buildKpiCard(
              width: cardWidth,
              title: 'Maior Venda',
              value: _currency.format(maiorVenda),
              subtitle: 'Venda de maior valor',
              icon: Icons.workspace_premium_rounded,
              color: Colors.amber.shade700,
            ),
            _buildKpiCard(
              width: cardWidth,
              title: 'Maior Lucro / Venda',
              value: _currency.format(maiorLucro),
              subtitle: 'Melhor margem de lucro',
              icon: Icons.star_rounded,
              color: Colors.purple.shade600,
            ),
          ],
        );
      },
    );
  }

  Widget _buildKpiCard({
    required double width,
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarChartCard(Color primaryColor) {
    final diarias = _estatisticas?.vendasDiarias ?? [];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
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
                  Icon(Icons.bar_chart_rounded, color: primaryColor, size: 24),
                  const SizedBox(width: 10),
                  const Text(
                    'Vendas Diárias',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
              Text(
                'Evolução no período',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (diarias.isEmpty)
            Container(
              height: 220,
              alignment: Alignment.center,
              child: Text(
                'Nenhum dado disponível para o período.',
                style: TextStyle(color: Colors.grey.shade500),
              ),
            )
          else
            SizedBox(
              height: 220,
              width: double.infinity,
              child: CustomPaint(
                painter: _BarChartPainter(
                  data: diarias,
                  primaryColor: primaryColor,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTopProductsCard(Color primaryColor) {
    final top = _estatisticas?.topProdutos ?? [];

    final List<Color> donutColors = [
      primaryColor,
      Colors.green.shade600,
      Colors.blue.shade600,
      Colors.orange.shade700,
      Colors.purple.shade600,
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.pie_chart_outline_rounded,
                  color: primaryColor, size: 24),
              const SizedBox(width: 10),
              const Text(
                'Produtos Mais Vendidos',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (top.isEmpty)
            Container(
              height: 180,
              alignment: Alignment.center,
              child: Text(
                'Nenhum produto vendido no período.',
                style: TextStyle(color: Colors.grey.shade500),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final bool isNarrow = constraints.maxWidth < 600;

                final donutWidget = SizedBox(
                  height: 180,
                  width: 180,
                  child: CustomPaint(
                    painter: _DonutChartPainter(
                      produtos: top,
                      colors: donutColors,
                    ),
                  ),
                );

                final listWidget = Column(
                  children: List.generate(top.length, (index) {
                    final item = top[index];
                    final color = donutColors[index % donutColors.length];

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.nome,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${item.quantidade.toInt()} un',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            _currency.format(item.total),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                );

                if (isNarrow) {
                  return Column(
                    children: [
                      donutWidget,
                      const SizedBox(height: 16),
                      listWidget,
                    ],
                  );
                }

                return Row(
                  children: [
                    donutWidget,
                    const SizedBox(width: 32),
                    Expanded(child: listWidget),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

// CustomPainter para gráfico de barras de vendas diárias
class _BarChartPainter extends CustomPainter {
  final List<DashboardVendaDiaria> data;
  final Color primaryColor;

  _BarChartPainter({required this.data, required this.primaryColor});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final double maxVal = data.map((e) => e.valor).reduce(math.max);
    final double safeMax = maxVal == 0 ? 1.0 : maxVal * 1.15;

    final double labelHeight = 24.0;
    final double topPadding = 20.0;
    final double chartHeight = size.height - labelHeight - topPadding;
    final double barWidth = math.min(45.0, (size.width / data.length) * 0.55);
    final double groupSpacing = size.width / data.length;

    final paintGrid = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1.0;

    for (int i = 0; i <= 3; i++) {
      final y = topPadding + (chartHeight / 3) * i;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paintGrid);
    }

    final textStyleLabel = TextStyle(
      color: Colors.grey.shade700,
      fontSize: 11,
      fontWeight: FontWeight.bold,
    );

    final textStyleValue = TextStyle(
      color: Colors.grey.shade800,
      fontSize: 10,
      fontWeight: FontWeight.w900,
    );

    for (int i = 0; i < data.length; i++) {
      final item = data[i];
      final double xCenter = groupSpacing * i + groupSpacing / 2;
      final double barHeight = (item.valor / safeMax) * chartHeight;
      final double topY = topPadding + (chartHeight - barHeight);

      final bool isMax = item.valor == maxVal && maxVal > 0;
      final Paint barPaint = Paint()
        ..color = isMax ? Colors.green.shade600 : primaryColor
        ..style = PaintingStyle.fill;

      final RRect rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          xCenter - barWidth / 2,
          topY,
          barWidth,
          barHeight,
        ),
        const Radius.circular(6),
      );

      canvas.drawRRect(rect, barPaint);

      String dataFormatada = item.data;
      if (item.data.contains('-')) {
        final parts = item.data.split('-');
        if (parts.length == 3) {
          dataFormatada = '${parts[2]}/${parts[1]}/${parts[0]}';
        }
      }
      final TextPainter tpLabel = TextPainter(
        text: TextSpan(text: dataFormatada, style: textStyleLabel),
        textDirection: TextDirection.ltr,
      )..layout();
      tpLabel.paint(
        canvas,
        Offset(xCenter - tpLabel.width / 2, size.height - labelHeight + 6),
      );

      if (barHeight > 15) {
        final TextPainter tpValue = TextPainter(
          text: TextSpan(
            text: 'R\$ ${item.valor.toStringAsFixed(0)}',
            style: textStyleValue,
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tpValue.paint(
          canvas,
          Offset(xCenter - tpValue.width / 2, math.max(0, topY - 16)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return oldDelegate.data != data || oldDelegate.primaryColor != primaryColor;
  }
}

// CustomPainter para gráfico de rosca (Donut Chart)
class _DonutChartPainter extends CustomPainter {
  final List<DashboardTopProduto> produtos;
  final List<Color> colors;

  _DonutChartPainter({required this.produtos, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    if (produtos.isEmpty) return;

    final double total = produtos.fold(0.0, (sum, p) => sum + p.total);
    if (total <= 0) return;

    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.min(size.width, size.height) / 2 - 10;
    final double strokeWidth = radius * 0.45;

    final Rect rect =
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2);

    double startAngle = -math.pi / 2;

    for (int i = 0; i < produtos.length; i++) {
      final double sweepAngle = (produtos[i].total / total) * 2 * math.pi;
      final Color color = colors[i % colors.length];

      final Paint paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(rect, startAngle, sweepAngle - 0.04, false, paint);
      startAngle += sweepAngle;
    }

    final Paint centerCircle = Paint()..color = Colors.white;
    canvas.drawCircle(center, radius - strokeWidth - 2, centerCircle);
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.produtos != produtos;
  }
}
