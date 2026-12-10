import 'package:flutter/material.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/transferencia_cd_model.dart';
import 'package:pdv_portal/Services/TransferenciaCdService.dart';
import 'package:pdv_portal/Components/ConferenciaTransferenciaDialog.dart';

class RecepcaoTransferenciasPage extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const RecepcaoTransferenciasPage({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<RecepcaoTransferenciasPage> createState() => _RecepcaoTransferenciasPageState();
}

class _RecepcaoTransferenciasPageState extends State<RecepcaoTransferenciasPage> {
  final _service = TransferenciaCdService();
  final _buscaController = TextEditingController();

  List<TransferenciaCD> _transferencias = [];
  bool _carregando = true;
  String _statusFiltro = 'PENDENTE'; // PENDENTE / EM TRÂNSITO por padrão
  int _filialSelecionada = 6; // 6 - RIO BRILHANTE ou 0 para Todas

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
    _filialSelecionada = ConfigController.instance.cdFilialCodigo.value;
    if (_filialSelecionada <= 0) {
      _filialSelecionada = 6; // Padrão filial destino
    }

    if (!ConfigController.instance.isCdConfigurado) {
      _carregando = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _abrirConfiguracaoCd(obrigatorio: true);
      });
    } else {
      _carregarTransferencias();
    }
  }

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  Future<void> _carregarTransferencias() async {
    if (!ConfigController.instance.isCdConfigurado) {
      setState(() {
        _transferencias = [];
        _carregando = false;
      });
      return;
    }

    setState(() => _carregando = true);
    try {
      final list = await _service.fetchTransferenciasPendentes(
        filialFiltro: _filialSelecionada,
        statusFiltro: _statusFiltro,
      );
      if (!mounted) return;
      setState(() {
        _transferencias = list;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _carregando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Falha ao consultar transferências do CD: $e'),
          backgroundColor: Colors.red[800],
        ),
      );
    }
  }

  void _abrirConferencia(TransferenciaCD transferencia) async {
    final primaryColor = _getPrimaryColor();
    final sucesso = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ConferenciaTransferenciaDialog(
        transferencia: transferencia,
        primaryColor: primaryColor,
      ),
    );

    if (sucesso == true) {
      _carregarTransferencias();
    }
  }

  void _abrirConfiguracaoCd({bool obrigatorio = false}) {
    final urlController = TextEditingController(text: ConfigController.instance.cdApiBaseUrl.value);
    final filialController = TextEditingController(text: _filialSelecionada > 0 ? _filialSelecionada.toString() : '6');

    showDialog(
      context: context,
      barrierDismissible: !obrigatorio,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.settings_input_component, color: Colors.blueAccent),
            SizedBox(width: 10),
            Text('Configurar Conexão CD', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Informe a URL da API da Matriz / Centro de Distribuição e a filial para recepção:'),
            const SizedBox(height: 16),
            TextField(
              controller: urlController,
              decoration: const InputDecoration(
                labelText: 'URL da API do CD',
                hintText: 'http://192.168.1.100:9000 ou https://cd.sigeportal.com.br',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: filialController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Código da Filial / Unidade no CD',
                hintText: 'Ex: 6 para Rio Brilhante, 5 para Douradina...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          if (!obrigatorio)
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
            ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final newUrl = urlController.text.trim();
              final newFilial = int.tryParse(filialController.text.trim()) ?? 6;

              if (newUrl.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Por favor, informe uma URL válida para a API do CD.')),
                );
                return;
              }

              setState(() {
                _filialSelecionada = newFilial;
              });

              await ConfigController.instance.saveCdConfig(newUrl, newFilial);

              if (!mounted) return;
              Navigator.pop(ctx);
              _carregarTransferencias();
            },
            child: const Text('Salvar Conexão', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  List<DropdownMenuItem<int>> _buildDropdownFiliais() {
    final Map<int, String> opcoes = {
      0: 'Todas as Filiais',
      1: 'Filial: 1 - MATRIZ',
      5: 'Filial: 5 - CD DOURADINA',
      6: 'Filial: 6 - RIO BRILHANTE',
    };

    if (!opcoes.containsKey(_filialSelecionada)) {
      opcoes[_filialSelecionada] = 'Filial: $_filialSelecionada - UNIDADE $_filialSelecionada';
    }

    return opcoes.entries
        .map((e) => DropdownMenuItem<int>(
              value: e.key,
              child: Text(e.value),
            ))
        .toList();
  }

  Widget _buildStatusBadge(String status) {
    Color bg = Colors.blue.shade100;
    Color fg = Colors.blue.shade900;
    IconData icon = Icons.local_shipping_rounded;

    final st = status.toUpperCase().trim();
    if (st.contains('RECEBIDO')) {
      bg = Colors.green.shade100;
      fg = Colors.green.shade900;
      icon = Icons.check_circle_rounded;
    } else if (st.contains('PARCIAL')) {
      bg = Colors.orange.shade100;
      fg = Colors.orange.shade900;
      icon = Icons.rule_rounded;
    } else {
      bg = Colors.blue.shade50;
      fg = Colors.blue.shade800;
      icon = Icons.local_shipping_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: fg, size: 14),
          const SizedBox(width: 4),
          Text(
            status,
            style: TextStyle(color: fg, fontWeight: FontWeight.bold, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildTipoBadge(String tipo) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inventory_2_outlined, color: Colors.brown, size: 13),
          const SizedBox(width: 4),
          Text(
            tipo.isNotEmpty ? tipo : 'Não Fiscal',
            style: const TextStyle(color: Colors.brown, fontWeight: FontWeight.bold, fontSize: 11),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();
    final transferenciasPendentes = _transferencias.where((t) => t.isPendente).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // BANNER DE NOTIFICAÇÃO DA CENTRAL (SE HOUVER TRANSFERÊNCIA PENDENTE)
              if (transferenciasPendentes.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFFB74D)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, color: Color(0xFFE65100), size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Atenção: Nova transferência #${transferenciasPendentes.first.id} enviada pela unidade [${transferenciasPendentes.first.origemNome}] está pendente de recepção e conferência!',
                          style: const TextStyle(
                            color: Color(0xFFE65100),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE65100),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                        onPressed: () => _abrirConferencia(transferenciasPendentes.first),
                        child: const Text('Conferir Agora', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ],
                  ),
                ),

              // CABEÇALHO SUPERIOR COM SELETOR DE FILIAL E ATALHOS
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    )
                  ],
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.menu, color: Colors.black87),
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
                    const SizedBox(width: 6),
                    Expanded(
                      child: Row(
                        children: [
                          Icon(Icons.sync_alt_rounded, color: primaryColor, size: 24),
                          const SizedBox(width: 8),
                          const Text(
                            "Controle do Centro de Distribuição",
                            style: TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),

                    // SELETOR DE FILIAL ATUAL
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: _filialSelecionada,
                          isDense: true,
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87, fontSize: 12),
                          items: _buildDropdownFiliais(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _filialSelecionada = val);
                              _carregarTransferencias();
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    IconButton(
                      tooltip: 'Configurar Conexão CD',
                      icon: Icon(Icons.settings_ethernet_rounded, color: Colors.grey[700]),
                      onPressed: _abrirConfiguracaoCd,
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey.shade100,
                        foregroundColor: Colors.black87,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                      onPressed: _carregarTransferencias,
                      icon: const Icon(Icons.sync_rounded, size: 16),
                      label: const Text('Sincronizar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ],
                ),
              ),

              // FILTROS DE STATUS (PENDENTES / EM TRÂNSITO, RECEBIDAS, PARCIAL, TODAS)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Text('Filtrar Status: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(width: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        {'label': 'Em Trânsito / Pendentes', 'key': 'PENDENTE'},
                        {'label': 'Recebidas', 'key': 'RECEBIDO'},
                        {'label': 'Parciais', 'key': 'PARCIAL'},
                        {'label': 'Todas', 'key': 'TODAS'},
                      ].map((item) {
                        final isSel = _statusFiltro == item['key'];
                        return ChoiceChip(
                          label: Text(
                            item['label']!,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: isSel ? Colors.white : Colors.black87,
                            ),
                          ),
                          selected: isSel,
                          selectedColor: primaryColor,
                          onSelected: (val) {
                            if (val) {
                              setState(() => _statusFiltro = item['key']!);
                              _carregarTransferencias();
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

              // LISTAGEM DE TRANSFERÊNCIAS EM FORMATO TABULAR/CARDS
              Expanded(
                child: _carregando
                    ? Center(child: CircularProgressIndicator(color: primaryColor))
                    : _transferencias.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.markunread_mailbox_outlined, size: 80, color: Colors.grey[300]),
                                const SizedBox(height: 16),
                                Text('Nenhuma transferência pendente para a filial selecionada.',
                                    style: TextStyle(fontSize: 16, color: Colors.grey[600], fontWeight: FontWeight.bold)),
                                const SizedBox(height: 6),
                                Text('Filial configurada: #$_filialSelecionada',
                                    style: const TextStyle(color: Colors.grey)),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: _transferencias.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final transf = _transferencias[index];

                              return Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.grey.shade200),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.03),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    )
                                  ],
                                ),
                                padding: const EdgeInsets.all(16.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    // Cod. Lote
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.orange.shade200),
                                      ),
                                      child: Text(
                                        '#${transf.id}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: Colors.orange.shade900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),

                                    // Tipo (Não Fiscal / Fiscal)
                                    _buildTipoBadge(transf.tipoFiscal),
                                    const SizedBox(width: 16),

                                    // Origem
                                    Expanded(
                                      flex: 3,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Origem',
                                              style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
                                          Text(
                                            transf.origemNome.isNotEmpty ? transf.origemNome : '${transf.origem} - CD DOURADINA',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                        ],
                                      ),
                                    ),

                                    // Destino
                                    Expanded(
                                      flex: 3,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Destino',
                                              style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
                                          Text(
                                            transf.destinoNome.isNotEmpty ? transf.destinoNome : '${transf.destino} - RIO BRILHANTE',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                        ],
                                      ),
                                    ),

                                    // Data Envio
                                    Expanded(
                                      flex: 2,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Data Envio',
                                              style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
                                          Text(
                                            transf.data.isNotEmpty ? transf.data : '07/08/2026',
                                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                          ),
                                        ],
                                      ),
                                    ),

                                    // Status
                                    Expanded(
                                      flex: 2,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Status',
                                              style: TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
                                          const SizedBox(height: 2),
                                          _buildStatusBadge(transf.status),
                                        ],
                                      ),
                                    ),

                                    // Botões de Ações (Itens, Receber)
                                    Row(
                                      children: [
                                        if (transf.isRecebido)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: Colors.green.shade50,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: Colors.green.shade300),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.check_circle_rounded, size: 16, color: Colors.green.shade800),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'Carga Recebida',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: Colors.green.shade900,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )
                                        else
                                          ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.green.shade50,
                                              foregroundColor: Colors.green.shade800,
                                              elevation: 0,
                                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(8),
                                                side: BorderSide(color: Colors.green.shade300),
                                              ),
                                            ),
                                            onPressed: () => _abrirConferencia(transf),
                                            icon: const Icon(Icons.verified_outlined, size: 16),
                                            label: const Text(
                                              'Receber',
                                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                            ),
                                          ),
                                      ],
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
    );
  }
}
