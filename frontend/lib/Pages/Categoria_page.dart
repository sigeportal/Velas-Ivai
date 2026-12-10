import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Controller/usuario_controller.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart';
import 'package:pdv_portal/Utils/dio_client.dart';

// Imports do seu projeto
import 'package:pdv_portal/Components/AuthPermissionDialog.dart';
import 'package:pdv_portal/Services/DatasetService.dart';
import 'package:pdv_portal/Components/ProdutoItem.dart';
import 'package:pdv_portal/Controller/Comanda.Controller.dart';
import 'package:pdv_portal/Models/produtos_model.dart';
import 'package:pdv_portal/Models/Itens_Grade_model.dart';
import 'package:pdv_portal/Models/itens_model.dart';
import 'package:pdv_portal/Models/comanda_model.dart';
import 'package:pdv_portal/Models/mesa_model.dart';
import 'package:pdv_portal/Models/cliente_model.dart';
import 'package:pdv_portal/Components/Grade_produto_widget.dart';
import 'package:pdv_portal/Services/ProdutosService.dart';
import 'package:pdv_portal/Services/MesaService.dart';
import 'package:pdv_portal/Services/ClienteService.dart';
import 'package:pdv_portal/Services/VendaService.dart';
import 'package:pdv_portal/Utils/shortcut_web_guard.dart';

import 'package:pdv_portal/Models/grade_produto_model.dart';
import 'package:pdv_portal/Services/GradeService.dart';
import 'package:pdv_portal/Components/TransferenciaCdNotificationBanner.dart';
import 'package:pdv_portal/Components/CadastroRapidoClienteDialog.dart';
import 'package:pdv_portal/Pages/Payment_mode_page.dart';
import 'package:pdv_portal/Pages/ReimpressaoCupom_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _categoriaShortcutKeys = <String>[
  'F2',
  'F3',
  'F4',
  'F5',
  'F6',
  'F8',
  'F9'
];

class CategoriaPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  final VoidCallback? onVoltarMesas;
  final int? mesaId;
  final String? estadoMesa;

  const CategoriaPage(
      {Key? key,
      this.onOpenDrawer,
      this.onVoltarMesas,
      this.mesaId,
      this.estadoMesa})
      : super(key: key);

  @override
  _CategoriaPageState createState() => _CategoriaPageState();
}

class _CategoriaPageState extends State<CategoriaPage> {
  final _serviceProdutos = ProdutosService();
  final _gradeService = GradeService();
  final _mesaService = MesaService();
  final _formatMoeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final TextEditingController _buscaController = TextEditingController();
  final FocusNode _buscaFocusNode = FocusNode();

  List<Produtos> _produtos = [];

  bool _isLoadingProdutos = false;
  bool _isEnviandoPedido = false;
  bool _isConsultandoComanda = false;
  String? _erroMensagem;

  // ESTADOS DE PAGINAÇÃO E BUSCA PROFUNDA
  int _currentPage = 1;
  bool _hasMore = true;
  bool _isLoadingMore = false;
  int _searchToken = 0;
  bool _isSalvandoVendaPendente = false;
  bool _isBuscandoVendaPendente = false;
  int _vendasSalvasQuantidade = 0;
  int? _codigoVendaSalvaCarregada;
  bool _modoGrade = true; // Alterna entre GridView e ListView

  Future<void> _carregarPreferenciaModoVisualizacao() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool? savedModoGrade = prefs.getBool('pdv_modo_grade');
      if (savedModoGrade != null && mounted) {
        setState(() {
          _modoGrade = savedModoGrade;
        });
      }
    } catch (e) {
      debugPrint('Erro ao carregar preferencia de modo de visualizacao: $e');
    }
  }

  Future<void> _salvarPreferenciaModoVisualizacao(bool modoGrade) async {
    setState(() {
      _modoGrade = modoGrade;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pdv_modo_grade', modoGrade);
    } catch (e) {
      debugPrint('Erro ao salvar preferencia de modo de visualizacao: $e');
    }
  }

  final ScrollController _produtosScrollController = ScrollController();
  final ScrollController _comandaScrollController = ScrollController();
  Timer? _buscaDebounce;
  int? _vendedorId;
  String _vendedorNome = '';

  Future<void> _trocarVendedor() async {
    final userCtrl = Provider.of<UsuarioController>(context, listen: false);

    final autorizado = await AuthPermissionDialog.checkPermission(
      context,
      'PERM_ALTERAR_VENDEDOR',
      title: 'Permissão de Vendedor',
      description:
          'Informe a senha de supervisor para alterar o vendedor da venda.',
    );

    if (!autorizado) return;

    List<Map<String, dynamic>> vendedores = [];
    String? erroFetch;
    try {
      final dio = await DioClient.createDio(
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 6),
      );
      Response? res;
      try {
        res = await dio.get('/v1/vendedores');
      } catch (e1) {
        try {
          res = await dio.get('/v1/funcionarios');
        } catch (e2) {
          erroFetch = e2.toString();
        }
      }

      if (res != null) {
        if (res.data is Map<String, dynamic> && res.data['data'] is List) {
          vendedores = (res.data['data'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        } else if (res.data is List) {
          vendedores = (res.data as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      }

      if (vendedores.length <= 1) {
        try {
          final sqlVendedores = await DatasetService.query(
              'SELECT FUN_CODIGO AS codigo, FUN_NOME AS nome, COALESCE(FUN_APELIDO, FUN_NOME) AS apelido FROM FUNCIONARIOS ORDER BY FUN_NOME');
          if (sqlVendedores.isNotEmpty) {
            vendedores = sqlVendedores;
            erroFetch = null;
          }
        } catch (_) {
          try {
            final sqlUsuarios = await DatasetService.query(
                'SELECT USU_CODIGO AS codigo, USU_LOGIN AS nome, USU_LOGIN AS apelido FROM USUARIOS ORDER BY USU_LOGIN');
            if (sqlUsuarios.isNotEmpty) {
              vendedores = sqlUsuarios;
              erroFetch = null;
            }
          } catch (_) {}
        }
      }
    } catch (e) {
      erroFetch = e.toString();
    }

    // Sempre inclui o operador autenticado como primeira opção
    final opLogado = {
      'codigo': userCtrl.usuarioLogado.codigo,
      'nome': userCtrl.nomeOuLogin,
      'apelido': userCtrl.nomeOuLogin,
      '_isLogado': true,
    };
    // Remove duplicata do operador logado da lista se ele já estiver nela
    vendedores.removeWhere(
        (v) => (v['codigo'] ?? v['id']) == userCtrl.usuarioLogado.codigo);
    vendedores.insert(0, opLogado);

    if (!mounted) return;

    if (erroFetch != null && vendedores.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
              'Nao foi possivel carregar a lista de funcionarios. Verifique o servidor.'),
          backgroundColor: Colors.orange.shade700,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    }

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.person_pin_rounded, color: _primaryColor),
            const SizedBox(width: 10),
            const Text('Selecionar Vendedor',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: vendedores.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final v = vendedores[index];
              final dynamic codRaw = v['codigo'] ?? v['id'] ?? 0;
              final int cod = (codRaw is int)
                  ? codRaw
                  : (codRaw is num)
                      ? codRaw.toInt()
                      : int.tryParse(codRaw.toString()) ?? 0;
              final String apelido = (v['apelido'] ?? '').toString().trim();
              final String nomeCompleto = (v['nome'] ?? '').toString().trim();
              final String nome = apelido.isNotEmpty
                  ? apelido
                  : (nomeCompleto.isNotEmpty
                      ? nomeCompleto
                      : 'Funcionario $cod');
              final bool isLogado = v['_isLogado'] == true;
              final isSelected = _vendedorId == cod ||
                  _vendedorNome.toLowerCase() == nome.toLowerCase();

              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: isSelected
                      ? _primaryColor
                      : (isLogado
                          ? Colors.blue.shade100
                          : Colors.grey.shade200),
                  foregroundColor: isSelected ? Colors.white : Colors.black87,
                  child: isLogado
                      ? const Icon(Icons.person, size: 18)
                      : Text(nome.isNotEmpty ? nome[0].toUpperCase() : '?',
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold)),
                ),
                title: Text(nome,
                    style: TextStyle(
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal)),
                subtitle: isLogado
                    ? const Text('Operador Autenticado',
                        style: TextStyle(fontSize: 11))
                    : null,
                trailing: isSelected
                    ? Icon(Icons.check_circle, color: _primaryColor)
                    : null,
                onTap: () {
                  setState(() {
                    _vendedorId = cod;
                    _vendedorNome = nome;
                  });
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Vendedor alterado para: $nome'),
                      backgroundColor: Colors.green.shade800,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  static int? _ultimaMesaAberta = -999;
  static Cliente? _clienteVinculadoGlobal;

  Color _pdvBackgroundColor = const Color(0xFFFFBF00);
  Color _primaryColor = Constants.primaryColor;
  Color _secondaryColor = Constants.secondaryColor;
  String _pdvLogoPath = '';

  bool get _isBuscaAtiva => _buscaController.text.trim().isNotEmpty;

  Color _getTextColorForBackground(Color backgroundColor) {
    return backgroundColor.computeLuminance() > 0.5
        ? Colors.black87
        : Colors.white;
  }

  // =========================================================================
  // GESTÃO DE ATALHOS GLOBAIS DE TECLADO (Web / Desktop)
  // =========================================================================
  bool _handleKeyEvent(KeyEvent event) {
    if (!mounted) return false;

    // Garante que os atalhos só funcionam se não houver um modal aberto por cima
    if (ModalRoute.of(context)?.isCurrent != true) return false;

    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.f2) {
        _abrirCadastroRapidoCliente();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.f3) {
        _focarBusca();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.f4) {
        _atalhoLimpar();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.f5) {
        _salvarVendaPendente();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.f6) {
        _buscarVendaPendente();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.f8) {
        _atalhoPedidoOuPagamento();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.f9) {
        _atalhoPagamento();
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        final controller =
            Provider.of<ComandaController>(context, listen: false);
        if (controller.itens.isNotEmpty) {
          _cancelarVendaComPermissao(controller);
          return true;
        }
      }
    }
    return false;
  }

  Future<void> _cancelarVendaComPermissao(ComandaController controller) async {
    final autorizado = await AuthPermissionDialog.checkPermission(
      context,
      'PERM_SAIR_PDV',
      title: 'Autorização para Cancelar Venda',
      description:
          'Faça login com perfil de supervisor para cancelar e esvaziar a venda.',
    );
    if (autorizado) {
      controller.clear();
      setState(() {
        _clienteVinculadoGlobal = null;
        _codigoVendaSalvaCarregada = null;
      });
      _limparBusca();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
              'Venda cancelada e carrinho esvaziado com sucesso.',
              style:
                  TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          backgroundColor: Colors.orange[800],
        ),
      );
      _focarBusca();
    }
  }

  void _focarBusca() {
    _buscaFocusNode.requestFocus();
    _buscaController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _buscaController.text.length,
    );
  }

  void _atalhoLimpar() {
    final controller = Provider.of<ComandaController>(context, listen: false);
    if (controller.itens.isNotEmpty) {
      _confirmarLimparCarrinho(controller);
    } else {
      _limparBusca();
    }
  }

  void _atalhoPagamento() {
    final controller = Provider.of<ComandaController>(context, listen: false);
    if (!controller.isEmpty) {
      _irParaPagamento(controller);
    }
  }

  void _atalhoPedidoOuPagamento() {
    final controller = Provider.of<ComandaController>(context, listen: false);
    if (controller.isEmpty) return;

    final usarMesas = ConfigController.instance.useTables.value;
    final mesaOcupada = widget.estadoMesa == 'O';

    if (usarMesas && !mesaOcupada) {
      _realizarPedido(controller);
      return;
    }

    _irParaPagamento(controller);
  }

  Map<String, dynamic> _montarPayloadVendaPendente(
      ComandaController controller, UsuarioController usuarioController) {
    return {
      'cli': _clienteVinculadoGlobal?.codigo ?? 1,
      'cliente': (_clienteVinculadoGlobal?.nome != null &&
              _clienteVinculadoGlobal!.nome.trim().isNotEmpty)
          ? _clienteVinculadoGlobal!.nome
          : 'CONSUMIDOR',
      'fun': usuarioController.usuarioLogado.codigo,
      'valor': controller.valorComanda,
      'itens': controller.itens
          .map((item) => {
                'produto': item.produto ?? 0,
                'nome': item.nome ?? '',
                'quantidade': item.quantidade ?? 1.0,
                'valor': item.valor ?? 0.0,
              })
          .toList(),
    };
  }

  Future<void> _atualizarQuantidadeVendasSalvas() async {
    try {
      final usuarioController =
          Provider.of<UsuarioController>(context, listen: false);
      final vendas = await VendaService().listarVendasSalvas(
          fun: usuarioController.usuarioLogado.categoria.contains('CAIXA')
              ? null
              : usuarioController.usuarioLogado.codigo);

      if (!mounted) return;
      setState(() {
        _vendasSalvasQuantidade = vendas.length;
      });
    } catch (e) {
      debugPrint('Erro ao contar vendas salvas: $e');
    }
  }

  Future<void> _salvarVendaPendente() async {
    if (_isSalvandoVendaPendente) return;

    final controller = Provider.of<ComandaController>(context, listen: false);

    if (controller.itens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Adicione itens ao carrinho antes de salvar o orçamento.',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          backgroundColor: Colors.orange[800],
        ),
      );
      return;
    }

    final primaryColor = Theme.of(context).primaryColor;
    final acao = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.request_quote_rounded, color: Colors.amber.shade900),
            ),
            const SizedBox(width: 12),
            const Text('Salvar Orçamento / Pré-Venda',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cliente: ',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 6),
            Text(
              'Total:  ( )',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
            ),
            const SizedBox(height: 14),
            const Text(
              'Deseja apenas salvar a pré-venda ou também imprimir o comprovante de orçamento?',
              style: TextStyle(fontSize: 14),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryColor,
              side: BorderSide(color: primaryColor),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(context, 'salvar'),
            icon: const Icon(Icons.save_outlined),
            label: const Text('Apenas Salvar (F5)', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () => Navigator.pop(context, 'imprimir'),
            icon: const Icon(Icons.print_rounded),
            label: const Text('Salvar e Imprimir Orçamento', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (acao == null) return;

    final itensCopia = List<Itens>.from(controller.itens);
    final totalVenda = controller.valorComanda;
    final nomeCliente = (_clienteVinculadoGlobal?.nome != null &&
            _clienteVinculadoGlobal!.nome.trim().isNotEmpty)
        ? _clienteVinculadoGlobal!.nome
        : 'CONSUMIDOR';
    final cpfCliente = _clienteVinculadoGlobal?.cnpj_cpf;

    setState(() => _isSalvandoVendaPendente = true);
    try {
      final usuarioController =
          Provider.of<UsuarioController>(context, listen: false);
      final service = VendaService();
      final resposta = await service.salvarVendaPendente(
          _montarPayloadVendaPendente(controller, usuarioController));
      final int codigoOrcamento = (resposta['codigo'] is num)
          ? (resposta['codigo'] as num).toInt()
          : int.tryParse('') ?? 0;

      controller.clear();
      _clienteVinculadoGlobal = null;
      _codigoVendaSalvaCarregada = null;
      await _atualizarQuantidadeVendasSalvas();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Orçamento # salvo com sucesso.',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.white)),
            backgroundColor: Colors.green[800]),
      );

      if (acao == 'imprimir') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ReimpressaoCupomPage(
              itens: itensCopia,
              numeroPedido: codigoOrcamento,
              totalValue: totalVenda,
              nomeCliente: nomeCliente,
              cpfCliente: cpfCliente,
              isOrcamento: true,
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Erro ao salvar venda: ',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.white)),
            backgroundColor: Colors.red[800]),
      );
    } finally {
      if (mounted) setState(() => _isSalvandoVendaPendente = false);
    }
  }

  Future<void> _buscarVendaPendente() async {
    if (_isBuscandoVendaPendente) return;

    setState(() => _isBuscandoVendaPendente = true);
    try {
      final service = VendaService();
      // Não filtra por funcionário específico para que o perfil Caixa visualize todas as pré-vendas salvas pelos vendedores
      final vendas = await service.listarVendasSalvas(fun: null);

      if (!mounted) return;
      setState(() {
        _vendasSalvasQuantidade = vendas.length;
      });
      if (vendas.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: const Text('Nenhuma venda salva encontrada.',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white)),
              backgroundColor: Colors.orange[800]),
        );
        return;
      }

      final vendasDialog = List<Map<String, dynamic>>.from(vendas);
      final excluindoCodigos = <int>{};

      final selecionada = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              return AlertDialog(
                title: const Text('Buscar venda salva'),
                content: SizedBox(
                  width: 560,
                  child: vendasDialog.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: Text('Nenhuma venda salva encontrada.'),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: vendasDialog.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final venda = vendasDialog[index];
                            final codigo = (venda['codigo'] as num).toInt();
                            final valor = (venda['valor'] ?? 0).toDouble();
                            final excluindo = excluindoCodigos.contains(codigo);
                            return ListTile(
                              leading: const Icon(Icons.receipt_long),
                              title: Text('Venda #$codigo'),
                              subtitle: Text(
                                  '${venda['itensQuantidade'] ?? 0} itens • ${venda['cliente'] ?? 'Consumidor'}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_formatMoeda.format(valor),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    tooltip: 'Excluir venda salva',
                                    icon: excluindo
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : Icon(Icons.delete_outline,
                                            color: Colors.red[700]),
                                    onPressed: excluindo
                                        ? null
                                        : () async {
                                            final confirmar =
                                                await showDialog<bool>(
                                              context: dialogContext,
                                              builder: (confirmContext) =>
                                                  AlertDialog(
                                                title: const Text(
                                                    'Excluir venda salva'),
                                                content: Text(
                                                    'Deseja excluir a venda #$codigo?'),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            confirmContext,
                                                            false),
                                                    child:
                                                        const Text('Cancelar'),
                                                  ),
                                                  ElevatedButton.icon(
                                                    style: ElevatedButton
                                                        .styleFrom(
                                                      backgroundColor:
                                                          Colors.red[700],
                                                      foregroundColor:
                                                          Colors.white,
                                                    ),
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            confirmContext,
                                                            true),
                                                    icon: const Icon(
                                                        Icons.delete_outline),
                                                    label:
                                                        const Text('Excluir'),
                                                  ),
                                                ],
                                              ),
                                            );

                                            if (confirmar != true) return;

                                            final autorizado =
                                                await AuthPermissionDialog
                                                    .checkPermission(
                                              dialogContext,
                                              'PERM_CANCELAR_VENDA_SALVA',
                                              title:
                                                  'Autorização de Supervisor',
                                              description:
                                                  'Informe a senha de supervisor para autorizar a exclusão da venda pendente #$codigo.',
                                            );

                                            if (!autorizado) return;

                                            setDialogState(() {
                                              excluindoCodigos.add(codigo);
                                            });

                                            try {
                                              await service
                                                  .excluirVendaSalva(codigo);

                                              if (!dialogContext.mounted)
                                                return;
                                              setDialogState(() {
                                                vendasDialog.removeWhere(
                                                    (item) =>
                                                        (item['codigo'] as num)
                                                            .toInt() ==
                                                        codigo);
                                                excluindoCodigos.remove(codigo);
                                              });

                                              if (!mounted) return;
                                              if (_codigoVendaSalvaCarregada ==
                                                  codigo) {
                                                setState(() {
                                                  _codigoVendaSalvaCarregada =
                                                      null;
                                                });
                                              }
                                              setState(() {
                                                _vendasSalvasQuantidade =
                                                    vendasDialog.length;
                                              });

                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                      'Venda #$codigo excluída.'),
                                                  backgroundColor:
                                                      Colors.green[800],
                                                ),
                                              );
                                            } catch (e) {
                                              if (dialogContext.mounted) {
                                                setDialogState(() {
                                                  excluindoCodigos
                                                      .remove(codigo);
                                                });
                                              }

                                              if (!mounted) return;
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                      'Erro ao excluir venda #$codigo: $e'),
                                                  backgroundColor:
                                                      Colors.red[800],
                                                ),
                                              );
                                            }
                                          },
                                  ),
                                ],
                              ),
                              onTap: excluindo
                                  ? null
                                  : () => Navigator.pop(dialogContext, venda),
                            );
                          },
                        ),
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Fechar')),
                ],
              );
            },
          );
        },
      );
      if (selecionada == null) return;

      final codigo = (selecionada['codigo'] as num).toInt();
      final venda = await service.buscarVendaSalva(codigo);
      final itensJson = (venda['itens'] as List? ?? <dynamic>[]);
      final itens = itensJson
          .map((item) {
            final data = Map<String, dynamic>.from(item as Map);
            return Itens(
              codigo: DateTime.now().microsecondsSinceEpoch +
                  (data['codigo'] as num? ?? 0).toInt(),
              produto: (data['produto'] as num? ?? 0).toInt(),
              quantidade: (data['quantidade'] as num? ?? 1).toDouble(),
              valor: (data['valor'] as num? ?? 0).toDouble(),
              nome: data['nome']?.toString() ?? '',
              grade: (data['grade'] as num? ?? 0).toInt(),
              codGrupo: (data['codGrupo'] as num? ?? 0).toInt(),
              usuario: (data['usuario'] as num? ?? 0).toInt(),
              idAgrupamento: data['idAgrupamento']?.toString() ?? '',
              complementos: [],
              opcoesNiveis: [],
              isBebida: data['isBebida'] == true,
              isPastel: data['isPastel'] == true,
            );
          })
          .where((item) => (item.produto ?? 0) > 0)
          .toList();

      // if (itens.isEmpty) {
      //   throw Exception('Venda salva sem itens válidos.');
      // }

      final controller = Provider.of<ComandaController>(context, listen: false);
      controller.carregarItensDaComanda(itens);

      final cli = (venda['cli'] as num? ?? 0).toInt();
      if (cli > 1) {
        _clienteVinculadoGlobal =
            await ClienteService.obterClientePorCodigo(cli);
      } else {
        _clienteVinculadoGlobal = null;
      }

      if (!mounted) return;
      setState(() {
        _codigoVendaSalvaCarregada = codigo;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Venda #$codigo carregada no carrinho.',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.white)),
            backgroundColor: Colors.green[800]),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Erro ao buscar venda salva: $e',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.white)),
            backgroundColor: Colors.red[800]),
      );
    } finally {
      if (mounted) setState(() => _isBuscandoVendaPendente = false);
    }
  }

  @override
  void initState() {
    super.initState();
    enableShortcutWebGuard(_categoriaShortcutKeys);
    _carregarPreferenciaModoVisualizacao();

    // Adiciona o escuta de Hardware global para atalhos
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);

    _produtosScrollController.addListener(() {
      if (_produtosScrollController.position.pixels >=
          _produtosScrollController.position.maxScrollExtent - 200) {
        if (!_isLoadingMore && _hasMore && !_isBuscaAtiva) {
          _carregarProdutosPaginados(isLoadMore: true);
        }
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _carregarDadosIniciais();
      final controller = Provider.of<ComandaController>(context, listen: false);
      final userCtrl = Provider.of<UsuarioController>(context, listen: false);

      if (_vendedorNome.isEmpty || _vendedorNome == 'Logado') {
        setState(() {
          _vendedorNome = userCtrl.nomeOuLogin;
          _vendedorId = userCtrl.usuarioLogado.codigo;
        });
      }

      if (widget.mesaId != _ultimaMesaAberta) {
        _ultimaMesaAberta = widget.mesaId;
        controller.clear();
        _clienteVinculadoGlobal = null;
        _codigoVendaSalvaCarregada = null;

        if (widget.estadoMesa == 'O') {
          _consultarComandaDaMesa();
        }
      } else if (controller.isEmpty) {
        _clienteVinculadoGlobal = null;
      }
    });
  }

  @override
  void dispose() {
    // Remove o handler global de atalhos
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    disableShortcutWebGuard(_categoriaShortcutKeys);

    _buscaDebounce?.cancel();
    _buscaController.dispose();
    _buscaFocusNode.dispose();
    _produtosScrollController.dispose();
    _comandaScrollController.dispose();
    super.dispose();
  }

  Future<void> _selecionarCliente() async {
    final cliente = await showDialog<Cliente?>(
      context: context,
      builder: (_) => _ClienteSelectionDialog(primaryColor: _primaryColor),
    );

    if (cliente != null) {
      setState(() {
        _clienteVinculadoGlobal = cliente;
      });
    }
  }

  Future<void> _abrirCadastroRapidoCliente() async {
    final cliente = await CadastroRapidoClienteDialog.show(
      context,
      primaryColor: _primaryColor,
    );

    if (cliente != null) {
      setState(() {
        _clienteVinculadoGlobal = cliente;
      });
    }
  }

  Future<void> _confirmarLimparCarrinho(ComandaController controller) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red[700], size: 28),
            const SizedBox(width: 8),
            const Text('Cancelar Venda',
                style:
                    TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
          ],
        ),
        content: const Text(
            'Deseja realmente esvaziar o carrinho e cancelar esta venda?',
            style: TextStyle(fontSize: 16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Não, manter',
                style: TextStyle(
                    color: Colors.grey[800],
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red[700],
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sim, Esvaziar',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      // Exige permissão de supervisor antes de esvaziar
      final autorizado = await AuthPermissionDialog.checkPermission(
        context,
        'PERM_CANCELAR_VENDA',
        title: 'Autorização para Cancelar Venda',
        description:
            'Faça login com perfil de supervisor para cancelar e esvaziar a venda.',
      );

      if (!autorizado) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Operação cancelada: permissão não concedida.',
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.white)),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      controller.clear();
      setState(() {
        _clienteVinculadoGlobal = null;
        _codigoVendaSalvaCarregada = null;
      });
      _limparBusca(); // Limpa também a barra de pesquisa
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: const Text('Carrinho esvaziado e pesquisa limpa.',
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.white)),
            backgroundColor: Colors.orange[800]),
      );
    }
  }

  Future<void> _consultarComandaDaMesa() async {
    if (widget.mesaId == null) return;

    setState(() => _isConsultandoComanda = true);
    final controller = Provider.of<ComandaController>(context, listen: false);

    try {
      Comanda comandaExistente = await controller.buscaComanda(widget.mesaId!);

      if (comandaExistente.itens != null &&
          comandaExistente.itens!.isNotEmpty) {
        controller.carregarItensDaComanda(comandaExistente.itens!);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: const Text(
                  'Itens do carrinho/espera carregados com sucesso!',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              backgroundColor: Colors.green[800]),
        );
      }
    } catch (e) {
      print("Erro ao consultar venda em espera existente: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: const Text('Falha ao sincronizar o carrinho.',
                style: TextStyle(fontWeight: FontWeight.bold)),
            backgroundColor: Colors.orange[800]),
      );
    } finally {
      if (mounted) setState(() => _isConsultandoComanda = false);
    }
  }

  Future<void> _carregarDadosIniciais() async {
    await ConfigController.instance.getConfig();
    if (!mounted) return;
    setState(() {
      _erroMensagem = null;
      _pdvBackgroundColor = _parseHexColor(
          ConfigController.instance.pdvBackgroundHex.value,
          defaultColor: const Color(0xFFFFBF00));
      _primaryColor = _parseHexColor(
          ConfigController.instance.primaryColorHex.value,
          defaultColor: Constants.primaryColor);
      _secondaryColor = _parseHexColor(
          ConfigController.instance.secondaryColorHex.value,
          defaultColor: Constants.secondaryColor);
      _pdvLogoPath = ConfigController.instance.pdvLogoPath.value.trim();
    });

    _buscaController.clear();
    await _carregarProdutosPaginados(isLoadMore: false);
    await _atualizarQuantidadeVendasSalvas();
  }

  Color _parseHexColor(String rawHex, {required Color defaultColor}) {
    final cleaned = rawHex.trim().replaceAll('#', '');
    if (cleaned.isEmpty) return defaultColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : cleaned;
    final value = int.tryParse(normalized, radix: 16);
    if (value == null) return defaultColor;
    return Color(value);
  }

  Widget _buildPdvLogo() {
    if (_pdvLogoPath.isEmpty)
      return Image.asset('assets/images/Icon_Portal.png',
          height: 130, fit: BoxFit.contain);

    if (_pdvLogoPath.startsWith('http://') ||
        _pdvLogoPath.startsWith('https://')) {
      return Image.network(_pdvLogoPath,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) =>
              const Icon(Icons.broken_image, size: 120, color: Colors.black26));
    }
    if (_pdvLogoPath.startsWith('assets/')) {
      return Image.asset(_pdvLogoPath,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) =>
              const Icon(Icons.broken_image, size: 120, color: Colors.black26));
    }
    if (_pdvLogoPath.startsWith('data:image')) {
      final base64Data = _pdvLogoPath.contains(',')
          ? _pdvLogoPath.split(',').last
          : _pdvLogoPath;
      try {
        return Image.memory(base64Decode(base64Data),
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Icon(Icons.broken_image,
                size: 120, color: Colors.black26));
      } catch (_) {
        return const Icon(Icons.broken_image, size: 120, color: Colors.black26);
      }
    }
    if (kIsWeb)
      return const Icon(Icons.broken_image, size: 120, color: Colors.black26);
    final file = File(_pdvLogoPath);
    if (!file.existsSync())
      return const Icon(Icons.broken_image, size: 120, color: Colors.black26);
    return Image.file(file, fit: BoxFit.contain);
  }

  Future<void> _carregarProdutosPaginados({bool isLoadMore = false}) async {
    if (!isLoadMore) {
      _currentPage = 1;
      _hasMore = true;
      if (mounted) setState(() => _isLoadingProdutos = true);
    } else {
      if (_isLoadingMore || !_hasMore) return;
      if (mounted) setState(() => _isLoadingMore = true);
      _currentPage++;
    }

    try {
      final novos =
          await _serviceProdutos.fetchProdutos(page: _currentPage, limit: 10);

      if (mounted) {
        setState(() {
          if (isLoadMore) {
            _produtos.addAll(novos);
          } else {
            _produtos = novos;
          }
          _hasMore = novos.length >= 10;
          _isLoadingProdutos = false;
          _isLoadingMore = false;
        });
        if (!isLoadMore && _produtosScrollController.hasClients) {
          _produtosScrollController.jumpTo(0);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (!isLoadMore) _produtos = [];
          _isLoadingProdutos = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  Future<void> _realizarBuscaProfunda(String termo,
      {bool isScannerSubmit = false}) async {
    _searchToken++;
    final currentToken = _searchToken;

    setState(() {
      _isLoadingProdutos = true;
      _produtos = [];
      _hasMore = false;
    });

    final termoUpper = termo.toUpperCase();
    int page = 1;
    List<Produtos> resultados = [];

    try {
      // 1. PRIORIDADE MÁXIMA: Quando submetido via Scanner ou Enter, verifica se é código de barras de GRADE específica
      if (isScannerSubmit) {
        final gradeData = await _gradeService.buscarPorCodbarra(termo);
        if (gradeData != null &&
            gradeData['grade'] != null &&
            gradeData['produto'] != null) {
          if (currentToken == _searchToken && mounted) {
            final grade = GradeProduto.fromMap(gradeData['grade']);
            final prod = Produtos.fromJson(gradeData['produto']);
            await _adicionarGradeDireta(prod, grade, termo);
            if (!mounted) return;
            _buscaController.clear();
            await _carregarProdutosPaginados(isLoadMore: false);
            return;
          }
        }
      }

      final response = await _serviceProdutos.fetchProdutos(
          page: page, limit: 10, busca: termoUpper);
      resultados.addAll(response);

      if (currentToken == _searchToken && mounted) {
        if (isScannerSubmit) {
          // Verifica se algum resultado da busca trouxe correspondência exata de código de barras de grade
          Produtos? matchGradeProd;
          for (final p in resultados) {
            if (p.graCodbarraMatch != null &&
                p.graCodbarraMatch!.toUpperCase() == termoUpper) {
              matchGradeProd = p;
              break;
            }
          }

          if (matchGradeProd != null) {
            final gradeData = await _gradeService.buscarPorCodbarra(termo);
            if (gradeData != null && gradeData['grade'] != null) {
              final grade = GradeProduto.fromMap(gradeData['grade']);
              await _adicionarGradeDireta(matchGradeProd, grade, termo);
              if (!mounted) return;
              _buscaController.clear();
              await _carregarProdutosPaginados(isLoadMore: false);
              return;
            }
          }

          // Busca exata pelo código do produto ou código de barras do produto principal
          final exatos = resultados
              .where((p) =>
                  p.codigo.toString() == termo ||
                  p.codbarra.toUpperCase() == termoUpper)
              .toList();

          if (exatos.length == 1) {
            final prod = exatos.first;
            if (prod.grade > 0) {
              // Produto possui grade, mas a busca foi pelo código/barcode geral do produto -> Abre seletor como fallback
              setState(() {
                _produtos = resultados;
                _isLoadingProdutos = false;
              });
              await _abrirSeletorGradeParaProduto(prod);
              _buscaController.clear();
              await _carregarProdutosPaginados(isLoadMore: false);
            } else {
              // Produto não tem grade -> Insere direto
              await _adicionarProdutoEscaneado(prod);
              if (!mounted) return;
              _buscaController.clear();
              await _carregarProdutosPaginados(isLoadMore: false);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                      'Item "${prod.nome}" adicionado ao carrinho.',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.white)),
                  backgroundColor: Colors.green[800],
                ),
              );
            }
          } else if (exatos.isEmpty && resultados.length == 1) {
            final prod = resultados.first;
            if (prod.grade > 0) {
              final gradeData = await _gradeService.buscarPorCodbarra(termo);
              if (gradeData != null && gradeData['grade'] != null) {
                final grade = GradeProduto.fromMap(gradeData['grade']);
                await _adicionarGradeDireta(prod, grade, termo);
                if (!mounted) return;
                _buscaController.clear();
                await _carregarProdutosPaginados(isLoadMore: false);
                return;
              } else {
                setState(() {
                  _produtos = resultados;
                  _isLoadingProdutos = false;
                });
                await _abrirSeletorGradeParaProduto(prod);
                _buscaController.clear();
                await _carregarProdutosPaginados(isLoadMore: false);
                return;
              }
            } else {
              await _adicionarProdutoEscaneado(prod);
              if (!mounted) return;
              _buscaController.clear();
              await _carregarProdutosPaginados(isLoadMore: false);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                      'Item "${prod.nome}" adicionado ao carrinho.',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.white)),
                  backgroundColor: Colors.green[800],
                ),
              );
            }
          } else if (exatos.isEmpty && resultados.isEmpty) {
            await _notificarLeituraNaoResolvida(
                'Nenhum produto ou grade encontrado para a busca.');
            setState(() {
              _produtos = [];
              _isLoadingProdutos = false;
            });
          } else if (exatos.isEmpty && resultados.isNotEmpty) {
            setState(() {
              _produtos = resultados;
              _isLoadingProdutos = false;
            });
          } else {
            await _notificarLeituraNaoResolvida(
                'Mais de um produto exato encontrado.');
            setState(() {
              _produtos = resultados;
              _isLoadingProdutos = false;
            });
          }
        } else {
          setState(() {
            _produtos = resultados;
            _isLoadingProdutos = false;
          });
        }
      }
    } catch (e) {
      if (currentToken == _searchToken && mounted) {
        setState(() => _isLoadingProdutos = false);
        _erroMensagem = 'Erro na busca: $e';
      }
    }
  }

  void _onBuscaChanged(String texto) {
    _buscaDebounce?.cancel();
    _buscaDebounce = Timer(const Duration(milliseconds: 600), () {
      final termo = _buscaController.text.trim();
      if (termo.isNotEmpty) {
        _realizarBuscaProfunda(termo, isScannerSubmit: false);
      } else {
        _carregarProdutosPaginados(isLoadMore: false);
      }
    });
  }

  void _onScannerSubmit(String texto) {
    _buscaDebounce?.cancel();
    final termo = texto.trim();
    if (termo.isNotEmpty) {
      _realizarBuscaProfunda(termo, isScannerSubmit: true);
    } else {
      _carregarProdutosPaginados(isLoadMore: false);
    }
  }

  void _limparBusca() {
    _buscaController.clear();
    _carregarProdutosPaginados(isLoadMore: false);
    _focarBusca();
  }

  Future<void> _adicionarGradeDireta(
      Produtos produto, GradeProduto grade, String codBarra) async {
    final comandaController =
        Provider.of<ComandaController>(context, listen: false);
    final usuarioController =
        Provider.of<UsuarioController>(context, listen: false);

    final funcaoUpper = usuarioController.usuarioLogado.categoria.toUpperCase();
    if (funcaoUpper == 'VENDEDOR' ||
        funcaoUpper == 'PISTA' ||
        funcaoUpper == 'VENDEDOR DE PISTA' ||
        funcaoUpper == 'VENDEDOR PISTA') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Seu perfil de Vendedor de Pista permite apenas cadastrar cliente e realizar Pré-Venda (F5). A inclusão de produtos deve ser efetuada no Caixa.',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          backgroundColor: Colors.orange[900],
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    comandaController.adicionaItem(
      Produtos(
        codigo: produto.codigo,
        nome: '${produto.nome} [${grade.tamanho}]',
        codbarra: codBarra.isNotEmpty
            ? codBarra
            : (grade.codbarra.isNotEmpty ? grade.codbarra : produto.codbarra),
        valor: grade.valor > 0 ? grade.valor : produto.valor,
        categoria: produto.categoria,
        grade: grade.codigo,
        grupo: produto.grupo,
        g1_nome: produto.g1_nome,
        valors: produto.valors,
        valorv_prazo: grade.valorPrazo > 0 ? grade.valorPrazo : produto.valorv_prazo,
        valor_dinheiro:
            grade.valorDinheiro > 0 ? grade.valorDinheiro : produto.valor_dinheiro,
      ),
      '',
      gradeProduto: grade,
      quantidade: 1.0,
      usuario: usuarioController.usuarioLogado.codigo,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Grade [${grade.tamanho}] de "${produto.nome}" adicionada ao carrinho.',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Colors.green[800],
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _abrirSeletorGradeParaProduto(Produtos produto) async {
    final gradeList = await _serviceProdutos.fetchGradesProduto(produto.codigo);
    final itensList = ValueNotifier<List<ItensGrade>>([
      ItensGrade(
        produto: produto.codigo,
        nome: produto.nome,
        quantidade: 1,
        grade: gradeList,
      )
    ]);

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) => WidgetGradeProduto(
        itensList: itensList,
        categoria: produto.categoria,
        produto: produto,
      ),
    );
  }

  Future<void> _adicionarProdutoEscaneado(Produtos produto) async {
    final comandaController =
        Provider.of<ComandaController>(context, listen: false);
    final usuarioController =
        Provider.of<UsuarioController>(context, listen: false);

    final funcaoUpper = usuarioController.usuarioLogado.categoria.toUpperCase();
    if (funcaoUpper == 'VENDEDOR' ||
        funcaoUpper == 'PISTA' ||
        funcaoUpper == 'VENDEDOR DE PISTA' ||
        funcaoUpper == 'VENDEDOR PISTA') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Seu perfil de Vendedor de Pista permite apenas cadastrar cliente e realizar Pré-Venda (F5). A inclusão de produtos deve ser efetuada no Caixa.',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          backgroundColor: Colors.orange[900],
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    if (produto.grade > 0) {
      await _abrirSeletorGradeParaProduto(produto);
      return;
    }

    comandaController.adicionaItem(
      produto,
      '',
      usuario: usuarioController.usuarioLogado.codigo,
    );
  }

  Future<void> _notificarLeituraNaoResolvida(String mensagem) async {
    await SystemSound.play(SystemSoundType.alert);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(mensagem,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.white)),
          backgroundColor: Colors.orange[800]),
    );
  }

  Future<void> _realizarPedido(ComandaController controller) async {
    String? erroValidacao = _validarItensComValorZerado(controller.itens);
    if (erroValidacao != null) {
      await _exibirAvisoValorZerado(erroValidacao);
      return;
    }

    setState(() => _isEnviandoPedido = true);

    try {
      bool usarMesas = ConfigController.instance.useTables.value;
      int? mesaDoPedido = usarMesas ? widget.mesaId : null;

      if (usarMesas && mesaDoPedido != null) {
        Mesa novaMesa = Mesa(
          codigo: mesaDoPedido,
          nome: "Mesa / Carrinho ${mesaDoPedido.toString().padLeft(2, '0')}",
          estado: 'O',
        );

        bool mesaSalva = await _mesaService.salvarMesa(novaMesa);
        if (!mesaSalva) {
          print(
              "Aviso: Falha ao garantir a criação/atualização da mesa no banco.");
        }
      }

      bool sucesso = await controller.insereComanda(mesaDoPedido);

      if (sucesso) {
        _codigoVendaSalvaCarregada = null;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: const Text('Venda guardada temporariamente com sucesso!',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white)),
              backgroundColor: Colors.green[800]),
        );

        if (mounted && usarMesas && widget.onVoltarMesas != null) {
          widget.onVoltarMesas!();
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: const Text('Erro ao guardar a venda no servidor.',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white)),
              backgroundColor: Colors.red[800]),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Erro ao realizar operação: $e',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.white)),
            backgroundColor: Colors.red[800]),
      );
    } finally {
      if (mounted) setState(() => _isEnviandoPedido = false);
    }
  }

  Future<void> _irParaPagamento(ComandaController controller) async {
    final usuarioController =
        Provider.of<UsuarioController>(context, listen: false);
    final usuarioLogado = usuarioController.usuarioLogado;
    final funcaoUpper = usuarioLogado.categoria.toUpperCase();

    if (funcaoUpper == 'VENDEDOR' ||
        funcaoUpper == 'PISTA' ||
        funcaoUpper == 'VENDEDOR DE PISTA') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Seu perfil de Vendedor de Pista permite registrar o cliente e realizar a Pré-Venda (F5 Salvar Venda). O pagamento é efetuado no Caixa.',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          backgroundColor: Colors.orange[900],
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    String? erroValidacao = _validarItensComValorZerado(controller.itens);
    if (erroValidacao != null) {
      await _exibirAvisoValorZerado(erroValidacao);
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentModePage(
          valorPagamento: controller.valorComanda,
          mesaId: widget.mesaId,
          cliente: _clienteVinculadoGlobal ?? Cliente.consumidorPadrao,
          vendaSalvaCodigo: _codigoVendaSalvaCarregada,
        ),
      ),
    );
  }

  String? _validarItensComValorZerado(List<Itens> itens) {
    for (var item in itens) {
      double valorBaseUnitario = item.valor ?? 0;
      double valorAdicionaisUnitario = 0;

      if (item.complementos != null) {
        for (var comp in item.complementos!) {
          valorAdicionaisUnitario += (comp.valor * comp.quantidade);
        }
      }

      if (item.opcoesNiveis != null) {
        for (var op in item.opcoesNiveis!) {
          valorAdicionaisUnitario += (op.valorAdicional * op.quantidade);
        }
      }

      double valorTotalUnitario = valorBaseUnitario + valorAdicionaisUnitario;

      if (valorTotalUnitario <= 0) {
        return 'O item "${item.nome}" tem valor zerado ou inválido. Verifique o preço do produto.';
      }
    }
    return null;
  }

  Future<void> _exibirAvisoValorZerado(String mensagem) async {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          "Atenção - Valor Inválido",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
        ),
        content: Text(mensagem, style: const TextStyle(fontSize: 16)),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("OK",
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmarExclusao(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text("Remover Item",
                style: TextStyle(fontWeight: FontWeight.bold)),
            content: const Text(
                "Tem certeza que deseja remover este item do carrinho?",
                style: TextStyle(fontSize: 16)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text("CANCELAR",
                    style: TextStyle(
                        color: Colors.grey[800], fontWeight: FontWeight.bold)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[700],
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text("REMOVER",
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _removerItem(Itens item, ComandaController controller) async {
    final autorizou = await AuthPermissionDialog.checkPermission(
      context,
      'PERM_CANCELAR_ITEM',
    );
    if (!autorizou) return;

    controller.removeItemCarrinho(item);
    if (controller.isEmpty) {
      setState(() {
        _codigoVendaSalvaCarregada = null;
      });
    }

    if (item.codigo != null && item.codigo! < 1000000000000) {
      try {
        await controller.deletarItemComanda(item.codigo!);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: const Text('Item removido do sistema.',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white)),
              backgroundColor: Colors.orange[800]),
        );
      } catch (e) {
        print("Falha ao deletar no servidor: $e");
      }
    }
  }

  Future<void> _exibirModalEdicaoItem(
      Itens item, ComandaController controller) async {
    // Por segurança e prevenção de fraudes no caixa, a edição manual de quantidade foi desativada.
    // Se o produto possuir grade, ao clicar abrimos a modal para permitir a troca da opção da grade.
    final bool possuiGrade = (item.grade != null && item.grade! > 0) ||
        (item.nome != null && item.nome!.contains('['));

    if (possuiGrade) {
      final produtoBase = Produtos(
        codigo: item.produto ?? 0,
        nome: (item.nome ?? '').replaceAll(RegExp(r'\s*\[.*?\]'), ''),
        codbarra: '',
        valor: item.valor ?? 0.0,
        categoria: 0,
        grade: item.grade ?? 1,
        grupo: 0,
        g1_nome: '',
      );

      final itensList = ValueNotifier<List<ItensGrade>>([]);

      await showDialog(
        context: context,
        builder: (context) => WidgetGradeProduto(
          produto: produtoBase,
          categoria: 0,
          itensList: itensList,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Edição de quantidade desativada por segurança do caixa. Para remover o item, utilize o deslizamento ou botão de exclusão com senha.',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: Colors.grey.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  List<Map<String, dynamic>> _getExtrasOrdenados(Itens item) {
    List<Map<String, dynamic>> extras = [];

    if (item.complementos != null) {
      for (var c in item.complementos!) {
        extras.add({
          'nome': c.nome,
          'qtd': c.quantidade,
          'valor': c.valor * (c.quantidade == 0 ? 1 : c.quantidade),
          'tipo': 'complemento'
        });
      }
    }
    if (item.opcoesNiveis != null) {
      for (var op in item.opcoesNiveis!) {
        extras.add({
          'nome': op.nome,
          'qtd': op.quantidade,
          'valor': op.valorAdicional * (op.quantidade == 0 ? 1 : op.quantidade),
          'tipo': 'opcao'
        });
      }
    }
    final prioridades = [
      'TAMANHO',
      'TAM',
      'UNIDADE',
      'UN',
      'UNID',
      'PEQUENO',
      'MEDIO',
      'MÉDIO',
      'GRANDE',
      'GIGANTE',
      'FAMILIA',
      ' P ',
      ' M ',
      ' G ',
      ' GG ',
      '(P)',
      '(M)',
      '(G)',
      '(GG)',
      ' P',
      ' M',
      ' G',
      ' GG'
    ];
    bool isPrioridade(String nome) {
      String n = nome.toUpperCase();
      if (['P', 'M', 'G', 'GG'].contains(n.trim())) return true;
      for (var p in prioridades) {
        if (n.contains(p)) return true;
      }
      return false;
    }

    extras.sort((a, b) {
      bool aPri = isPrioridade(a['nome'] ?? '');
      bool bPri = isPrioridade(b['nome'] ?? '');
      if (aPri && !bPri) return -1;
      if (!aPri && bPri) return 1;
      return 0;
    });

    return extras;
  }

  Widget _buildCustomHeader() {
    final isMesaOcupada = widget.estadoMesa == 'O';
    final isCompact = MediaQuery.sizeOf(context).width < 850;
    final tituloStr = widget.mesaId != null
        ? "Em Espera ${widget.mesaId.toString().padLeft(2, '0')}"
        : "Caixa Livre";

    Widget buildTabelaPreco() {
      return Consumer<ComandaController>(
        builder: (context, comandaCtrl, _) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade300, width: 1.2),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: comandaCtrl.tabelaPreco,
                icon: Icon(Icons.price_change, color: _primaryColor, size: 18),
                onChanged: (String? novoVal) {
                  if (novoVal != null) {
                    comandaCtrl.alterarTabelaPreco(novoVal);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Tabela de preço alterada para: ' +
                              (novoVal == 'dinheiro'
                                  ? 'Dinheiro'
                                  : novoVal == 'prazo'
                                      ? 'A Prazo'
                                      : 'A Vista'),
                        ),
                        backgroundColor: Colors.blue.shade800,
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  }
                },
                items: const [
                  DropdownMenuItem(
                    value: 'dinheiro',
                    child: Text("Preço Dinheiro",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87)),
                  ),
                  DropdownMenuItem(
                    value: 'vista',
                    child: Text("Preço A Vista",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87)),
                  ),
                  DropdownMenuItem(
                    value: 'prazo',
                    child: Text("Preço A Prazo",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87)),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    Widget buildVendedor() {
      return InkWell(
        onTap: _trocarVendedor,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade300, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.person_pin_rounded, color: _primaryColor, size: 18),
              const SizedBox(width: 6),
              Text(
                'Vendedor: ${_vendedorNome.isNotEmpty ? _vendedorNome : "Logado"}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.edit_outlined, size: 14, color: Colors.grey),
            ],
          ),
        ),
      );
    }

    if (isCompact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade300, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                widget.mesaId != null
                    ? IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.black87, size: 24),
                        tooltip: 'Voltar',
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          if (widget.onVoltarMesas != null) widget.onVoltarMesas!();
                        },
                      )
                    : IconButton(
                        icon: const Icon(Icons.menu, color: Colors.black87, size: 24),
                        tooltip: 'Menu',
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          if (widget.onOpenDrawer != null) {
                            widget.onOpenDrawer!();
                          } else {
                            try {
                              Scaffold.of(context).openDrawer();
                            } catch (_) {}
                          }
                        },
                      ),
                const SizedBox(width: 4),
                Icon(
                  widget.mesaId != null ? Icons.shopping_cart : Icons.point_of_sale,
                  color: _primaryColor,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tituloStr,
                    style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w900, fontSize: 16),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.refresh, color: Colors.grey[800], size: 22),
                  tooltip: 'Atualizar',
                  onPressed: _carregarDadosIniciais,
                ),
              ],
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  buildTabelaPreco(),
                  const SizedBox(width: 8),
                  buildVendedor(),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          widget.mesaId != null
              ? IconButton(
                  icon: const Icon(Icons.arrow_back,
                      color: Colors.black87, size: 28),
                  tooltip: 'Voltar (Sair da Venda)',
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    if (widget.onVoltarMesas != null) widget.onVoltarMesas!();
                  },
                )
              : IconButton(
                  icon: const Icon(Icons.menu, color: Colors.black87, size: 28),
                  tooltip: 'Menu Principal',
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    if (widget.onOpenDrawer != null) {
                      widget.onOpenDrawer!();
                    } else {
                      try {
                        Scaffold.of(context).openDrawer();
                      } catch (_) {}
                    }
                  },
                ),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              children: [
                Icon(
                    widget.mesaId != null
                        ? Icons.shopping_cart
                        : Icons.point_of_sale,
                    color: Colors.black87,
                    size: 26),
                const SizedBox(width: 12),
                Text(
                  tituloStr,
                  style: const TextStyle(
                      color: Colors.black87,
                      fontWeight: FontWeight.w900,
                      fontSize: 20),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (isMesaOcupada)
            Container(
              margin: const EdgeInsets.only(right: 8.0),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                border: Border.all(color: Colors.blue.shade200),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextButton.icon(
                icon: _isConsultandoComanda
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(Icons.sync_alt, color: Colors.blue[800], size: 20),
                label: Text("Sincronizar",
                    style: TextStyle(
                        color: Colors.blue[800],
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
                style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 14)),
                onPressed:
                    _isConsultandoComanda ? null : _consultarComandaDaMesa,
              ),
            ),
          buildTabelaPreco(),
          const SizedBox(width: 8),
          buildVendedor(),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.grey[800], size: 28),
            tooltip: 'Atualizar',
            onPressed: _carregarDadosIniciais,
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogoAreaSemCategoria() {
    if (_erroMensagem != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off, size: 80, color: Colors.black54),
            const SizedBox(height: 16),
            Text(_erroMensagem!,
                style: const TextStyle(
                    color: Colors.black87,
                    fontWeight: FontWeight.bold,
                    fontSize: 18)),
            const SizedBox(height: 24),
            ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black87,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 14)),
                onPressed: _carregarDadosIniciais,
                child: const Text("Tentar Novamente",
                    style: TextStyle(fontWeight: FontWeight.bold)))
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: _isLoadingProdutos
          ? Center(
              child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(color: Colors.black87),
                const SizedBox(height: 16),
                if (_isBuscaAtiva)
                  const Text('A pesquisar na base de dados...',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.black54))
              ],
            ))
          : _produtos.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Opacity(
                          opacity: 0.2,
                          child: SizedBox(height: 200, child: _buildPdvLogo())),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 30, vertical: 16),
                        decoration: BoxDecoration(
                            color: Colors.grey[800],
                            borderRadius: BorderRadius.circular(30)),
                        child: Text(
                          _isBuscaAtiva
                              ? "Nenhum produto encontrado"
                              : "Nenhum produto cadastrado",
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (!_isBuscaAtiva)
                            Row(
                              children: [
                                const Icon(Icons.star_rounded,
                                    color: Colors.amber, size: 20),
                                const SizedBox(width: 6),
                                Text(
                                  "Top Produtos Mais Vendidos",
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey[800],
                                  ),
                                ),
                              ],
                            )
                          else
                            const SizedBox(),
                          // Seletor Grade / Lista com preferência salva
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            padding: const EdgeInsets.all(2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap: () => _salvarPreferenciaModoVisualizacao(true),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: _modoGrade ? Colors.white : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: _modoGrade
                                          ? [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 4)]
                                          : null,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.grid_view_rounded,
                                            size: 16,
                                            color: _modoGrade ? Colors.black87 : Colors.grey.shade600),
                                        const SizedBox(width: 4),
                                        Text(
                                          "Grade",
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: _modoGrade ? FontWeight.bold : FontWeight.w600,
                                            color: _modoGrade ? Colors.black87 : Colors.grey.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: () => _salvarPreferenciaModoVisualizacao(false),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: !_modoGrade ? Colors.white : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: !_modoGrade
                                          ? [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 4)]
                                          : null,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.view_list_rounded,
                                            size: 16,
                                            color: !_modoGrade ? Colors.black87 : Colors.grey.shade600),
                                        const SizedBox(width: 4),
                                        Text(
                                          "Lista",
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: !_modoGrade ? FontWeight.bold : FontWeight.w600,
                                            color: !_modoGrade ? Colors.black87 : Colors.grey.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Scrollbar(
                        controller: _produtosScrollController,
                        thumbVisibility: true,
                        radius: const Radius.circular(8),
                        child: _modoGrade
                            ? GridView.builder(
                                controller: _produtosScrollController,
                                padding: const EdgeInsets.all(8),
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 220,
                                  childAspectRatio: 0.75,
                                  crossAxisSpacing: 16,
                                  mainAxisSpacing: 16,
                                ),
                                itemCount: _produtos.length +
                                    (_hasMore && _produtos.isNotEmpty ? 1 : 0),
                                itemBuilder: (context, index) {
                                  if (index == _produtos.length) {
                                    return const Center(
                                        child: CircularProgressIndicator(
                                            color: Colors.black87));
                                  }
                                  return ProdutoItem(
                                    produto: _produtos[index],
                                    categoria: _produtos[index].categoria,
                                  );
                                },
                              )
                            : ListView.builder(
                                controller: _produtosScrollController,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 8),
                                itemCount: _produtos.length +
                                    (_hasMore && _produtos.isNotEmpty ? 1 : 0),
                                itemBuilder: (context, index) {
                                  if (index == _produtos.length) {
                                    return const Center(
                                      child: Padding(
                                        padding: EdgeInsets.all(16.0),
                                        child: CircularProgressIndicator(
                                            color: Colors.black87),
                                      ),
                                    );
                                  }
                                  return _buildProdutoListItem(
                                    _produtos[index],
                                    Provider.of<ComandaController>(context,
                                        listen: false),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Future<void> _adicionarProdutoAoCarrinho(
      Produtos produto, ComandaController comandaController) async {
    final usuarioController =
        Provider.of<UsuarioController>(context, listen: false);

    if (produto.grade > 0) {
      await _abrirSeletorGradeParaProduto(produto);
    } else {
      comandaController.adicionaItem(
        produto,
        '',
        usuario: usuarioController.usuarioLogado.codigo,
      );
    }
  }

  Widget _buildProdutoListItem(
      Produtos produto, ComandaController comandaController) {
    final formatPreco = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    final qtdNoCarrinho = comandaController.getQuantidade(produto.codigo);

    final tabela = comandaController.tabelaPreco;
    double precoExibido = produto.valor;
    if (tabela == 'dinheiro' && produto.valor_dinheiro > 0) {
      precoExibido = produto.valor_dinheiro;
    } else if (tabela == 'prazo' && produto.valorv_prazo > 0) {
      precoExibido = produto.valorv_prazo;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: qtdNoCarrinho > 0
              ? _primaryColor.withOpacity(0.5)
              : Colors.grey.shade200,
          width: qtdNoCarrinho > 0 ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _adicionarProdutoAoCarrinho(produto, comandaController),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.shopping_bag_outlined,
                          color: _primaryColor, size: 22),
                    ),
                    if (qtdNoCarrinho > 0)
                      Positioned(
                        right: -4,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.green.shade700,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            qtdNoCarrinho % 1 == 0
                                ? qtdNoCarrinho.toInt().toString()
                                : qtdNoCarrinho.toStringAsFixed(1),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        produto.nome,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            'Cód: ${produto.codigo}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          if (produto.codbarra != null &&
                              produto.codbarra!.isNotEmpty) ...[
                            Text(' · ',
                                style: TextStyle(
                                    color: Colors.grey.shade400, fontSize: 11)),
                            Flexible(
                              child: Text(
                                produto.codbarra!,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          if (produto.grade > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: Colors.blue.shade200),
                              ),
                              child: Text(
                                'Grade',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatPreco.format(precoExibido),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.green.shade800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.green.shade300),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add,
                              size: 14, color: Colors.green.shade800),
                          const SizedBox(width: 2),
                          Text(
                            "Adicionar",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade800,
                            ),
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
    );
  }

  Widget _buildComandaItem(Itens item, ComandaController controller) {
    double valorBaseUnitario = item.valor ?? 0;
    double valorAdicionaisUnitario = 0;

    if (item.complementos != null) {
      for (var comp in item.complementos!) {
        valorAdicionaisUnitario += (comp.valor * comp.quantidade);
      }
    }
    if (item.opcoesNiveis != null) {
      for (var op in item.opcoesNiveis!) {
        valorAdicionaisUnitario += (op.valorAdicional * op.quantidade);
      }
    }

    double valorTotalLinha =
        (valorBaseUnitario + valorAdicionaisUnitario) * (item.quantidade ?? 1);
    List<Map<String, dynamic>> extrasExibicao = _getExtrasOrdenados(item);

    return Dismissible(
      key: Key("item_${item.codigo}_${DateTime.now().millisecondsSinceEpoch}"),
      direction: DismissDirection.endToStart,
      background: Container(
          color: Colors.red[100],
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          child: Icon(Icons.delete, color: Colors.red[800], size: 24)),
      confirmDismiss: (direction) async {
        return await _confirmarExclusao(context);
      },
      onDismissed: (_) => _removerItem(item, controller),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade300, width: 1),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 3,
                  offset: const Offset(0, 1))
            ]),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _exibirModalEdicaoItem(item, controller),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        item.nome ?? 'Produto',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: Colors.black87),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        bool confirmar = await _confirmarExclusao(context);
                        if (confirmar) _removerItem(item, controller);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                            color: Colors.red.shade50, shape: BoxShape.circle),
                        child: Icon(Icons.close,
                            color: Colors.red.shade700, size: 16),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: Colors.grey.shade300, width: 0.8)),
                      child: Text(
                          "${item.quantidade}x  ${_formatMoeda.format(valorBaseUnitario)}",
                          style: TextStyle(
                              color: Colors.grey[800],
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                    ),
                    Text(_formatMoeda.format(valorTotalLinha),
                        style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: Colors.black87)),
                  ],
                ),
                if (extrasExibicao.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.amber.shade200)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: extrasExibicao
                          .map((extra) => Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        "+ ${extra['nome']} (${extra['qtd']}x)",
                                        style: TextStyle(
                                            color: Colors.amber.shade900,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                        "${_formatMoeda.format(extra['valor'])}",
                                        style: TextStyle(
                                            color: Colors.amber.shade900,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                if (item.obs != null && item.obs!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.speaker_notes,
                            size: 13, color: Colors.blue.shade700),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(item.obs!,
                              style: TextStyle(
                                  color: Colors.blue.shade800,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  fontStyle: FontStyle.italic)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComandaSidebar({bool isCompact = false}) {
    Color headerTextColor = _getTextColorForBackground(_primaryColor);

    return Consumer<ComandaController>(
      builder: (context, controller, _) {
        double totalItens = controller.itens
            .fold(0, (sum, item) => sum + (item.quantidade ?? 0));
        bool usarMesas = ConfigController.instance.useTables.value;
        bool mesaOcupada = widget.estadoMesa == 'O';

        return Container(
          width: isCompact ? double.infinity : 420,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(isCompact ? 0 : 20),
            border: isCompact
                ? null
                : Border.all(color: Colors.grey.shade300, width: 1.5),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4))
            ],
          ),
          child: Column(
            children: [
              // CABEÇALHO COMPACTO E ELEGANTE DO CARRINHO
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: _primaryColor,
                  borderRadius: BorderRadius.vertical(
                      top: Radius.circular(isCompact ? 0 : 18)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.shopping_bag_outlined,
                        color: headerTextColor, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Carrinho de Produtos',
                            style: TextStyle(
                              color: headerTextColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            '${controller.itens.length} ${controller.itens.length == 1 ? "item" : "itens"} • Total: ${totalItens % 1 == 0 ? totalItens.toInt() : totalItens.toStringAsFixed(1)} un',
                            style: TextStyle(
                              color: headerTextColor.withOpacity(0.85),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: SizedBox(
                            width: 24,
                            height: 24,
                            child: Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.center,
                              children: [
                                _isBuscandoVendaPendente
                                    ? SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: headerTextColor))
                                    : Icon(Icons.folder_open,
                                        color: headerTextColor, size: 20),
                                if (_vendasSalvasQuantidade > 0)
                                  Positioned(
                                    right: -4,
                                    top: -4,
                                    child: Container(
                                      constraints: const BoxConstraints(
                                          minWidth: 16, minHeight: 16),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.red[700],
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: _primaryColor, width: 1),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        _vendasSalvasQuantidade > 99
                                            ? '99+'
                                            : _vendasSalvasQuantidade
                                                .toString(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900,
                                          height: 1,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          tooltip:
                              'Buscar venda salva (F6) - $_vendasSalvasQuantidade salva(s)',
                          onPressed: _isBuscandoVendaPendente
                              ? null
                              : _buscarVendaPendente,
                          style: IconButton.styleFrom(
                              backgroundColor:
                                  headerTextColor.withOpacity(0.18),
                              padding: const EdgeInsets.all(6)),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          icon: _isSalvandoVendaPendente
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: headerTextColor))
                              : Icon(Icons.save,
                                  color: headerTextColor, size: 20),
                          tooltip: 'Salvar pré-venda / venda (F5)',
                          onPressed: _isSalvandoVendaPendente
                              ? null
                              : _salvarVendaPendente,
                          style: IconButton.styleFrom(
                              backgroundColor:
                                  headerTextColor.withOpacity(0.18),
                              padding: const EdgeInsets.all(6)),
                        ),
                        if (controller.itens.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          IconButton(
                            icon: Icon(Icons.delete_sweep,
                                color: headerTextColor, size: 20),
                            tooltip: 'Cancelar Venda / Limpar (F4)',
                            onPressed: () =>
                                _confirmarLimparCarrinho(controller),
                            style: IconButton.styleFrom(
                                backgroundColor:
                                    headerTextColor.withOpacity(0.18),
                                padding: const EdgeInsets.all(6)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              // ÁREA DE VINCULAÇÃO DE CLIENTE (COMPACTA)
              Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      border: Border(
                          bottom: BorderSide(
                              color: Colors.grey.shade300, width: 1))),
                  child: _clienteVinculadoGlobal == null
                      ? Row(
                          children: [
                            Expanded(
                              flex: 6,
                              child: InkWell(
                                onTap: _selecionarCliente,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 6, horizontal: 8),
                                  decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: Colors.grey.shade300,
                                          width: 1)),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: const [
                                      Icon(Icons.person_search_rounded,
                                          color: Colors.black87, size: 16),
                                      SizedBox(width: 4),
                                      Text("Vincular (F3)",
                                          style: TextStyle(
                                              color: Colors.black87,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              flex: 5,
                              child: InkWell(
                                onTap: _abrirCadastroRapidoCliente,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 6, horizontal: 8),
                                  decoration: BoxDecoration(
                                      color: _primaryColor.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: _primaryColor.withOpacity(0.4),
                                          width: 1)),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.person_add_alt_1_rounded,
                                          color: _primaryColor, size: 16),
                                      const SizedBox(width: 4),
                                      Text("+ Novo (F2)",
                                          style: TextStyle(
                                              color: _primaryColor,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                              Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(children: [
                                      Icon(Icons.person,
                                          color: _primaryColor, size: 16),
                                      const SizedBox(width: 6),
                                      Text("Cliente:",
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.grey.shade700)),
                                      const SizedBox(width: 4),
                                      Text(_clienteVinculadoGlobal!.nome,
                                          style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black87)),
                                    ]),
                                    InkWell(
                                      onTap: () => setState(
                                          () => _clienteVinculadoGlobal = null),
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: BoxDecoration(
                                            color: Colors.red.shade50,
                                            shape: BoxShape.circle),
                                        child: Icon(Icons.close,
                                            color: Colors.red.shade700,
                                            size: 14),
                                      ),
                                    )
                                  ]),
                            ])),

              // LISTAGEM DE PRODUTOS EXPANDIDA (MÁXIMO ESPAÇO)
              Expanded(
                child: controller.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_shopping_cart,
                                size: 56, color: Colors.grey[300]),
                            const SizedBox(height: 12),
                            Text("O Carrinho está vazio",
                                style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold))
                          ],
                        ),
                      )
                    : Scrollbar(
                        controller: _comandaScrollController,
                        thumbVisibility: true,
                        child: ListView.builder(
                          controller: _comandaScrollController,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: controller.itens.length,
                          itemBuilder: (context, index) => _buildComandaItem(
                              controller.itens[index], controller),
                        ),
                      ),
              ),

              // RODAPÉ COMPACTO COM TOTAL E BOTÃO PAGAR
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                      top: BorderSide(color: Colors.grey.shade300, width: 1.5)),
                  borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(isCompact ? 0 : 20)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        offset: const Offset(0, -3),
                        blurRadius: 8)
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text("TOTAL A PAGAR",
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Colors.grey[700],
                                    fontSize: 12,
                                    letterSpacing: 1.0)),
                            Text(
                              _formatMoeda.format(controller.valorComanda),
                              style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.black87),
                            )
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            if (usarMesas) ...[
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.blueAccent[700],
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                    ),
                                    onPressed: (controller.isEmpty ||
                                            _isEnviandoPedido)
                                        ? null
                                        : () => _realizarPedido(controller),
                                    icon: _isEnviandoPedido
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 2))
                                        : const Icon(Icons.pause_circle_filled,
                                            size: 20),
                                    label: const Text('EM ESPERA',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13)),
                                  ),
                                ),
                              ),
                              if (mesaOcupada) const SizedBox(width: 10),
                            ],
                            if (controller.isEmpty) ...[
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFC81B1B),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                    ),
                                    onPressed: _isSalvandoVendaPendente
                                        ? null
                                        : _salvarVendaPendente,
                                    icon: _isSalvandoVendaPendente
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 2))
                                        : const Icon(Icons.save_rounded,
                                            size: 20),
                                    label: const Text('SALVAR PRÉ-VENDA (F5)',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13)),
                                  ),
                                ),
                              ),
                            ] else if (!usarMesas || mesaOcupada) ...[
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green[700],
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                    ),
                                    onPressed: () =>
                                        _irParaPagamento(controller),
                                    icon: const Icon(Icons.payments_outlined,
                                        size: 20),
                                    label: const Text('PAGAR (F9)',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15)),
                                  ),
                                ),
                              ),
                            ]
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBuscaHeader() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Consumer<ComandaController>(
        builder: (context, controller, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade400, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: TextField(
                  controller: _buscaController,
                  focusNode: _buscaFocusNode,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search,
                        color: Colors.black87, size: 28),
                    hintText: 'Buscar produto por nome ou código (F3)',
                    hintStyle: TextStyle(
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.normal),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(vertical: 20),
                    suffixIcon: _buscaController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear,
                                color: Colors.black87, size: 28),
                            onPressed: _limparBusca)
                        : null,
                  ),
                  onChanged: (texto) {
                    setState(() {});
                    _onBuscaChanged(texto);
                  },
                  onSubmitted: _onScannerSubmit,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _buildModernBadge('F3 Buscar'),
                  _buildModernBadge('F4 Limpar'),
                  _buildModernBadge('F5 Salvar'),
                  _buildModernBadge('F6 Buscar'),
                  _buildModernBadge('F9 Pagamento',
                      color: Colors.green.shade100,
                      textColor: Colors.green.shade900),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildModernBadge(String text, {Color? color, Color? textColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
          color: color ?? Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade400, width: 1.5)),
      child: Text(text,
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: textColor ?? Colors.black87)),
    );
  }

  Future<void> _abrirComandaMobile() async {
    FocusScope.of(context).unfocus();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return FractionallySizedBox(
          heightFactor: 0.92,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: _buildComandaSidebar(isCompact: true),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 1180;

    return Scaffold(
      backgroundColor: _pdvBackgroundColor,
      body: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.f2):
              _abrirCadastroRapidoCliente,
          const SingleActivator(LogicalKeyboardKey.f3): _focarBusca,
          const SingleActivator(LogicalKeyboardKey.f4): _atalhoLimpar,
          const SingleActivator(LogicalKeyboardKey.f5): _salvarVendaPendente,
          const SingleActivator(LogicalKeyboardKey.f6): _buscarVendaPendente,
          const SingleActivator(LogicalKeyboardKey.f8):
              _atalhoPedidoOuPagamento,
          const SingleActivator(LogicalKeyboardKey.f9): _atalhoPagamento,
        },
        child: Focus(
          autofocus: true,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const TransferenciaCdNotificationBanner(),
                  _buildCustomHeader(),
                  Expanded(
                    child: isCompact
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildBuscaHeader(),
                              Expanded(child: _buildCatalogoAreaSemCategoria()),
                              const SizedBox(height: 16),
                              Consumer<ComandaController>(
                                builder: (context, controller, _) {
                                  return SizedBox(
                                    width: double.infinity,
                                    height: 64,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.black87,
                                        foregroundColor: Colors.white,
                                        elevation: 6,
                                        shadowColor: Colors.black45,
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(16)),
                                      ),
                                      onPressed: _abrirComandaMobile,
                                      icon: const Icon(Icons.receipt_long,
                                          color: Colors.white, size: 28),
                                      label: Text(
                                        'Carrinho: ${controller.itens.length} itens  •  ${_formatMoeda.format(controller.valorComanda)}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 18),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildBuscaHeader(),
                                    Expanded(
                                        child:
                                            _buildCatalogoAreaSemCategoria()),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              _buildComandaSidebar(),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =========================================================================
// WIDGET DE SELEÇÃO DE CLIENTE (MODAL)
// =========================================================================
class _ClienteSelectionDialog extends StatefulWidget {
  final Color primaryColor;
  const _ClienteSelectionDialog({required this.primaryColor});

  @override
  State<_ClienteSelectionDialog> createState() =>
      _ClienteSelectionDialogState();
}

class _ClienteSelectionDialogState extends State<_ClienteSelectionDialog> {
  late Future<List<Cliente>> _futureClientes;
  List<Cliente> _clientesFiltrados = [];
  List<Cliente> _clientesOriginais = [];
  final TextEditingController _searchController = TextEditingController();
  final NumberFormat _money =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  @override
  void initState() {
    super.initState();
    _futureClientes = ClienteService.obterClientes(limit: 99999);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filtrarClientes(String termo) {
    setState(() {
      if (termo.isEmpty) {
        _clientesFiltrados = _clientesOriginais;
      } else {
        final t = termo.toLowerCase().trim();
        _clientesFiltrados = _clientesOriginais
            .where((cliente) =>
                cliente.nome.toLowerCase().contains(t) ||
                cliente.cnpj_cpf.toLowerCase().contains(t) ||
                cliente.fone.toLowerCase().contains(t) ||
                cliente.celular.toLowerCase().contains(t) ||
                cliente.codigo.toString().contains(t))
            .toList();
      }
    });
  }

  Future<void> _abrirCadastroRapido() async {
    final novoCliente = await CadastroRapidoClienteDialog.show(
      context,
      primaryColor: widget.primaryColor,
    );

    if (novoCliente != null && mounted) {
      Navigator.pop(context, novoCliente);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f2): _abrirCadastroRapido,
      },
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.person_search, color: widget.primaryColor, size: 26),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Selecionar Cliente',
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Colors.black87,
                    fontSize: 18),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.primaryColor,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
              label: const Text('+ Novo Cliente (F2)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              onPressed: _abrirCadastroRapido,
            ),
          ],
        ),
        content: SizedBox(
          width: 600,
          height: 500,
          child: FutureBuilder<List<Cliente>>(
            future: _futureClientes,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Center(
                    child:
                        CircularProgressIndicator(color: widget.primaryColor));
              }
              if (snapshot.hasError) {
                return Center(
                    child: Text('Erro: ${snapshot.error}',
                        style: const TextStyle(
                            color: Colors.red, fontWeight: FontWeight.bold)));
              }
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return const Center(
                    child: Text('Nenhum cliente cadastrado.',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black54)));
              }
              if (_clientesOriginais.isEmpty) {
                _clientesOriginais = snapshot.data!;
                _clientesFiltrados = snapshot.data!;
              }
              return Column(
                children: [
                  TextField(
                    controller: _searchController,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.black87),
                    decoration: InputDecoration(
                      hintText: 'Buscar por Nome, CPF ou Telefone...',
                      prefixIcon:
                          const Icon(Icons.search, color: Colors.black87),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                              color: Colors.grey.shade400, width: 1.5)),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                              color: Colors.black87, width: 2)),
                    ),
                    onChanged: _filtrarClientes,
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ListView.separated(
                      itemCount: _clientesFiltrados.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final cli = _clientesFiltrados[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              vertical: 8, horizontal: 12),
                          leading: CircleAvatar(
                            backgroundColor:
                                widget.primaryColor.withOpacity(0.1),
                            child:
                                Icon(Icons.person, color: widget.primaryColor),
                          ),
                          title: Text(cli.nome,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.black87)),
                          subtitle: Text(
                              "${cli.cnpj_cpf.isNotEmpty ? cli.cnpj_cpf : 'Sem CPF/CNPJ'} • Limite Total: ${_money.format(cli.limite)}",
                              style: TextStyle(
                                  color: Colors.grey.shade800,
                                  fontWeight: FontWeight.w600)),
                          onTap: () => Navigator.pop(context, cli),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                    fontSize: 16)),
          )
        ],
      ),
    );
  }
}
