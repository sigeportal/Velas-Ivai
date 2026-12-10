import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Controller/Caixa.Controller.dart';
import 'package:pdv_portal/Controller/Comanda.Controller.dart';
import 'package:pdv_portal/Components/AuthPermissionDialog.dart';
import 'package:pdv_portal/Pages/Categoria_page.dart';
import 'package:pdv_portal/Pages/Clientes_page.dart';
import 'package:pdv_portal/Pages/Config_page.dart';
import 'package:pdv_portal/Pages/Consulta_Produtos_page.dart';
import 'package:pdv_portal/Pages/Dashboard_page.dart';
import 'package:pdv_portal/Pages/Estoque_page.dart';
import 'package:pdv_portal/Pages/Fluxo_Caixa_page.dart';
import 'package:pdv_portal/Pages/PrintersConfigPage.dart';
import 'package:pdv_portal/Pages/Mesas_page.dart';
import 'package:pdv_portal/Pages/RelatoriosVendas_page.dart';
import 'package:pdv_portal/Pages/Relatorios_page.dart';
import 'package:pdv_portal/Pages/RelatoriosNfce_page.dart';
import 'package:pdv_portal/Pages/RelatorioComparativoEstoque_page.dart';
import 'package:pdv_portal/Pages/Nfce_page.dart';
import 'package:pdv_portal/Pages/DavsPendentesNfce_page.dart';
import 'package:pdv_portal/Pages/Permissoes_page.dart';
import 'package:pdv_portal/Pages/RecepcaoTransferencias_page.dart';
import 'package:pdv_portal/Pages/ConfiguracoesFiscais_page.dart';
import 'package:pdv_portal/Pages/PedidosMobile_page.dart';
import 'package:pdv_portal/Components/MenuLateralMobile.dart';
import 'package:pdv_portal/Controller/usuario_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import 'AberturaCaixa_page.dart';
import 'FechamentoCaixa_page.dart';

enum Paginas {
  mesas,
  categorias,
  consultaProdutos,
  clientes,
  estoque,
  fluxoCaixa,
  relatorios,
  relatoriosVendas,
  relatoriosNfce,
  configuracao,
  impressoras,
  nfce,
  davsPendentes,
  dashboard,
  permissoes,
  relatorioComparativoEstoque,
  recepcaoTransferencias,
  configuracoesFiscais,
  pedidosMobile,
}

class PrincipalPage extends StatefulWidget {
  final Paginas paginas;

  const PrincipalPage({Key? key, required this.paginas}) : super(key: key);

  @override
  _PrincipalPageState createState() => _PrincipalPageState();
}

class _PrincipalPageState extends State<PrincipalPage> {
  late int _selectedIndex;
  int? _mesaSelecionada;
  String? _estadoMesaSelecionada;
  bool _useTables = false;
  bool _isCaixaAberto = false;
  bool _isVerificandoCaixa = true; // Controla o loading inicial da verificação

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _carregarConfig();
    _verificarCaixa();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        Provider.of<UsuarioController>(context, listen: false).carregarUsuarioSalvo();
      } catch (_) {}
    });
    _useTables = ConfigController.instance.useTables.value;
    _selectedIndex = widget.paginas.index;

    // Se a rota solicitada for categorias (PDV Balcão removido do fluxo padrão), direciona para Pedidos & Força de Vendas
    if (_selectedIndex == Paginas.categorias.index) {
      _selectedIndex = Paginas.pedidosMobile.index;
    }

    // Escudo de rotas para mesas/carrinhos
    if (_useTables &&
        _selectedIndex == Paginas.categorias.index &&
        _mesaSelecionada == null) {
      _selectedIndex = Paginas.mesas.index;
    }

    CaixaController.instance.addListener(_onCaixaStateChanged);
  }

  @override
  void dispose() {
    CaixaController.instance.removeListener(_onCaixaStateChanged);
    super.dispose();
  }

  void _onCaixaStateChanged() {
    if (mounted) {
      setState(() {
        _isCaixaAberto = CaixaController.instance.isCaixaAberto;
      });
    }
  }

  /// Inicia a verificação do caixa (Nuvem -> Cache)
  Future<void> _verificarCaixa() async {
    setState(() => _isVerificandoCaixa = true);

    await CaixaController.instance.verificarStatusCaixa();

    if (mounted) {
      setState(() {
        _isCaixaAberto = CaixaController.instance.isCaixaAberto;
        _isVerificandoCaixa = false;
      });
    }
  }

  Future<void> _carregarConfig() async {
    await ConfigController.instance.getConfig();
    if (mounted) setState(() {});
  }

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  void _openDrawer() {
    FocusScope.of(context).unfocus();
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scaffoldKey.currentState != null) {
        _scaffoldKey.currentState!.openDrawer();
      }
    });
  }

  /// Tela exibida caso a página exija caixa aberto, mas ele esteja fechado.
  Widget _buildTelaBloqueioCaixa(String titulo, IconData icone) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: Center(
        child: Container(
          width: 450,
          padding: const EdgeInsets.all(40),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 10))
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.lock_outline_rounded,
                    size: 80, color: Colors.red.shade400),
              ),
              const SizedBox(height: 24),
              Text(
                'Caixa Fechado',
                style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Colors.grey[800]),
              ),
              const SizedBox(height: 12),
              Text(
                'Para aceder a "$titulo" e realizar operações no Mercado, é estritamente necessário abrir o caixa do dia.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16, color: Colors.grey[600], height: 1.4),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _abrirModalAberturaCaixa,
                  icon: const Icon(Icons.point_of_sale_rounded, size: 24),
                  label: const Text('Abrir Caixa Agora',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _abrirModalAberturaCaixa() async {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.pop(context);
    }

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AberturaCaixaPage(),
    );
    // Ao voltar, o listener do CaixaController cuidará de atualizar a interface
  }

  Future<void> _abrirModalFechamentoCaixa() async {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.pop(context);
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const FechamentoCaixaPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    // Verificamos se a página selecionada necessita do Caixa Aberto
    final requerCaixaAberto = [
      Paginas.mesas.index,
      Paginas.categorias.index,
      Paginas.consultaProdutos.index,
      Paginas.fluxoCaixa.index,
    ].contains(_selectedIndex);

    Widget paginaAtual;

    if (_isVerificandoCaixa) {
      // Tela de carregamento enquanto valida com a API
      paginaAtual = const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    } else if (requerCaixaAberto && !_isCaixaAberto) {
      // Se a página exige caixa aberto e o caixa está FECHADO, mostramos a tela de bloqueio
      paginaAtual = _buildTelaBloqueioCaixa(
          _titulos[_selectedIndex], Icons.point_of_sale);
    } else {
      // Caso contrário, carregamos as páginas normalmente
      final List<Widget> paginasRenderizadas = <Widget>[
        MesasPage(
          onOpenDrawer: _openDrawer,
          onMesaSelected: (mesaId, estado) {
            setState(() {
              _mesaSelecionada = mesaId;
              _estadoMesaSelecionada = estado;
              _selectedIndex = Paginas.categorias.index;
            });
          },
        ),
        CategoriaPage(
          onOpenDrawer: _openDrawer,
          mesaId: _mesaSelecionada,
          estadoMesa: _estadoMesaSelecionada,
          onVoltarMesas: () {
            setState(() {
              _mesaSelecionada = null;
              _estadoMesaSelecionada = null;
              _selectedIndex = Paginas.mesas.index;
            });
          },
        ),
        ConsultaProdutosPage(onOpenDrawer: _openDrawer),
        ClientesPage(onOpenDrawer: _openDrawer),
        const EstoquePage(),
        const FluxoCaixaPage(),
        const RelatoriosPage(),
        RelatoriosVendasPage(onOpenDrawer: _openDrawer),
        const RelatoriosNfcePage(),
        ConfigPage(),
        PrinterConfigPage(),
        NfcePage(onOpenDrawer: _openDrawer),
        DavsPendentesNfcePage(onOpenDrawer: _openDrawer),
        DashboardPage(onOpenDrawer: _openDrawer),
        PermissoesPage(onOpenDrawer: _openDrawer),
        RelatorioComparativoEstoquePage(onOpenDrawer: _openDrawer),
        RecepcaoTransferenciasPage(onOpenDrawer: _openDrawer),
        ConfiguracoesFiscaisPage(onOpenDrawer: _openDrawer),
        PedidosMobilePage(onOpenDrawer: _openDrawer),
      ];
      paginaAtual = paginasRenderizadas.elementAt(_selectedIndex);
    }

    // Se as páginas tiverem o seu próprio AppBar construído nativamente (Custom Header)
    bool isCustomAppBarPage = [
      Paginas.mesas.index,
      Paginas.categorias.index,
      Paginas.consultaProdutos.index,
      Paginas.clientes.index,
      Paginas.estoque.index,
      Paginas.configuracao.index,
      Paginas.relatorios.index,
      Paginas.relatoriosVendas.index,
      Paginas.relatoriosNfce.index,
      Paginas.fluxoCaixa.index,
      Paginas.nfce.index,
      Paginas.davsPendentes.index,
      Paginas.dashboard.index,
      Paginas.permissoes.index,
      Paginas.relatorioComparativoEstoque.index,
      Paginas.recepcaoTransferencias.index,
      Paginas.configuracoesFiscais.index,
      Paginas.pedidosMobile.index,
    ].contains(_selectedIndex);

    if (requerCaixaAberto && !_isCaixaAberto) {
      isCustomAppBarPage = true;
    }

    return WillPopScope(
      onWillPop: () async {
        if (Navigator.of(context).canPop()) {
          return true;
        }
        if (_selectedIndex != Paginas.pedidosMobile.index) {
          setState(() {
            _selectedIndex = Paginas.pedidosMobile.index;
          });
          return false;
        }
        return false;
      },
      child: Scaffold(
        key: _scaffoldKey,
      appBar: isCustomAppBarPage
          ? null
          : AppBar(
              title: Text(
                _titulos[_selectedIndex],
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.white),
              ),
              backgroundColor: primaryColor,
              centerTitle: true,
              iconTheme: const IconThemeData(color: Colors.white),
            ),
      drawer: MenuLateralMobile(
        paginaSelecionada: Paginas.values[_selectedIndex],
        onSelectPage: (pagina) => _onItemTapped(pagina.index),
        onLogout: _confirmarLogout,
      ),
      body: paginaAtual,
    ),
    );
  }

  final List<String> _titulos = [
    'Mesas / Caixas',
    'Vendas',
    'Consultar Preço',
    'Clientes',
    'Estoque',
    'Fluxo de Caixa',
    'Dashboard de Relatórios',
    'Relatórios de Vendas',
    'Relatório NFC-e',
    'Configurações',
    'Impressoras',
    'Consulta de NFC-e',
    'DAVs Pendentes NFC-e',
    'Dashboard',
    'Permissões e Senhas',
    'Relatório de Comparativo Estoque',
    'Recepção de Mercadorias (CD)',
    'Configurações Fiscais',
    'Pedidos',
  ];

  Future<void> _confirmarLogout() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Sair do Sistema',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Deseja realmente encerrar a sessão e voltar para a tela de login?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sim, Sair', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      Get.offAllNamed('/login');
    }
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String text,
    required bool isSelected,
    required Color primaryColor,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(right: 16, top: 4, bottom: 4),
      child: ListTile(
        leading: Icon(
          icon,
          color: isSelected ? primaryColor : Colors.grey[700],
        ),
        title: Text(
          text,
          style: TextStyle(
            color: isSelected ? primaryColor : Colors.black87,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
        selected: isSelected,
        selectedTileColor: primaryColor.withOpacity(0.12),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topRight: Radius.circular(30),
            bottomRight: Radius.circular(30),
          ),
        ),
        onTap: onTap,
      ),
    );
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.pop(context);
    }
  }
}
