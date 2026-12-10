import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/cliente_model.dart';
import 'package:pdv_portal/Services/ClienteService.dart';
import 'package:pdv_portal/Components/AuthPermissionDialog.dart';
import 'package:pdv_portal/Components/CadastroRapidoClienteDialog.dart';
import 'package:pdv_portal/Utils/input_formatters.dart';

// =========================================================================
// FORMATADOR CUSTOMIZADO PARA MÁSCARA DINÂMICA DE CPF E CNPJ
// =========================================================================
class CpfCnpjFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    String text = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (text.length > 14) text = text.substring(0, 14);

    String formatted = '';
    if (text.length <= 11) {
      for (int i = 0; i < text.length; i++) {
        if (i == 3 || i == 6)
          formatted += '.';
        else if (i == 9) formatted += '-';
        formatted += text[i];
      }
    } else {
      for (int i = 0; i < text.length; i++) {
        if (i == 2 || i == 5)
          formatted += '.';
        else if (i == 8)
          formatted += '/';
        else if (i == 12) formatted += '-';
        formatted += text[i];
      }
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class ClientesPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const ClientesPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<ClientesPage> createState() => _ClientesPageState();
}

class _ClientesPageState extends State<ClientesPage> {
  final TextEditingController _buscaController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;
  int _searchToken = 0;

  // Paginação e Estado
  List<Cliente> _clientes = <Cliente>[];
  bool _carregando = false;
  bool _carregandoMais = false;
  bool _hasMore = true;
  int _page = 1;
  final int _limit = 20; // Quantidade de registros por página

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
    _carregarClientes(reset: true);

    // Listener para o Infinite Scroll
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        if (!_carregandoMais && _hasMore && !_carregando) {
          _carregarClientes(reset: false);
        }
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _buscaController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Método principal de carregamento da API com Paginação
  Future<void> _carregarClientes({bool reset = false}) async {
    _searchToken++;
    final currentToken = _searchToken;

    if (reset) {
      if (mounted) {
        setState(() {
          _page = 1;
          _hasMore = true;
          _clientes.clear();
          _carregando = true;
        });
      }
    } else {
      if (mounted) setState(() => _carregandoMais = true);
    }

    try {
      final lista = await ClienteService.obterClientes(
        page: _page,
        limit: _limit,
        busca: _buscaController.text.trim(),
      );

      if (!mounted || currentToken != _searchToken) return;

      if (mounted) {
        setState(() {
          if (reset) {
            _clientes = lista;
          } else {
            _clientes.addAll(lista);
          }

          // Verifica se a API retornou menos que o limite. Se sim, chegamos ao fim dos registros.
          if (lista.length < _limit) {
            _hasMore = false;
          } else {
            _page++;
          }
        });
      }
    } catch (e) {
      if (!mounted || currentToken != _searchToken) return;
      _mostrarErro(e.toString());
    } finally {
      if (mounted && currentToken == _searchToken) {
        setState(() {
          _carregando = false;
          _carregandoMais = false;
        });
      }
    }
  }

  /// Acionado ao digitar na barra de pesquisa (Debounce para não sobrecarregar a API)
  void _onBuscaChanged(String termo) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _carregarClientes(reset: true);
    });
  }

  Future<void> _abrirFormulario({Cliente? cliente}) async {
    final codigoPermissao = cliente == null ? 'PERM_CAD_CLIENTE_INSERIR' : 'PERM_CAD_CLIENTE_EDITAR';
    final titulo = cliente == null ? 'Autorização para Cadastrar Cliente' : 'Autorização para Editar Cliente';
    final descricao = cliente == null
        ? 'Faça login com perfil de supervisor para cadastrar novos clientes.'
        : 'Faça login com perfil de supervisor para editar clientes cadastrados.';

    final autorizado = await AuthPermissionDialog.checkPermission(
      context,
      codigoPermissao,
      title: titulo,
      description: descricao,
    );
    if (!autorizado) return;

    final primaryColor = _getPrimaryColor();
    final salvo = await showDialog<bool>(
      context: context,
      builder: (_) => _ClienteFormDialog(
        cliente: cliente,
        primaryColor: primaryColor,
      ),
    );

    if (salvo == true) {
      _mostrarSucesso(cliente == null
          ? 'Cliente registado com sucesso.'
          : 'Cliente atualizado com sucesso.');
      _carregarClientes(reset: true); // Recarrega do zero após criar/editar
    }
  }

  Future<void> _confirmarExclusao(Cliente cliente) async {
    final autorizado = await AuthPermissionDialog.checkPermission(
      context,
      'PERM_CAD_CLIENTE_EXCLUIR',
      title: 'Autorização para Excluir Cliente',
      description: 'Faça login com perfil de supervisor para excluir clientes do sistema.',
    );
    if (!autorizado) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Excluir cliente',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
            'Deseja excluir permanentemente o cliente ${cliente.nome}? Esta ação não pode ser desfeita.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      await ClienteService.deletarCliente(cliente.codigo);
      _mostrarSucesso('Cliente excluído com sucesso.');
      _carregarClientes(reset: true); // Atualiza a lista após deletar
    } catch (e) {
      _mostrarErro(e.toString());
    }
  }

  void _mostrarErro(String mensagem) {
    final texto = mensagem.replaceFirst('Exception: ', '');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          backgroundColor: Colors.red[800],
          behavior: SnackBarBehavior.floating,
          content: Row(children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(child: Text(texto))
          ])),
    );
  }

  void _mostrarSucesso(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          backgroundColor: Colors.green[800],
          behavior: SnackBarBehavior.floating,
          content: Row(children: [
            const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(child: Text(mensagem))
          ])),
    );
  }

  Future<void> _abrirCadastroRapido() async {
    final autorizado = await AuthPermissionDialog.checkPermission(
      context,
      'PERM_CAD_CLIENTE_INSERIR',
      title: 'Autorização para Cadastrar Cliente',
      description: 'Faça login com perfil de supervisor para cadastrar novos clientes.',
    );
    if (!autorizado) return;

    final novoCliente = await CadastroRapidoClienteDialog.show(
      context,
      primaryColor: _getPrimaryColor(),
    );

    if (novoCliente != null) {
      _mostrarSucesso('Cliente ${novoCliente.nome} cadastrado com sucesso!');
      _carregarClientes(reset: true);
    }
  }

  Widget _buildCustomHeader() {
    final primaryColor = _getPrimaryColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.menu, color: Colors.black87),
            tooltip: 'Menu Principal',
            onPressed: () {
              FocusScope.of(context).unfocus();
              if (widget.onOpenDrawer != null)
                widget.onOpenDrawer!();
              else {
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
                Icon(Icons.people_alt, color: primaryColor, size: 24),
                const SizedBox(width: 10),
                const Text("Gestão de Clientes",
                    style: TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.bold,
                        fontSize: 18),
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => _abrirCadastroRapido(),
            icon: const Icon(Icons.person_add_rounded, size: 18),
            label: const Text(
              'Cadastro Rápido',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Icons.refresh, color: Colors.grey[700]),
            tooltip: 'Atualizar Lista',
            onPressed: () => _carregarClientes(reset: true),
          ),
        ],
      ),
    );
  }

  Widget _buildLista() {
    final primaryColor = _getPrimaryColor();

    if (_carregando) {
      return Center(child: CircularProgressIndicator(color: primaryColor));
    }

    if (_clientes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_search_outlined,
                size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text('Nenhum cliente encontrado.',
                style: TextStyle(fontSize: 16, color: Colors.grey[500])),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: 80), // Espaço pro botão flutuante
      itemCount: _clientes.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        // Se o índice for igual ao tamanho da lista, é hora de exibir o loading do Infinite Scroll
        if (index == _clientes.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 24.0),
            child:
                Center(child: CircularProgressIndicator(color: primaryColor)),
          );
        }

        final cliente = _clientes[index];
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2))
            ],
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: primaryColor.withOpacity(0.2),
              child: Text(
                cliente.nome.isNotEmpty ? cliente.nome[0].toUpperCase() : 'C',
                style: TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 18),
              ),
            ),
            title: Text(cliente.nome,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.black87)),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: Builder(builder: (_) {
                String dataNascText = '';
                if (cliente.datanasc > 0) {
                  final s = cliente.datanasc.toString().padLeft(8, '0');
                  if (s.length == 8) {
                    dataNascText = ' • Nasc: ${s.substring(0, 2)}/${s.substring(2, 4)}/${s.substring(4, 8)}';
                  }
                }
                return Text(
                  '${cliente.cnpj_cpf.isNotEmpty ? cliente.cnpj_cpf : 'Sem CPF/CNPJ'}$dataNascText • ${cliente.fone.isNotEmpty ? cliente.fone : (cliente.celular.isNotEmpty ? cliente.celular : 'Sem telefone')}',
                  style: TextStyle(color: Colors.grey[600]),
                );
              }),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(8)),
                  child: IconButton(
                    tooltip: 'Editar',
                    icon: Icon(Icons.edit, color: Colors.amber.shade700),
                    onPressed: () => _abrirFormulario(cliente: cliente),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8)),
                  child: IconButton(
                    tooltip: 'Excluir',
                    icon:
                        Icon(Icons.delete_outline, color: Colors.red.shade700),
                    onPressed: () => _confirmarExclusao(cliente),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // Fundo suave
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Novo Cliente',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              _buildCustomHeader(),

              // BARRA DE PESQUISA (Agora pesquisa direto no servidor)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: TextField(
                  controller: _buscaController,
                  onChanged: _onBuscaChanged,
                  onSubmitted: (_) => _carregarClientes(reset: true),
                  decoration: InputDecoration(
                    prefixIcon: Icon(Icons.search, color: primaryColor),
                    hintText: 'Buscar na nuvem por nome, CPF ou telefone...',
                    hintStyle: TextStyle(color: Colors.grey.shade400),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    suffixIcon: _buscaController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _debounce?.cancel();
                              _buscaController.clear();
                              _carregarClientes(reset: true);
                            },
                            icon: const Icon(Icons.close, color: Colors.grey),
                          )
                        : null,
                  ),
                ),
              ),

              Expanded(child: _buildLista()),
            ],
          ),
        ),
      ),
    );
  }
}

// =========================================================================
// NOVO WIDGET PARA O MODAL: EVITA O ERRO DE DISPOSE AO APERTAR 'ESC'
// =========================================================================
class _ClienteFormDialog extends StatefulWidget {
  final Cliente? cliente;
  final Color primaryColor;

  const _ClienteFormDialog({Key? key, this.cliente, required this.primaryColor})
      : super(key: key);

  @override
  State<_ClienteFormDialog> createState() => _ClienteFormDialogState();
}

class _ClienteFormDialogState extends State<_ClienteFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController nomeController;
  late final TextEditingController razaoController;
  late final TextEditingController cpfCnpjController;
  late final TextEditingController rgController;
  late final TextEditingController ieController;
  late final TextEditingController limiteController;
  late final TextEditingController telefoneController;
  late final TextEditingController celularController;
  late final TextEditingController emailController;
  late final TextEditingController cepController;
  late final TextEditingController enderecoController;
  late final TextEditingController numeroController;
  late final TextEditingController bairroController;
  late final TextEditingController cidadeController;
  late final TextEditingController ufController;
  late final TextEditingController dataNascController;
  late final TextEditingController obsController;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.cliente;
    nomeController = TextEditingController(text: c?.nome ?? '');
    razaoController = TextEditingController(text: c?.razao_social ?? '');
    cpfCnpjController = TextEditingController(text: c?.cnpj_cpf ?? '');
    rgController = TextEditingController(text: c?.rg ?? '');
    ieController = TextEditingController(text: c?.insc_estadual ?? '');
    limiteController = TextEditingController(
        text: c != null ? c.limite.toStringAsFixed(2) : '0.00');
    telefoneController = TextEditingController(text: c?.fone ?? '');
    celularController = TextEditingController(text: c?.celular ?? '');
    emailController = TextEditingController(text: c?.email ?? '');
    cepController = TextEditingController(text: c?.cep ?? '');
    enderecoController = TextEditingController(text: c?.endereco ?? '');
    numeroController = TextEditingController(text: c?.numero ?? '');
    bairroController = TextEditingController(text: c?.bairro ?? '');
    cidadeController = TextEditingController(text: c?.cidade ?? '');
    ufController = TextEditingController(text: c?.uf ?? '');
    obsController = TextEditingController(text: c?.obs ?? '');

    String dataNascStr = '';
    if (c != null && c.datanasc > 0) {
      final s = c.datanasc.toString().padLeft(8, '0');
      if (s.length == 8) {
        dataNascStr = '${s.substring(0, 2)}/${s.substring(2, 4)}/${s.substring(4, 8)}';
      }
    }
    dataNascController = TextEditingController(text: dataNascStr);
  }

  @override
  void dispose() {
    nomeController.dispose();
    razaoController.dispose();
    cpfCnpjController.dispose();
    rgController.dispose();
    ieController.dispose();
    limiteController.dispose();
    telefoneController.dispose();
    celularController.dispose();
    emailController.dispose();
    cepController.dispose();
    enderecoController.dispose();
    numeroController.dispose();
    bairroController.dispose();
    cidadeController.dispose();
    ufController.dispose();
    obsController.dispose();
    dataNascController.dispose();
    super.dispose();
  }

  bool _isCpfValido(String cpf) {
    if (cpf.length != 11 || RegExp(r'^(\d)\1*$').hasMatch(cpf)) return false;
    List<int> numbers = cpf.split('').map(int.parse).toList();
    int d1 = 0, d2 = 0;
    for (int i = 0; i < 9; i++) {
      d1 += numbers[i] * (10 - i);
      d2 += numbers[i] * (11 - i);
    }
    d1 = (d1 * 10) % 11;
    if (d1 == 10) d1 = 0;
    if (d1 != numbers[9]) return false;
    d2 += d1 * 2;
    d2 = (d2 * 10) % 11;
    if (d2 == 10) d2 = 0;
    return d2 == numbers[10];
  }

  bool _isCnpjValido(String cnpj) {
    if (cnpj.length != 14 || RegExp(r'^(\d)\1*$').hasMatch(cnpj)) return false;
    List<int> numbers = cnpj.split('').map(int.parse).toList();
    int calc(int length, List<int> weights) {
      int sum = 0;
      for (int i = 0; i < length; i++) sum += numbers[i] * weights[i];
      int rest = sum % 11;
      return rest < 2 ? 0 : 11 - rest;
    }

    int d1 = calc(12, [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]);
    if (d1 != numbers[12]) return false;
    int d2 = calc(13, [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]);
    return d2 == numbers[13];
  }

  String? _validarCpfCnpj(String? value) {
    if (value == null || value.trim().isEmpty) return null; // Campo opcional
    String numbers = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (numbers.length == 11)
      return _isCpfValido(numbers) ? null : 'CPF Inválido';
    else if (numbers.length == 14)
      return _isCnpjValido(numbers) ? null : 'CNPJ Inválido';
    else
      return 'Deve ter 11 (CPF) ou 14 (CNPJ) números';
  }

  void _salvar() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Verifique os campos obrigatórios ou inválidos.'),
            backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isSaving = true);

    final nome = nomeController.text.trim();
    double limiteCredito =
        double.tryParse(limiteController.text.replaceAll(',', '.')) ?? 0.0;

    final now = DateTime.now().toIso8601String();
    final payload = {
      'codigo': widget.cliente?.codigo ?? 0,
      'nome': nome,
      'razao_social': razaoController.text.trim().isEmpty
          ? nome
          : razaoController.text.trim(),
      'cnpj_cpf': cpfCnpjController.text.trim(),
      'rg': rgController.text.trim(),
      'insc_estadual': ieController.text.trim(),
      'fone': telefoneController.text.trim(),
      'celular': celularController.text.trim(),
      'email': emailController.text.trim(),
      'cep': cepController.text.trim(),
      'endereco': enderecoController.text.trim(),
      'numero': numeroController.text.trim(),
      'bairro': bairroController.text.trim(),
      'cidade': cidadeController.text.trim(),
      'uf': ufController.text.trim(),
      'obs': obsController.text.trim(),
      'datac': widget.cliente?.datac.toIso8601String() ?? now,
      'datau': now,
      'tipo':
          cpfCnpjController.text.replaceAll(RegExp(r'[^0-9]'), '').length > 11
              ? 'JURIDICA'
              : 'FISICA',
      'situacao': widget.cliente?.situacao ?? 'ATIVO',
      'limite': limiteCredito,
      'plano': widget.cliente?.plano ?? 1,
      'datanasc': () {
        if (dataNascController.text.trim().isNotEmpty) {
          final digits = dataNascController.text.replaceAll(RegExp(r'[^0-9]'), '');
          if (digits.length == 8) {
            return int.tryParse(digits) ?? (widget.cliente?.datanasc ?? 0);
          }
        }
        return widget.cliente?.datanasc ?? 0;
      }(),
      'pai': widget.cliente?.pai ?? '',
      'mae': widget.cliente?.mae ?? '',
      'fidelidade': widget.cliente?.fidelidade ?? 'Nenhuma',
      'desconto': widget.cliente?.desconto ?? 0,
      'conjuge': widget.cliente?.conjuge ?? '',
      'inadimplencia': widget.cliente?.inadimplencia ?? 0,
      'insc_municipal': widget.cliente?.insc_municipal ?? '',
      'cod_pais': widget.cliente?.cod_pais ?? 1058,
      'suframa': widget.cliente?.suframa ?? '',
      'complemento': widget.cliente?.complemento ?? '',
      'classificacao': widget.cliente?.classificacao ?? 0,
      'nota': widget.cliente?.nota ?? '',
      'classificacao2': widget.cliente?.classificacao2 ?? 0,
      'descontar': widget.cliente?.descontar ?? 'NÃO',
      'cadastro': widget.cliente?.cadastro ?? '',
      'data_u_a': widget.cliente?.data_u_a ?? 0,
      'bairroc': widget.cliente?.bairroc ?? '',
      'cidadec': widget.cliente?.cidadec ?? '',
      'limite_tit': widget.cliente?.limite_tit ?? 0,
      'tipo_entr': widget.cliente?.tipo_entr ?? 1,
      'abc': widget.cliente?.abc ?? '',
      'ordena_abc': widget.cliente?.ordena_abc ?? 0,
      'vencimento': widget.cliente?.vencimento ?? 0,
      'cid': widget.cliente?.cid ?? 0,
      'indic_ie': widget.cliente?.indic_ie ?? '',
      'pmr': widget.cliente?.pmr ?? 0,
    };

    try {
      if (widget.cliente == null) {
        await ClienteService.criarCliente(payload);
      } else {
        await ClienteService.atualizarCliente(payload);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text('Erro: ${e.toString().replaceFirst('Exception: ', '')}'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildSectionCard(
      {required String title,
      required IconData icon,
      required Widget content}) {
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
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: widget.primaryColor, size: 24),
              const SizedBox(width: 10),
              Text(title,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87)),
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
    List<TextInputFormatter>? formatters,
    String? Function(String?)? validator,
    String? helperText,
  }) {
    return SizedBox(
      width: width,
      child: TextFormField(
        controller: controller,
        style: const TextStyle(color: Colors.black87),
        keyboardType: isDecimal
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        inputFormatters: formatters,
        validator: validator ??
            (isRequired
                ? (value) {
                    if (value == null || value.trim().isEmpty)
                      return 'Campo obrigatório';
                    return null;
                  }
                : null),
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          filled: true,
          fillColor: Colors.grey[50],
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.all(24),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      backgroundColor: const Color(0xFFF5F7FA),
      title: Row(
        children: [
          Icon(widget.cliente == null ? Icons.person_add : Icons.edit,
              color: widget.primaryColor, size: 28),
          const SizedBox(width: 12),
          Text(widget.cliente == null ? 'Novo Cliente' : 'Editar Cliente',
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
        ],
      ),
      content: SizedBox(
        width: 800,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildSectionCard(
                  title: 'Identificação',
                  icon: Icons.badge_outlined,
                  content: Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _buildTextField(
                          label: '* Nome Completo / Fantasia',
                          controller: nomeController,
                          width: 350,
                          isRequired: true),
                      _buildTextField(
                          label: 'Razão Social',
                          controller: razaoController,
                          width: 350),
                      _buildTextField(
                        label: 'CPF / CNPJ',
                        controller: cpfCnpjController,
                        width: 200,
                        formatters: [CpfCnpjFormatter()],
                        validator: _validarCpfCnpj,
                      ),
                      _buildTextField(
                          label: 'RG', controller: rgController, width: 150),
                      _buildTextField(
                          label: 'Data de Nascimento (DD/MM/AAAA)',
                          controller: dataNascController,
                          width: 220,
                          formatters: [DataInputFormatter()]),
                      _buildTextField(
                          label: 'Inscrição Estadual',
                          controller: ieController,
                          width: 180),
                      _buildTextField(
                          label: 'Limite de Crédito (R\$)',
                          controller: limiteController,
                          width: 180,
                          isDecimal: true,
                          helperText: 'Ex: 1000.00'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildSectionCard(
                  title: 'Contato',
                  icon: Icons.contact_phone_outlined,
                  content: Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _buildTextField(
                          label: 'Telefone Fixo',
                          controller: telefoneController,
                          width: 180),
                      _buildTextField(
                          label: 'Celular',
                          controller: celularController,
                          width: 180),
                      _buildTextField(
                          label: 'E-mail',
                          controller: emailController,
                          width: 350),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildSectionCard(
                  title: 'Endereço e Observações',
                  icon: Icons.location_on_outlined,
                  content: Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _buildTextField(
                          label: 'C.P. / CEP',
                          controller: cepController,
                          width: 150),
                      _buildTextField(
                          label: 'Endereço / Rua',
                          controller: enderecoController,
                          width: 400),
                      _buildTextField(
                          label: 'Número',
                          controller: numeroController,
                          width: 120),
                      _buildTextField(
                          label: 'Bairro',
                          controller: bairroController,
                          width: 200),
                      _buildTextField(
                          label: 'Cidade',
                          controller: cidadeController,
                          width: 200),
                      _buildTextField(
                          label: 'UF', controller: ufController, width: 80),
                      _buildTextField(
                          label: 'Observações / Notas',
                          controller: obsController,
                          width: double.infinity),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar',
              style: TextStyle(
                  color: Colors.grey,
                  fontSize: 16,
                  fontWeight: FontWeight.bold)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.primaryColor,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            elevation: 0,
          ),
          onPressed: _isSaving ? null : _salvar,
          child: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : Text(
                  widget.cliente == null
                      ? 'Guardar Cliente'
                      : 'Guardar Alterações',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16)),
        ),
      ],
    );
  }
}
