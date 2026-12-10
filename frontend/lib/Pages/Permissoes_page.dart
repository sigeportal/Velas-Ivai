import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/usuario_model.dart';
import 'package:pdv_portal/repositories/usuario_repository.dart';
import 'package:dio/dio.dart';
import 'package:pdv_portal/Services/DatasetService.dart';
import 'package:pdv_portal/Utils/dio_client.dart';
import 'package:pdv_portal/Utils/UpperCaseTextFormatter.dart';

class PermissoesPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const PermissoesPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<PermissoesPage> createState() => _PermissoesPageState();
}

class _PermissoesPageState extends State<PermissoesPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final UsuarioRepository _repository = UsuarioRepository();

  final TextEditingController _loginController = TextEditingController();
  final TextEditingController _senhaController = TextEditingController();
  final TextEditingController _confirmaSenhaController =
      TextEditingController();
  final TextEditingController _buscaUsuarioController = TextEditingController();

  List<UsuarioModel> _usuarios = [];
  UsuarioModel? _usuarioSelecionado;
  UsuarioModel? _funcionarioSelecionado;

  bool _menuCompleto = false;
  String _perfilSelecionado = 'ADMINISTRADOR';

  void _aplicarPerfilPermissoes(String perfil) {
    setState(() {
      _perfilSelecionado = perfil;
      final perfilUpper = perfil.toUpperCase();
      if (perfilUpper == 'ADMINISTRADOR' || perfilUpper == 'GERENTE') {
        for (var item in _permissoesMenuDrawer) {
          item['checked'] = true;
        }
        for (var item in _permissoesCadastrosEAcoes) {
          item['checked'] = true;
        }
      } else if (perfilUpper == 'CAIXA') {
        final permitidasMenu = {
          'menu_vendas',
          'menu_consulta_preco',
          'menu_clientes',
          'menu_estoque',
          'menu_fluxo_caixa',
          'menu_davs_pendentes',
          'menu_relatorio_nfce',
          'menu_consulta_nfce'
        };
        for (var item in _permissoesMenuDrawer) {
          item['checked'] = permitidasMenu.contains(item['key']);
        }
        final permitidasAcoes = {
          'PERM_SAIR_PDV',
          'PERM_CANCELAR_ITEM',
          'PERM_CANCELAR_VENDA',
          'PERM_SANGRIA_SUPRIMENTO',
          'PERM_DESCONTO',
          'PERM_CAD_CLIENTE_INSERIR'
        };
        for (var item in _permissoesCadastrosEAcoes) {
          item['checked'] = permitidasAcoes.contains(item['key']);
        }
      } else if (perfilUpper == 'VENDEDOR' || perfilUpper.contains('PISTA')) {
        final permitidasMenu = {
          'menu_vendas',
          'menu_consulta_preco',
          'menu_clientes',
          'menu_davs_pendentes'
        };
        for (var item in _permissoesMenuDrawer) {
          item['checked'] = permitidasMenu.contains(item['key']);
        }
        final permitidasAcoes = {'PERM_CAD_CLIENTE_INSERIR'};
        for (var item in _permissoesCadastrosEAcoes) {
          item['checked'] = permitidasAcoes.contains(item['key']);
        }
      }
    });
  }

  // Permissões alinhadas exatamente com o Menu Drawer do PDV Novo
  final List<Map<String, dynamic>> _permissoesMenuDrawer = [
    {
      'key': 'menu_vendas',
      'label': 'Realizar Venda (PDV Mercado)',
      'checked': true,
      'icon': Icons.point_of_sale_rounded
    },
    {
      'key': 'menu_consulta_preco',
      'label': 'Consultar Preço',
      'checked': true,
      'icon': Icons.price_check_rounded
    },
    {
      'key': 'menu_clientes',
      'label': 'Clientes (Cadastro e Consulta)',
      'checked': true,
      'icon': Icons.people_alt_outlined
    },
    {
      'key': 'menu_estoque',
      'label': 'Estoque (Gestão de Produtos)',
      'checked': true,
      'icon': Icons.inventory_2_outlined
    },
    {
      'key': 'menu_fluxo_caixa',
      'label': 'Fluxo de Caixa e Extrato',
      'checked': true,
      'icon': Icons.account_balance_wallet_outlined
    },
    {
      'key': 'menu_relatorios',
      'label': 'Relatórios Gerenciais',
      'checked': true,
      'icon': Icons.insights_outlined
    },
    {
      'key': 'menu_relatorio_nfce',
      'label': 'Relatório NFC-e',
      'checked': true,
      'icon': Icons.receipt_long_outlined
    },
    {
      'key': 'menu_consulta_nfce',
      'label': 'Consulta de NFC-e',
      'checked': true,
      'icon': Icons.receipt_long_outlined
    },
    {
      'key': 'menu_davs_pendentes',
      'label': 'DAVs Pendentes NFC-e',
      'checked': true,
      'icon': Icons.assignment_late_outlined
    },
    {
      'key': 'menu_dashboard',
      'label': 'Dashboard Gerencial',
      'checked': true,
      'icon': Icons.dashboard_outlined
    },
    {
      'key': 'menu_recepcao_transferencias',
      'label': 'Recepção de Transferências / CD',
      'checked': true,
      'icon': Icons.local_shipping_outlined
    },
    {
      'key': 'menu_relatorios_vendas',
      'label': 'Relatórios de Vendas',
      'checked': true,
      'icon': Icons.assessment_rounded
    },
    {
      'key': 'menu_relatorio_comparativo_estoque',
      'label': 'Comparativo de Estoque',
      'checked': true,
      'icon': Icons.compare_arrows_rounded
    },
    {
      'key': 'menu_permissoes',
      'label': 'Permissões e Senhas',
      'checked': true,
      'icon': Icons.admin_panel_settings_outlined
    },
    {
      'key': 'menu_configuracoes',
      'label': 'Configurações do Sistema',
      'checked': true,
      'icon': Icons.settings_rounded
    },
    {
      'key': 'menu_impressoras',
      'label': 'Configuração de Impressoras',
      'checked': true,
      'icon': Icons.print_rounded
    },
  ];

  // Permissões de Cadastro e Ações no Sistema
  final List<Map<String, dynamic>> _permissoesCadastrosEAcoes = [
    {
      'key': 'PERM_CAD_PRODUTO_INSERIR',
      'label': 'Inserir / Cadastrar Novos Produtos',
      'checked': true,
      'categoria': 'Produtos'
    },
    {
      'key': 'PERM_CAD_PRODUTO_EDITAR',
      'label': 'Editar / Alterar Produtos Cadastrados',
      'checked': true,
      'categoria': 'Produtos'
    },
    {
      'key': 'PERM_CAD_PRODUTO_EXCLUIR',
      'label': 'Excluir Produtos do Cadastro',
      'checked': true,
      'categoria': 'Produtos'
    },
    {
      'key': 'PERM_CAD_CLIENTE_INSERIR',
      'label': 'Inserir / Cadastrar Novos Clientes',
      'checked': true,
      'categoria': 'Clientes'
    },
    {
      'key': 'PERM_CAD_CLIENTE_EDITAR',
      'label': 'Editar / Alterar Clientes Cadastrados',
      'checked': true,
      'categoria': 'Clientes'
    },
    {
      'key': 'PERM_CAD_CLIENTE_EXCLUIR',
      'label': 'Excluir Clientes do Cadastro',
      'checked': true,
      'categoria': 'Clientes'
    },
    {
      'key': 'PERM_ESTOQUE_AJUSTAR',
      'label': 'Realizar Ajustes Manuais de Estoque',
      'checked': true,
      'categoria': 'Estoque'
    },
    {
      'key': 'PERM_RECEBER_TRANSFERENCIA',
      'label': 'Receber e conferir mercadorias da Matriz / CD',
      'checked': true,
      'categoria': 'Transferências'
    },
    {
      'key': 'PERM_REJEITAR_TRANSFERENCIA',
      'label': 'Rejeitar carga ou divergência de transferência',
      'checked': true,
      'categoria': 'Transferências'
    },
    {
      'key': 'PERM_SAIR_PDV',
      'label': 'Sair da Tela do PDV com itens inseridos no carrinho',
      'checked': true,
      'categoria': 'Ações do PDV'
    },
    {
      'key': 'PERM_CANCELAR_ITEM',
      'label': 'Excluir ou decrementar produtos do carrinho',
      'checked': true,
      'categoria': 'Ações do PDV'
    },
    {
      'key': 'PERM_CANCELAR_VENDA',
      'label': 'Esvaziar o carrinho e cancelar a venda atual',
      'checked': true,
      'categoria': 'Ações do PDV'
    },
    {
      'key': 'PERM_DESCONTO',
      'label': 'Conceder desconto no valor da venda ou item',
      'checked': true,
      'categoria': 'Ações do PDV'
    },
    {
      'key': 'PERM_ALTERAR_PRECO',
      'label': 'Alterar preço unitário do produto no caixa',
      'checked': true,
      'categoria': 'Ações do PDV'
    },
    {
      'key': 'PERM_SANGRIA_SUPRIMENTO',
      'label': 'Realizar operações de Sangria ou Suprimento',
      'checked': true,
      'categoria': 'Ações do PDV'
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _carregarDados();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginController.dispose();
    _senhaController.dispose();
    _confirmaSenhaController.dispose();
    _buscaUsuarioController.dispose();
    super.dispose();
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
    try {
      final lista = await _repository.fetchUsuarios();
      if (!mounted) return;

      setState(() {
        _usuarios = lista;
        if (_usuarios.isNotEmpty) {
          _selecionarUsuario(_usuarios.first);
        } else {
          _limparFormulario();
        }
      });
    } catch (e) {
      if (!mounted) return;
      // setState(() {
      //   _usuarios = [
      //     UsuarioModel(codigo: 15, login: 'VANIA', nome: 'VÂNIA'),
      //     UsuarioModel(codigo: 1, login: 'NOEMI', nome: 'NOEMI'),
      //     UsuarioModel(codigo: 14, login: 'JOYCE', nome: 'JOYCE'),
      //     UsuarioModel(codigo: 2, login: 'SUPORTE', nome: 'SUPORTE'),
      //     UsuarioModel(codigo: 10, login: 'ROTA', nome: 'ADM'),
      //   ];
      //   _selecionarUsuario(_usuarios.first);
      // });
    }
  }

  String _normalizarPerfil(String raw) {
    final upper = raw.trim().toUpperCase();
    if (upper.contains('ADM') ||
        upper.contains('ADMIN') ||
        upper.contains('ADMINISTRADOR')) {
      return 'ADMINISTRADOR';
    }
    if (upper.contains('CAIXA') || upper.contains('OPERADOR')) {
      return 'CAIXA';
    }
    if (upper.contains('GERENTE') || upper.contains('SUPERVISOR')) {
      return 'GERENTE';
    }
    if (upper.contains('VENDEDOR') || upper.contains('PISTA')) {
      return 'VENDEDOR';
    }
    return 'VENDEDOR';
  }

  Future<void> _carregarPermissoesEPerfilDoBanco(
      int usuCod, int funCod, String nomeUser, String loginUser) async {
    try {
      final nomeClean = nomeUser.toUpperCase().replaceAll("'", "''");
      final loginClean = loginUser.toUpperCase().replaceAll("'", "''");

      // 1. Carrega Cargo/Perfil da coluna FUN_CATEGORIA da tabela FUNCIONARIOS
      try {
        final resFun = await DatasetService.query(
            "SELECT FUN_CATEGORIA FROM FUNCIONARIOS "
            "WHERE FUN_CODIGO = $funCod OR FUN_CODIGO = $usuCod "
            "OR UPPER(FUN_NOME) = '$nomeClean' OR UPPER(FUN_LOGIN) = '$loginClean'");

        if (resFun.isNotEmpty) {
          for (var row in resFun) {
            final cat = (row['FUN_CATEGORIA'] ?? row['fun_categoria'] ?? '')
                .toString()
                .trim();
            if (cat.isNotEmpty && cat.toLowerCase() != 'null') {
              setState(() {
                _perfilSelecionado = _normalizarPerfil(cat);
              });
              break;
            }
          }
        }
      } catch (_) {}

      // 2. Carrega permissões gravadas da tabela PERMISSOES (via REST com fallback a SQL)
      Set<String> setPermissoes = {};
      try {
        final dio = await DioClient.createDio();
        final resApi = await dio.get('/v1/usuarios/$usuCod/permissoes');
        if (resApi.statusCode == 200 && resApi.data is Map && resApi.data['permissoes'] is List) {
          final listP = resApi.data['permissoes'] as List;
          for (var p in listP) {
            if (p is Map) {
              final permStr = (p['permissao'] ?? p['PER_PERMISSAO'] ?? '').toString().trim().toUpperCase();
              if (permStr.isNotEmpty) setPermissoes.add(permStr);
            }
          }
        }
      } catch (_) {}

      if (setPermissoes.isEmpty) {
        try {
          final resPerm = await DatasetService.query(
              "SELECT PER_PERMISSAO FROM PERMISSOES WHERE PER_USU = $usuCod");
          setPermissoes = resPerm
              .map((r) => (r['PER_PERMISSAO'] ?? r['per_permissao'] ?? '')
                  .toString()
                  .trim()
                  .toUpperCase())
              .where((s) => s.isNotEmpty)
              .toSet();
        } catch (_) {}
      }

      if (setPermissoes.isNotEmpty) {
        setState(() {
          for (var item in _permissoesMenuDrawer) {
            final keyStr = item['key'].toString().toUpperCase();
            final permM = keyStr.startsWith('M') ? keyStr : 'M$keyStr';
            final permSemM = keyStr.startsWith('M') ? keyStr.substring(1) : keyStr;
            item['checked'] =
                setPermissoes.contains(permM) || setPermissoes.contains(keyStr) || setPermissoes.contains(permSemM);
          }
          for (var item in _permissoesCadastrosEAcoes) {
            final keyStr = item['key'].toString().toUpperCase();
            final permP = keyStr.startsWith('P') ? keyStr : 'P$keyStr';
            final permSemP = keyStr.startsWith('P') ? keyStr.substring(1) : keyStr;
            item['checked'] =
                setPermissoes.contains(permP) || setPermissoes.contains(keyStr) || setPermissoes.contains(permSemP);
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _selecionarUsuario(UsuarioModel user) async {
    setState(() {
      _usuarioSelecionado = user;
      _funcionarioSelecionado = _usuarios.firstWhere(
        (u) => u.nome.toUpperCase() == user.nome.toUpperCase(),
        orElse: () => user,
      );
      _loginController.text = user.login;
      _buscaUsuarioController.text = user.login;
      _perfilSelecionado = _normalizarPerfil(user.categoria);
      _senhaController.clear();
      _confirmaSenhaController.clear();
    });

    _carregarPermissoesEPerfilDoBanco(
        user.codigo,
        _funcionarioSelecionado?.fun_codigo ?? user.codigo,
        user.nome,
        user.login);
  }

  void _limparFormulario() {
    setState(() {
      _usuarioSelecionado = null;
      _funcionarioSelecionado = null;
      _loginController.clear();
      _buscaUsuarioController.clear();
      _senhaController.clear();
      _confirmaSenhaController.clear();
    });
  }

  void _toggleMenuCompleto(bool? value) {
    final val = value ?? false;
    setState(() {
      _menuCompleto = val;
      for (var item in _permissoesMenuDrawer) {
        item['checked'] = val;
      }
      for (var item in _permissoesCadastrosEAcoes) {
        item['checked'] = val;
      }
    });
  }

  Future<void> _abrirModalPesquisaUsuarios([String termoInicial = '']) async {
    final resultado = await showDialog<UsuarioModel>(
      context: context,
      builder: (context) => _ModalPesquisaUsuariosDialog(
        usuarios: _usuarios,
        primaryColor: _getPrimaryColor(),
        termoInicial: termoInicial,
      ),
    );

    if (resultado != null) {
      _selecionarUsuario(resultado);
    }
  }

  Future<void> _salvarPermissoes() async {
    if (_senhaController.text != _confirmaSenhaController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('As senhas informadas não coincidem!',
              style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final usuCod = _usuarioSelecionado?.codigo ?? 0;
    final funCod = _funcionarioSelecionado?.fun_codigo ?? usuCod;
    final nomeUser = _usuarioSelecionado?.nome ?? '';
    final loginUser = _usuarioSelecionado?.login ?? '';

    if (usuCod <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Selecione um usuário válido para salvar as permissões.',
              style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      final listaPermissoes = <Map<String, dynamic>>[];
      for (var item in _permissoesMenuDrawer) {
        if (item['checked'] == true) {
          final keyStr = item['key'].toString();
          listaPermissoes
              .add({"permissao": keyStr.startsWith('M') ? keyStr : 'M$keyStr'});
        }
      }
      for (var item in _permissoesCadastrosEAcoes) {
        if (item['checked'] == true) {
          final keyStr = item['key'].toString();
          listaPermissoes
              .add({"permissao": keyStr.startsWith('P') ? keyStr : 'P$keyStr'});
        }
      }

      final payload = {
        'usuario': {
          'fun_codigo': funCod,
          'categoria': _perfilSelecionado,
          'login': loginUser,
          'senha': _senhaController.text.trim(),
        },
        'permissoes': listaPermissoes,
      };

      // Tenta a chamada REST dedicada TLoginController (POST /v1/usuarios/:id/permissoes)
      final viaApi = await _repository.salvarPermissoesUsuario(usuCod, payload);

      if (!viaApi) {
        // Fallback direto ao banco de dados se a API REST não estiver ativa
        final perfilStr =
            _perfilSelecionado.toUpperCase().replaceAll("'", "''");
        final nomeClean = nomeUser.toUpperCase().replaceAll("'", "''");
        final loginClean = loginUser.toUpperCase().replaceAll("'", "''");

        if (_senhaController.text.trim().isNotEmpty) {
          final senhaClean = _senhaController.text.trim().replaceAll("'", "''");
          await DatasetService.execute(
              "UPDATE USUARIOS SET USU_SENHA = '$senhaClean' WHERE USU_CODIGO = $usuCod OR UPPER(USU_LOGIN) = '$loginClean'");
        }

        await DatasetService.execute(
            "UPDATE FUNCIONARIOS SET FUN_CATEGORIA = '$perfilStr' "
            "WHERE FUN_CODIGO = $funCod OR FUN_CODIGO = $usuCod "
            "OR UPPER(FUN_NOME) = '$nomeClean' OR UPPER(FUN_LOGIN) = '$loginClean'");

        await DatasetService.execute(
            "DELETE FROM PERMISSOES WHERE PER_USU = $usuCod");

        for (var pMap in listaPermissoes) {
          final permVal = (pMap['permissao'] ?? '').toString().replaceAll("'", "''");
          if (permVal.isNotEmpty) {
            final permCod = await DatasetService.obterProximoCodigo(
                "PERMISSOES", "PER_CODIGO");
            await DatasetService.execute(
                "INSERT INTO PERMISSOES (PER_CODIGO, PER_USU, PER_PERMISSAO) VALUES ($permCod, $usuCod, '$permVal')");
          }
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Permissões e Cargo ($_perfilSelecionado) do usuário ${_usuarioSelecionado?.login ?? ""} salvos com sucesso!',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.green[800],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao salvar permissões no banco: $e'),
          backgroundColor: Colors.red[800],
        ),
      );
    }
  }

  Widget _buildTopHeader(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.menu, color: Colors.black87, size: 24),
            onPressed: () {
              if (widget.onOpenDrawer != null) {
                widget.onOpenDrawer!();
              } else {
                try {
                  Scaffold.of(context).openDrawer();
                } catch (_) {}
              }
            },
          ),
          const SizedBox(width: 6),
          Icon(Icons.shield_outlined, color: primaryColor, size: 24),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              "Permissões e Senhas",
              style: TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPesquisaUsuarioReservadaCard(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.blue.shade50.withOpacity(0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.blue.shade200, width: 1.0),
      ),
      child: Row(
        children: [
          Icon(Icons.person_search_rounded, color: primaryColor, size: 20),
          const SizedBox(width: 8),
          const Text(
            'Pesquisa de Usuários:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox(
              height: 32,
              child: TextField(
                controller: _buscaUsuarioController,
                onSubmitted: (val) => _abrirModalPesquisaUsuarios(val),
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  hintText: 'Digite o nome, login ou código para pesquisar...',
                  hintStyle:
                      TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  prefixIcon: const Icon(Icons.search, size: 16),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide(color: Colors.blue.shade300),
                  ),
                  fillColor: Colors.white,
                  filled: true,
                ),
                onTap: () {
                  _abrirModalPesquisaUsuarios(_buscaUsuarioController.text);
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: () =>
                _abrirModalPesquisaUsuarios(_buscaUsuarioController.text),
            icon: const Icon(Icons.search, size: 16),
            label: const Text('Pesquisar (F2)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDadosUsuarioCard(Color primaryColor) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Dados do Usuário',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade700,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                    icon: const Icon(Icons.search, size: 16),
                    label: const Text('Pesquisar (F2)',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12)),
                    onPressed: () => _abrirModalPesquisaUsuarios(
                        _buscaUsuarioController.text),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                    icon: const Icon(Icons.person_add_alt_1, size: 16),
                    label: const Text('+ Novo Usuário',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12)),
                    onPressed: _limparFormulario,
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                    icon: const Icon(Icons.save_rounded, size: 16),
                    label: const Text('Salvar Permissões',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12)),
                    onPressed: _salvarPermissoes,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 20,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Código
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Código',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                    '${_usuarioSelecionado?.codigo ?? '--'}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Colors.red,
                    ),
                  ),
                ],
              ),

              // Login
              SizedBox(
                width: 180,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Login',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _loginController,
                        inputFormatters: [UpperCaseTextFormatter()],
                        textCapitalization: TextCapitalization.characters,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                        decoration: InputDecoration(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          fillColor: Colors.grey.shade100,
                          filled: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Funcionário Dropdown
              SizedBox(
                width: 220,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Funcionário',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 38,
                      child: DropdownButtonFormField<UsuarioModel>(
                        initialValue: _funcionarioSelecionado,
                        decoration: InputDecoration(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          fillColor: Colors.grey.shade100,
                          filled: true,
                        ),
                        items: _usuarios.map((u) {
                          return DropdownMenuItem<UsuarioModel>(
                            value: u,
                            child: Text(u.nome.toUpperCase(),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13)),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _funcionarioSelecionado = val;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Perfil de Permissões Preset
              SizedBox(
                width: 200,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Perfil / Cargo',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 38,
                      child: DropdownButtonFormField<String>(
                        initialValue: _perfilSelecionado,
                        decoration: InputDecoration(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          fillColor: Colors.blue.shade50,
                          filled: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 'ADMINISTRADOR',
                              child: Text('ADMINISTRADOR',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12))),
                          DropdownMenuItem(
                              value: 'CAIXA',
                              child: Text('OPERADOR DE CAIXA',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12))),
                          DropdownMenuItem(
                              value: 'VENDEDOR',
                              child: Text('VENDEDOR / PISTA',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12))),
                          DropdownMenuItem(
                              value: 'GERENTE',
                              child: Text('GERENTE',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12))),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            _aplicarPerfilPermissoes(val);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Senha
              SizedBox(
                width: 140,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Senha',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _senhaController,
                        obscureText: true,
                        decoration: InputDecoration(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          fillColor: Colors.grey.shade100,
                          filled: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Confirme a Senha
              SizedBox(
                width: 140,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Confirme Senha',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _confirmaSenhaController,
                        obscureText: true,
                        decoration: InputDecoration(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          fillColor: Colors.grey.shade100,
                          filled: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSideActionButtons(Color primaryColor) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade300, width: 1.2),
      ),
      child: Column(
        children: [
          _buildActionButton(
              icon: Icons.search_rounded,
              label: 'Pesquisar',
              color: Colors.blue.shade700,
              onPressed: () =>
                  _abrirModalPesquisaUsuarios(_buscaUsuarioController.text)),
          const SizedBox(height: 8),
          _buildActionButton(
              icon: Icons.create_new_folder_outlined,
              label: 'Inserir',
              color: Colors.green.shade700,
              onPressed: _limparFormulario),
          const SizedBox(height: 8),
          _buildActionButton(
              icon: Icons.delete_outline,
              label: 'Excluir',
              color: Colors.red.shade700,
              onPressed: () {}),
          const SizedBox(height: 8),
          _buildActionButton(
              icon: Icons.edit_note,
              label: 'Editar',
              color: Colors.amber.shade800,
              onPressed: () {}),
          const SizedBox(height: 8),
          _buildActionButton(
              icon: Icons.check_circle_outline,
              label: 'Confirmar',
              color: primaryColor,
              onPressed: _salvarPermissoes),
          const SizedBox(height: 8),
          _buildActionButton(
              icon: Icons.cancel_outlined,
              label: 'Cancelar',
              color: Colors.grey.shade700,
              onPressed: () {
                if (_usuarios.isNotEmpty) _selecionarUsuario(_usuarios.first);
              }),
          const SizedBox(height: 8),
          _buildActionButton(
              icon: Icons.exit_to_app,
              label: 'Fechar',
              color: Colors.black87,
              onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 38,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color.withOpacity(0.1),
          foregroundColor: color,
          elevation: 0,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: color.withOpacity(0.3)),
          ),
        ),
        icon: Icon(icon, size: 18),
        label: Text(label,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        onPressed: onPressed,
      ),
    );
  }

  Widget _buildTabPermissoesMenu() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: Colors.grey.shade50,
          child: Row(
            children: [
              Checkbox(
                value: _menuCompleto,
                onChanged: _toggleMenuCompleto,
              ),
              const Text(
                'Menu Completo (Conceder / Revogar Acesso a Todos os Módulos)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: _permissoesMenuDrawer.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = _permissoesMenuDrawer[index];
              return CheckboxListTile(
                value: item['checked'] as bool,
                dense: true,
                secondary:
                    Icon(item['icon'] as IconData, color: Colors.grey.shade800),
                title: Text(
                  item['label'],
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: Text('Visualização no Menu: ${item['key']}',
                    style:
                        TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                onChanged: (val) {
                  setState(() {
                    item['checked'] = val ?? false;
                  });
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTabCadastrosEAcoes() {
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: _permissoesCadastrosEAcoes.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = _permissoesCadastrosEAcoes[index];
        return CheckboxListTile(
          value: item['checked'] as bool,
          dense: true,
          secondary: Icon(Icons.security, color: Colors.red.shade700),
          title: Text(
            item['label'],
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          subtitle: Text(
            'Categoria: ${item['categoria']} | Código: ${item['key']}',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
          ),
          onChanged: (val) {
            setState(() {
              item['checked'] = val ?? false;
            });
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              _buildTopHeader(primaryColor),
              _buildPesquisaUsuarioReservadaCard(primaryColor),
              _buildDadosUsuarioCard(primaryColor),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade300, width: 1.2),
                  ),
                  child: Column(
                    children: [
                      TabBar(
                        controller: _tabController,
                        labelColor: primaryColor,
                        unselectedLabelColor: Colors.grey.shade700,
                        indicatorColor: primaryColor,
                        indicatorWeight: 3,
                        tabs: const [
                          Tab(
                            child: Text('Permissões de Menu (Visualização)',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14)),
                          ),
                          Tab(
                            child: Text('Permissões de Ações & Cadastros',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14)),
                          ),
                        ],
                      ),
                      const Divider(height: 1),
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildTabPermissoesMenu(),
                            _buildTabCadastrosEAcoes(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =========================================================================
// MODAL DE PESQUISA DE USUÁRIOS (IDÊNTICO À JANELA DE PESQUISA DO DELPHI)
// =========================================================================
class _ModalPesquisaUsuariosDialog extends StatefulWidget {
  final List<UsuarioModel> usuarios;
  final Color primaryColor;
  final String termoInicial;

  const _ModalPesquisaUsuariosDialog({
    Key? key,
    required this.usuarios,
    required this.primaryColor,
    this.termoInicial = '',
  }) : super(key: key);

  @override
  State<_ModalPesquisaUsuariosDialog> createState() =>
      _ModalPesquisaUsuariosDialogState();
}

class _ModalPesquisaUsuariosDialogState
    extends State<_ModalPesquisaUsuariosDialog> {
  final TextEditingController _localizarController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  String _indiceSelecionado = 'Nome';
  List<UsuarioModel> _usuariosFiltrados = [];
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _localizarController.text = widget.termoInicial;
    _filtrar();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_focusNode.canRequestFocus) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _localizarController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _filtrar() {
    final query = _localizarController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _usuariosFiltrados = List.from(widget.usuarios);
      } else {
        _usuariosFiltrados = widget.usuarios.where((u) {
          if (_indiceSelecionado == 'Código') {
            return u.codigo.toString().contains(query);
          } else if (_indiceSelecionado == 'Login') {
            return u.login.toLowerCase().contains(query);
          } else {
            return u.nome.toLowerCase().contains(query) ||
                u.login.toLowerCase().contains(query);
          }
        }).toList();
      }
      _selectedIndex = 0;
    });
  }

  void _handleKeyEvent(RawKeyEvent event) {
    if (event is! RawKeyDownEvent) return;

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (_selectedIndex < _usuariosFiltrados.length - 1) {
        setState(() => _selectedIndex++);
      }
    } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      if (_selectedIndex > 0) {
        setState(() => _selectedIndex--);
      }
    } else if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (_usuariosFiltrados.isNotEmpty &&
          _selectedIndex >= 0 &&
          _selectedIndex < _usuariosFiltrados.length) {
        Navigator.pop(context, _usuariosFiltrados[_selectedIndex]);
      }
    } else if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RawKeyboardListener(
      focusNode: _focusNode,
      onKey: _handleKeyEvent,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Container(
          width: 650,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Cabeçalho da Pesquisa estilo Delphi / PDV Novo
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: widget.primaryColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(14)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded,
                        color: Colors.white, size: 24),
                    const SizedBox(width: 10),
                    const Text(
                      'PESQUISA DE USUÁRIOS',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              // Área de Filtro (Índice + Localizar)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    // Índice
                    SizedBox(
                      width: 140,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Índice',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<String>(
                            value: _indiceSelecionado,
                            decoration: InputDecoration(
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8)),
                              fillColor: Colors.grey.shade100,
                              filled: true,
                            ),
                            items: const [
                              DropdownMenuItem(
                                  value: 'Nome', child: Text('Nome')),
                              DropdownMenuItem(
                                  value: 'Código', child: Text('Código')),
                              DropdownMenuItem(
                                  value: 'Login', child: Text('Login')),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _indiceSelecionado = val;
                                  _filtrar();
                                });
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Localizar
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Localizar',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          TextField(
                            controller: _localizarController,
                            onChanged: (_) => _filtrar(),
                            decoration: InputDecoration(
                              hintText: 'Digite para pesquisar...',
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8)),
                              fillColor: Colors.grey.shade50,
                              filled: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // Tabela Grid com Usuários Cadastrados
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: _usuariosFiltrados.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(32.0),
                        child: Center(
                          child: Text('Nenhum usuário encontrado.',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey)),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _usuariosFiltrados.length,
                        separatorBuilder: (ctx, i) =>
                            const Divider(height: 1, indent: 16, endIndent: 16),
                        itemBuilder: (context, index) {
                          final user = _usuariosFiltrados[index];
                          final isSelected = index == _selectedIndex;

                          return ListTile(
                            selected: isSelected,
                            selectedTileColor: widget.primaryColor.withOpacity(0.12),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 2),
                            onTap: () {
                              setState(() => _selectedIndex = index);
                              Navigator.pop(context, user);
                            },
                            leading: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: widget.primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color: widget.primaryColor.withOpacity(0.3)),
                              ),
                              child: Text(
                                '#${user.codigo.toString().padLeft(3, '0')}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: widget.primaryColor,
                                ),
                              ),
                            ),
                            title: Text(
                              user.nome.toUpperCase(),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              'Login: ${user.login.toUpperCase()}',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade600),
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                user.categoria.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),

              const Divider(height: 1),

              // Rodapé com atalhos idênticos à unitPermissoesSenhas do Delphi
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(14)),
                ),
                child: Row(
                  children: [
                    const Text('ESC - Sair',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12)),
                    const SizedBox(width: 16),
                    const Text('ENTER - Selecionar',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12)),
                    const Spacer(),
                    ElevatedButton.icon(
                      onPressed: _usuariosFiltrados.isEmpty
                          ? null
                          : () => Navigator.pop(
                              context, _usuariosFiltrados[_selectedIndex]),
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Selecionar'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.primaryColor,
                        foregroundColor: Colors.white,
                      ),
                    ),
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
