import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Caixa.Controller.dart';
import 'package:pdv_portal/Controller/usuario_controller.dart';
import 'package:pdv_portal/Services/CaixaService.dart';
import 'package:pdv_portal/Services/PrinterService.dart';

class FechamentoCaixaPage extends StatefulWidget {
  const FechamentoCaixaPage({Key? key}) : super(key: key);

  @override
  State<FechamentoCaixaPage> createState() => _FechamentoCaixaPageState();
}

class _FechamentoCaixaPageState extends State<FechamentoCaixaPage> {
  bool _isLoading = true;
  bool _isProcessando = false;
  Map<String, dynamic> _resumoCaixa = {};
  final NumberFormat _money =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _carregarResumoCaixa();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _carregarResumoCaixa() async {
    setState(() => _isLoading = true);
    try {
      final dados = await CaixaService.obterResumoCaixa(pdv: 1);
      if (mounted) {
        setState(() {
          _resumoCaixa = dados;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Fluttertoast.showToast(
          msg: "Erro ao carregar resumo do caixa: $e",
          backgroundColor: Colors.orange.shade800,
          toastLength: Toast.LENGTH_LONG,
        );
      }
    }
  }

  Future<void> _executarFechamento({bool imprimirExtrato = true}) async {
    if (_isProcessando) return;
    setState(() => _isProcessando = true);

    try {
      final usuarioController =
          Provider.of<UsuarioController>(context, listen: false);
      final idFuncionario = usuarioController.usuarioLogado.codigo;

      // 1. Fecha o caixa no backend
      bool sucesso = await CaixaController.instance.fecharCaixa(idFuncionario);

      if (!mounted) return;

      if (sucesso) {
        // 2. Se solicitado, imprime o extrato detalhado
        if (imprimirExtrato) {
          try {
            await PrinterService.printFechamentoCaixa(
                dadosResumo: _resumoCaixa);
            Fluttertoast.showToast(
              msg: "Extrato de fechamento impresso com sucesso!",
              backgroundColor: Colors.green.shade800,
            );
          } catch (e) {
            debugPrint("Erro ao imprimir fechamento: $e");
          }
        }

        Fluttertoast.showToast(
          msg: "Caixa fechado com sucesso!",
          backgroundColor: Colors.green.shade800,
          toastLength: Toast.LENGTH_LONG,
        );
        Navigator.pop(context, true);
      } else {
        Fluttertoast.showToast(
          msg: "Erro ao fechar caixa no servidor.",
          backgroundColor: Colors.red.shade800,
        );
      }
    } catch (e) {
      if (mounted) {
        Fluttertoast.showToast(
          msg: "Erro: ${e.toString().replaceAll('Exception: ', '')}",
          backgroundColor: Colors.red.shade800,
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessando = false);
    }
  }

  Widget _buildCardIndicador({
    required String titulo,
    required double valor,
    required IconData icone,
    required Color cor,
    bool isDestaque = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDestaque ? cor : cor.withOpacity(0.3),
          width: isDestaque ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: cor.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icone, size: 20, color: cor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _money.format(valor),
                  style: TextStyle(
                    fontSize: isDestaque ? 17 : 15,
                    fontWeight: FontWeight.bold,
                    color: isDestaque ? cor : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double saldoInicial =
        (_resumoCaixa['saldoInicial'] as num?)?.toDouble() ?? 0.0;
    double totalEntradas =
        (_resumoCaixa['totalEntradas'] as num?)?.toDouble() ?? 0.0;
    double totalSaidas =
        (_resumoCaixa['totalSaidas'] as num?)?.toDouble() ?? 0.0;
    double vendasDinheiro =
        (_resumoCaixa['vendasDinheiro'] as num?)?.toDouble() ?? 0.0;
    double vendasCredito =
        (_resumoCaixa['vendasCredito'] as num?)?.toDouble() ?? 0.0;
    double vendasDebito =
        (_resumoCaixa['vendasDebito'] as num?)?.toDouble() ?? 0.0;
    double vendasPix = (_resumoCaixa['vendasPix'] as num?)?.toDouble() ?? 0.0;
    double vendasPrazo =
        (_resumoCaixa['vendasPrazo'] as num?)?.toDouble() ?? 0.0;
    double saldoGaveta =
        (_resumoCaixa['saldoGaveta'] as num?)?.toDouble() ?? 0.0;
    double faturamentoTotal =
        (_resumoCaixa['faturamentoTotal'] as num?)?.toDouble() ?? 0.0;

    final caixaNum = _resumoCaixa['caixa'] ?? 1;
    final operador = _resumoCaixa['operador'] ?? 'Operador';
    final dataAbertura = _resumoCaixa['dataAbertura'] ?? '';
    final horaAbertura = _resumoCaixa['horaAbertura'] ?? '';

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (!_isProcessando) Navigator.pop(context);
        },
        const SingleActivator(LogicalKeyboardKey.enter): () =>
            _executarFechamento(imprimirExtrato: true),
        const SingleActivator(LogicalKeyboardKey.numpadEnter): () =>
            _executarFechamento(imprimirExtrato: true),
        const SingleActivator(LogicalKeyboardKey.f1): () =>
            _executarFechamento(imprimirExtrato: true),
        const SingleActivator(LogicalKeyboardKey.f2): () =>
            _executarFechamento(imprimirExtrato: false),
      },
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.grey.shade100,
          appBar: AppBar(
            backgroundColor: Constants.secondaryColor,
            elevation: 2,
            iconTheme: const IconThemeData(color: Colors.white),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fechamento de Caixa',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Caixa #$caixaNum • Operador: $operador • Abertura: $dataAbertura $horaAbertura',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withOpacity(0.85),
                  ),
                ),
              ],
            ),
          ),
          body: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.black87),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1024),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                              // Cards Principais: Saldo Inicial, Entradas, Sangrias
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildCardIndicador(
                                      titulo: 'Saldo Inicial',
                                      valor: saldoInicial,
                                      icone:
                                          Icons.account_balance_wallet_outlined,
                                      cor: Colors.blue.shade700,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _buildCardIndicador(
                                      titulo: 'Entradas / Suprimentos',
                                      valor: totalEntradas,
                                      icone: Icons.add_circle_outline,
                                      cor: Colors.green.shade700,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _buildCardIndicador(
                                      titulo: 'Saídas / Sangrias',
                                      valor: totalSaidas,
                                      icone: Icons.remove_circle_outline,
                                      cor: Colors.red.shade700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              const Text(
                                'Vendas por Forma de Pagamento',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Grid de Vendas
                              GridView.count(
                                crossAxisCount: 2,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio: 3.0,
                                children: [
                                  _buildCardIndicador(
                                    titulo: 'Dinheiro (Espécie)',
                                    valor: vendasDinheiro,
                                    icone: Icons.attach_money_rounded,
                                    cor: Colors.green.shade700,
                                  ),
                                  _buildCardIndicador(
                                    titulo: 'PIX / Instantâneo',
                                    valor: vendasPix,
                                    icone: Icons.qr_code_rounded,
                                    cor: Colors.teal.shade700,
                                  ),
                                  _buildCardIndicador(
                                    titulo: 'Cartão de Crédito',
                                    valor: vendasCredito,
                                    icone: Icons.credit_card_rounded,
                                    cor: Colors.indigo.shade700,
                                  ),
                                  _buildCardIndicador(
                                    titulo: 'Cartão de Débito',
                                    valor: vendasDebito,
                                    icone: Icons.credit_card_outlined,
                                    cor: Colors.cyan.shade800,
                                  ),
                                  _buildCardIndicador(
                                    titulo: 'A Prazo / Crediário',
                                    valor: vendasPrazo,
                                    icone: Icons.assignment_ind_outlined,
                                    cor: Colors.orange.shade800,
                                  ),
                                  _buildCardIndicador(
                                    titulo: 'Faturamento Total',
                                    valor: faturamentoTotal,
                                    icone: Icons.trending_up_rounded,
                                    cor: Colors.purple.shade700,
                                    isDestaque: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Card de Saldo Final na Gaveta em Destaque
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                      color: Colors.green.shade300, width: 2),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '(=) SALDO FINAL EM GAVETA',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.green.shade900,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Saldo Inicial + Dinheiro + Suprimentos - Sangrias',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.green.shade800,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      _money.format(saldoGaveta),
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.green.shade800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
          bottomNavigationBar: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                // Botão Cancelar (ESC)
                OutlinedButton(
                  onPressed: _isProcessando ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    side: BorderSide(color: Colors.grey.shade400),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Cancelar (ESC)',
                      style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                ),
                const Spacer(),

                // Botão Fechar sem Imprimir (F2)
                OutlinedButton(
                  onPressed: _isProcessando
                      ? null
                      : () => _executarFechamento(imprimirExtrato: false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.grey.shade800,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    side: BorderSide(color: Colors.grey.shade400),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Apenas Fechar (F2)',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 10),

                // Botão Imprimir Extrato e Fechar (ENTER / F1)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 2,
                  ),
                  onPressed: _isProcessando
                      ? null
                      : () => _executarFechamento(imprimirExtrato: true),
                  icon: _isProcessando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.print_rounded, size: 20),
                  label: Text(
                    _isProcessando ? 'Processando...' : 'Imprimir e Fechar (F1 / ↵)',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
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
