import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdv_portal/Components/AuthPermissionDialog.dart';
import 'package:pdv_portal/Models/transferencia_cd_model.dart';
import 'package:pdv_portal/Services/TransferenciaCdService.dart';
import 'package:pdv_portal/Services/ZebraPrinterService.dart';

class ConferenciaTransferenciaDialog extends StatefulWidget {
  final TransferenciaCD transferencia;
  final Color primaryColor;

  const ConferenciaTransferenciaDialog({
    Key? key,
    required this.transferencia,
    required this.primaryColor,
  }) : super(key: key);

  @override
  State<ConferenciaTransferenciaDialog> createState() =>
      _ConferenciaTransferenciaDialogState();
}

class _ConferenciaTransferenciaDialogState
    extends State<ConferenciaTransferenciaDialog> {
  final _service = TransferenciaCdService();
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final _obsGeralController = TextEditingController();

  late List<TransferenciaItemCD> _itens;
  late List<TextEditingController> _qtdControllers;
  late List<TextEditingController> _obsControllers;

  bool _carregando = true;
  bool _processandoRecepcao = false;

  @override
  void initState() {
    super.initState();
    _itens = [];
    _qtdControllers = [];
    _obsControllers = [];
    _obsGeralController.text = widget.transferencia.obs;
    _carregarItens();
  }

  @override
  void dispose() {
    _obsGeralController.dispose();
    for (var c in _qtdControllers) {
      c.dispose();
    }
    for (var c in _obsControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _carregarItens() async {
    List<TransferenciaItemCD> lista = widget.transferencia.itens;
    if (lista.isEmpty) {
      lista = await _service.fetchItensTransferencia(widget.transferencia.id);
    } else {
      await _service.enriquecerItensComCatalogo(lista);
    }

    if (!mounted) return;
    setState(() {
      _itens = lista;
      _qtdControllers = lista
          .map((item) =>
              TextEditingController(text: item.quantidadeConferida.toStringAsFixed(2)))
          .toList();
      _obsControllers = lista
          .map((item) => TextEditingController(text: item.justificativa))
          .toList();
      _carregando = false;
    });
  }

  void _conferirTodos() {
    setState(() {
      for (int i = 0; i < _itens.length; i++) {
        _itens[i].quantidadeConferida = _itens[i].quantidade;
        _itens[i].confersOk = true;
        _qtdControllers[i].text = _itens[i].quantidade.toStringAsFixed(2);
      }
    });
  }

  bool get _possuiDivergencias {
    for (var item in _itens) {
      if (item.quantidadeConferida != item.quantidade) {
        return true;
      }
    }
    return false;
  }

  Future<void> _confirmarRecepcao() async {
    // 1. Validação de senha e permissão de supervisor/gerente
    final autorizado = await AuthPermissionDialog.checkPermission(
      context,
      'PERM_RECEBER_TRANSFERENCIA',
      title: 'Autorização para Recebimento de Carga',
      description:
          'Faça login com perfil de supervisor para conferir e integrar os produtos da transferência ao estoque local.',
    );
    if (!autorizado) return;

    // 2. Alerta caso haja divergências (Aceite Parcial)
    if (_possuiDivergencias) {
      final aceitarParcial = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
              SizedBox(width: 10),
              Text('Aceite Parcial de Carga',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          content: const Text(
            'Foram identificadas divergências entre as quantidades enviadas pela Matriz (CD) e as quantidades conferidas localmente.\n\nDeseja confirmar o recebimento parcial com as justificativas apontadas?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Revisar Itens', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar Aceite Parcial',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (aceitarParcial != true) return;
    }

    setState(() => _processandoRecepcao = true);

    try {
      final statusFinal = _possuiDivergencias ? 'PARCIAL' : 'RECEBIDO';
      const usuarioLogado = 'SUPERVISOR';

      // Atualiza os modelos com os valores dos controladores
      for (int i = 0; i < _itens.length; i++) {
        _itens[i].quantidadeConferida =
            double.tryParse(_qtdControllers[i].text.replaceAll(',', '.')) ??
                _itens[i].quantidade;
        _itens[i].justificativa = _obsControllers[i].text.trim();
      }

      // 1. Grava no banco local do PDV (Incrementa estoque dos produtos)
      final resLocal = await _service.recepcionarNoPdvLocal(
        transferencia: widget.transferencia,
        itensConferidos: _itens,
        usuario: usuarioLogado,
        statusFinal: statusFinal,
        obs: _obsGeralController.text.trim(),
      );

      // 2. Notifica o Centro de Distribuição em segundo plano
      await _service.atualizarStatusNoCd(
        transferencia: widget.transferencia,
        itensConferidos: _itens,
        statusFinal: statusFinal,
        usuario: usuarioLogado,
        obs: _obsGeralController.text.trim(),
      );

      if (!mounted) return;

      final bool jaRecebida = resLocal['jaRecebida'] == true;
      final cadastrados = resLocal['cadastrados'] ?? 0;
      final incrementados = resLocal['incrementados'] ?? _itens.length;

      if (jaRecebida) {
        await showDialog(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: const [
                Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 30),
                SizedBox(width: 10),
                Text('Já Recepcionada!',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'A transferência #${widget.transferencia.id} já havia sido recepcionada no PDV.',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '• O estoque NÃO foi alterado novamente para evitar duplicações.',
                        style: TextStyle(
                            color: Colors.orange.shade900,
                            fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '• Você pode reimprimir as etiquetas Zebra caso necessário.',
                        style: TextStyle(color: Colors.orange.shade800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.blue.shade800,
                  side: BorderSide(color: Colors.blue.shade300),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  _abrirDialogoImpressaoZebra();
                },
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                label: const Text('🖨️ Imprimir Etiquetas Zebra',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade700,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Concluir',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
        Navigator.pop(context, true);
        return;
      }

      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.check_circle_rounded, color: Colors.green, size: 30),
              SizedBox(width: 10),
              Text('Carga Recepcionada!',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Transferência #${widget.transferencia.id} finalizada com status $statusFinal.',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• $incrementados produto(s) com estoque incrementado.',
                        style: TextStyle(color: Colors.green.shade900, fontWeight: FontWeight.bold)),
                    if (cadastrados > 0)
                      Text('• $cadastrados novo(s) produto(s) inserido(s) no catálogo.',
                          style: TextStyle(color: Colors.green.shade900, fontWeight: FontWeight.bold)),
                    Text('• Histórico de entrada de mercadorias gravado com sucesso.',
                        style: TextStyle(color: Colors.green.shade800)),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.blue.shade800,
                side: BorderSide(color: Colors.blue.shade300),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                Navigator.pop(context);
                _abrirDialogoImpressaoZebra();
              },
              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
              label: const Text('🖨️ Imprimir Etiquetas Zebra',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text('Concluir', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (!mounted) return;
      Navigator.pop(context, true); // Retorna sucesso para a página pai
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao recepcionar transferência: $e'),
          backgroundColor: Colors.red[800],
        ),
      );
    } finally {
      if (mounted) setState(() => _processandoRecepcao = false);
    }
  }

  /// Abre diálogo especializado para impressão de etiquetas Zebra dos itens aceitos
  void _abrirDialogoImpressaoZebra() {
    showDialog(
      context: context,
      builder: (ctx) => _ImprimirEtiquetasZebraModal(
        itens: _itens.where((i) => i.quantidadeConferida > 0).toList(),
        transferenciaId: widget.transferencia.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.transferencia;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Container(
        width: 1080,
        height: 720,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            // CABEÇALHO MODERNO
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: widget.primaryColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.local_shipping_rounded,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Conferência de Carga - Transferência #${t.id}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        'Origem: Matriz CD (Unidade #${t.origem}) • Emissão: ${t.data} ${t.numeroNf.isNotEmpty ? "• NF: " + t.numeroNf : ""}',
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // BARRA DE AÇÕES RÁPIDAS
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              color: Colors.grey.shade100,
              child: Row(
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal.shade700,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: _conferirTodos,
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('Conferir Todos (OK)',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 16),
                  if (_possuiDivergencias)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber.shade400),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              color: Colors.amber.shade900, size: 18),
                          const SizedBox(width: 6),
                          Text('Divergências detectadas - Aceite Parcial ativado',
                              style: TextStyle(
                                  color: Colors.amber.shade900,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12)),
                        ],
                      ),
                    ),
                  const Spacer(),
                  Text(
                    '${_itens.length} itens na carga',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),

            // TABELA DE CONFERÊNCIA ITEM A ITEM
            Expanded(
              child: _carregando
                  ? Center(child: CircularProgressIndicator(color: widget.primaryColor))
                  : _itens.isEmpty
                      ? const Center(child: Text('Nenhum item encontrado nesta transferência.'))
                      : ListView.separated(
                          padding: const EdgeInsets.all(20),
                          itemCount: _itens.length,
                          separatorBuilder: (_, __) => const Divider(height: 16),
                          itemBuilder: (context, index) {
                            final item = _itens[index];
                            final hasDiff = item.quantidadeConferida != item.quantidade;

                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: hasDiff ? Colors.amber.shade50 : Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: hasDiff ? Colors.amber.shade400 : Colors.grey.shade300,
                                  width: hasDiff ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  // Código / EAN
                                  Container(
                                    width: 75,
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade200,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '#${item.produtoId}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold, fontSize: 12),
                                    ),
                                  ),
                                  const SizedBox(width: 14),

                                  // Descrição do Produto
                                  Expanded(
                                    flex: 4,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.nome.isNotEmpty
                                              ? item.nome
                                              : (item.produtoId == 2
                                                  ? 'CAMISA FEM. BOTAO'
                                                  : (item.produtoId == 1
                                                      ? 'CONJ. LISTRADO FEM. ADULTO'
                                                      : 'Produto #${item.produtoId}')),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 15,
                                            color: Colors.black87,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'EAN: ${item.codbarra.isNotEmpty ? item.codbarra : "S/ EAN"} • NCM: ${item.ncm.isNotEmpty ? item.ncm : "61091000"} • CFOP: ${item.cfop} • Valor: ${_currency.format(item.valor)}',
                                          style: TextStyle(
                                              fontSize: 11.5, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Qtd Enviada CD
                                  Container(
                                    width: 90,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        const Text('Enviada',
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.grey)),
                                        Text(
                                          '${item.quantidade.toStringAsFixed(2)} ${item.embalagem}',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: Colors.black87),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Qtd Conferida (Editável)
                                  SizedBox(
                                    width: 110,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        const Text('Conferida',
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.grey)),
                                        SizedBox(
                                          height: 36,
                                          child: TextFormField(
                                            controller: _qtdControllers[index],
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                    decimal: true),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                              color: hasDiff
                                                  ? Colors.amber.shade900
                                                  : Colors.black87,
                                            ),
                                            decoration: InputDecoration(
                                              contentPadding: EdgeInsets.zero,
                                              border: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(6)),
                                              filled: true,
                                              fillColor: Colors.white,
                                            ),
                                            onChanged: (val) {
                                              setState(() {
                                                item.quantidadeConferida = double.tryParse(
                                                        val.replaceAll(',', '.')) ??
                                                    item.quantidade;
                                                item.confersOk =
                                                    item.quantidadeConferida == item.quantidade;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),

                                  // Botão Rápido de OK
                                  IconButton(
                                    tooltip: 'Marcar como conferido OK',
                                    icon: Icon(
                                      item.confersOk
                                          ? Icons.check_circle
                                          : Icons.check_circle_outline,
                                      color: item.confersOk
                                          ? Colors.green.shade600
                                          : Colors.grey.shade400,
                                      size: 26,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        item.quantidadeConferida = item.quantidade;
                                        item.confersOk = true;
                                        _qtdControllers[index].text =
                                            item.quantidade.toStringAsFixed(2);
                                      });
                                    },
                                  ),
                                  const SizedBox(width: 8),

                                  // Campo de Justificativa / Observação do Item
                                  Expanded(
                                    flex: 3,
                                    child: SizedBox(
                                      height: 36,
                                      child: TextField(
                                        controller: _obsControllers[index],
                                        style: const TextStyle(fontSize: 12),
                                        decoration: InputDecoration(
                                          hintText: 'Obs / Justificativa de avaria...',
                                          hintStyle: TextStyle(
                                              fontSize: 11, color: Colors.grey.shade400),
                                          contentPadding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 0),
                                          border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(6)),
                                          filled: true,
                                          fillColor: Colors.white,
                                        ),
                                        onChanged: (val) => item.justificativa = val,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),

            // RODAPÉ COM RESUMO E BOTÕES DE AÇÃO
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                border: Border(top: BorderSide(color: Colors.grey.shade300)),
              ),
              child: Row(
                children: [
                  TextButton(
                    onPressed: _processandoRecepcao ? null : () => Navigator.pop(context),
                    child: const Text('Esc - Fechar',
                        style: TextStyle(
                            color: Colors.grey, fontWeight: FontWeight.bold, fontSize: 14)),
                  ),
                  const Spacer(),
                  if (widget.transferencia.isRecebido)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.green.shade100,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.green.shade400),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified_rounded, color: Colors.green.shade900, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Carga Já Recepcionada (Estoque Atualizado)',
                            style: TextStyle(
                              color: Colors.green.shade900,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            _possuiDivergencias ? Colors.orange.shade800 : Colors.green.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 2,
                      ),
                      onPressed: _processandoRecepcao ? null : _confirmarRecepcao,
                      icon: _processandoRecepcao
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.check_circle_outline, size: 20),
                      label: Text(
                        _processandoRecepcao
                            ? 'Processando Carga...'
                            : _possuiDivergencias
                                ? 'F10 - Aceitar Transferência Parcial'
                                : 'F10 - Confirmar Recepção de Carga',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Modal especializada para impressão de etiquetas Zebra (ZPL)
class _ImprimirEtiquetasZebraModal extends StatefulWidget {
  final List<TransferenciaItemCD> itens;
  final int transferenciaId;

  const _ImprimirEtiquetasZebraModal({
    Key? key,
    required this.itens,
    required this.transferenciaId,
  }) : super(key: key);

  @override
  State<_ImprimirEtiquetasZebraModal> createState() =>
      _ImprimirEtiquetasZebraModalState();
}

class _ImprimirEtiquetasZebraModalState
    extends State<_ImprimirEtiquetasZebraModal> {
  String _tipoConexao = 'REDE';
  final _ipController = TextEditingController(text: '192.168.1.200');
  final _portController = TextEditingController(text: '9100');
  final _usbController = TextEditingController();
  final Map<int, int> _quantidades = {};
  final Set<int> _selecionados = {};
  List<String> _impressorasWindows = [];
  bool _imprimindo = false;
  final _money = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  @override
  void initState() {
    super.initState();
    for (final item in widget.itens) {
      final qtd = item.quantidadeConferida.toInt();
      _quantidades[item.produtoId] = qtd > 0 ? qtd : 1;
      _selecionados.add(item.produtoId);
    }
    _carregarConfiguracoes();
  }

  Future<void> _carregarConfiguracoes() async {
    final prefs = await SharedPreferences.getInstance();
    final tipo = prefs.getString('printer_tipo_zebra') ?? 'REDE';
    final ip = prefs.getString('printer_ip_zebra') ?? '192.168.1.200';
    final porta = prefs.getString('printer_porta_zebra') ?? '9100';
    final usb = prefs.getString('printer_usb_zebra') ?? '';

    List<String> windowsPrinters = [];
    if (!kIsWeb && Platform.isWindows) {
      try {
        windowsPrinters = await ZebraPrinterService.getInstalledWindowsPrinters();
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _tipoConexao = tipo;
        _ipController.text = ip;
        _portController.text = porta;
        _usbController.text = usb;
        _impressorasWindows = windowsPrinters;
        if (_usbController.text.isEmpty && windowsPrinters.isNotEmpty) {
          final zebraFound = windowsPrinters.firstWhere(
            (p) => p.toLowerCase().contains('zebra') || p.toLowerCase().contains('zdesigner'),
            orElse: () => windowsPrinters.first,
          );
          _usbController.text = zebraFound;
        }
      });
    }
  }

  @override
  void dispose() {
    _ipController.dispose();
    _portController.dispose();
    _usbController.dispose();
    super.dispose();
  }

  int get _totalEtiquetas {
    int total = 0;
    for (final id in _selecionados) {
      total += _quantidades[id] ?? 0;
    }
    return total;
  }

  Future<void> _dispararImpressao() async {
    final ip = _ipController.text.trim();
    final port = int.tryParse(_portController.text.trim()) ?? 9100;
    final usb = _usbController.text.trim();

    if (_tipoConexao == 'REDE' && ip.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o endereço IP da impressora Zebra.')),
      );
      return;
    }
    if (_tipoConexao == 'USB' && usb.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione uma impressora USB instalada.')),
      );
      return;
    }

    final itensParaImpressao = <Map<String, dynamic>>[];
    for (final item in widget.itens) {
      if (_selecionados.contains(item.produtoId)) {
        final qtd = _quantidades[item.produtoId] ?? 1;
        if (qtd > 0) {
          itensParaImpressao.add({
            'nome': item.nome.isNotEmpty ? item.nome : 'PRODUTO #${item.produtoId}',
            'preco': item.valor,
            'codbarra': item.codbarra.isNotEmpty ? item.codbarra : item.produtoId.toString(),
            'sku': item.produtoId.toString(),
            'quantidade': qtd,
          });
        }
      }
    }

    if (itensParaImpressao.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhum item selecionado para impressão.')),
      );
      return;
    }

    setState(() => _imprimindo = true);

    try {
      final sucesso = await ZebraPrinterService.printProductLabelsAuto(
        items: itensParaImpressao,
        tipoConexao: _tipoConexao,
        ip: ip,
        port: port,
        nomeImpressoraUsb: usb,
      );

      if (!mounted) return;

      if (sucesso) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green.shade800,
            content: Text('$_totalEtiquetas etiqueta(s) enviada(s) para a impressora Zebra com sucesso!'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade800,
          content: Text('Erro ao imprimir etiquetas Zebra: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _imprimindo = false);
    }
  }

  Future<void> _salvarZplTxt() async {
    final itensParaImpressao = <Map<String, dynamic>>[];
    for (final item in widget.itens) {
      if (_selecionados.contains(item.produtoId)) {
        final qtd = _quantidades[item.produtoId] ?? 1;
        if (qtd > 0) {
          itensParaImpressao.add({
            'nome': item.nome.isNotEmpty ? item.nome : 'PRODUTO #${item.produtoId}',
            'preco': item.valor,
            'codbarra': item.codbarra.isNotEmpty ? item.codbarra : item.produtoId.toString(),
            'sku': item.produtoId.toString(),
            'quantidade': qtd,
          });
        }
      }
    }

    if (itensParaImpressao.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhum item selecionado para exportar ZPL.')),
      );
      return;
    }

    final codTra = widget.transferenciaId.toString();
    final result = await ZebraPrinterService.saveProductLabelsToTxtFile(
      itensParaImpressao,
      customFileName: 'etiquetas_transferencia_${codTra}.txt',
    );

    if (!mounted) return;

    if (result['success'] == true) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.green.shade700, size: 28),
              const SizedBox(width: 10),
              const Text('ZPL Salvo com Sucesso!', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('O arquivo com o código ZPL para as etiquetas foi gerado:', style: TextStyle(fontSize: 14)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: SelectableText(
                  result['path'] ?? '',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'monospace'),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Você pode abrir este arquivo .txt no Bloco de Notas ou enviá-lo diretamente para a impressora Zebra para testes.',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade800,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade800,
          content: Text(result['message'] ?? 'Erro ao salvar arquivo TXT.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 720,
        height: 620,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // CABEÇALHO
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.qr_code_2_rounded, color: Colors.blue.shade800, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Impressão de Etiquetas Zebra (ZPL)',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Transferência #${widget.transferenciaId} • Total: $_totalEtiquetas etiquetas selecionadas',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(height: 24),

            // CONFIGURAÇÃO DA IMPRESSORA (INTERFACE & DESTINO)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text('Interface:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(width: 10),
                      ChoiceChip(
                        label: const Text('Rede (TCP/IP)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        selected: _tipoConexao == 'REDE',
                        onSelected: (val) {
                          if (val) setState(() => _tipoConexao = 'REDE');
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('USB / Windows Spooler', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        selected: _tipoConexao == 'USB',
                        onSelected: (val) {
                          if (val) setState(() => _tipoConexao = 'USB');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_tipoConexao == 'REDE')
                    Row(
                      children: [
                        const Icon(Icons.router, size: 18, color: Colors.black87),
                        const SizedBox(width: 8),
                        const Text('IP:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: SizedBox(
                            height: 36,
                            child: TextField(
                              controller: _ipController,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              decoration: InputDecoration(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                                filled: true,
                                fillColor: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Text('Porta:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 1,
                          child: SizedBox(
                            height: 36,
                            child: TextField(
                              controller: _portController,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              decoration: InputDecoration(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                                filled: true,
                                fillColor: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        const Icon(Icons.usb, size: 18, color: Colors.black87),
                        const SizedBox(width: 8),
                        const Text('Impressora:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: SizedBox(
                            height: 38,
                            child: _impressorasWindows.isNotEmpty
                                ? DropdownButtonFormField<String>(
                                    value: _impressorasWindows.contains(_usbController.text)
                                        ? _usbController.text
                                        : null,
                                    items: _impressorasWindows.map((p) {
                                      return DropdownMenuItem(
                                        value: p,
                                        child: Text(p, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val != null) setState(() => _usbController.text = val);
                                    },
                                    decoration: InputDecoration(
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                                      filled: true,
                                      fillColor: Colors.white,
                                    ),
                                  )
                                : TextField(
                                    controller: _usbController,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                    decoration: InputDecoration(
                                      hintText: 'Nome da impressora USB Windows',
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                                      filled: true,
                                      fillColor: Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // LISTA DE ITENS
            Expanded(
              child: ListView.separated(
                itemCount: widget.itens.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = widget.itens[index];
                  final isChecked = _selecionados.contains(item.produtoId);
                  final qtdAtual = _quantidades[item.produtoId] ?? 1;

                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                    color: isChecked ? Colors.transparent : Colors.grey.shade100,
                    child: Row(
                      children: [
                        Checkbox(
                          value: isChecked,
                          onChanged: (val) {
                            setState(() {
                              if (val == true) {
                                _selecionados.add(item.produtoId);
                              } else {
                                _selecionados.remove(item.produtoId);
                              }
                            });
                          },
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text('#${item.produtoId}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.nome.isNotEmpty ? item.nome : 'Produto #${item.produtoId}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: isChecked ? Colors.black87 : Colors.grey,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'EAN: ${item.codbarra.isNotEmpty ? item.codbarra : "S/ EAN"} • ${_money.format(item.valor)}',
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline, size: 20),
                              onPressed: isChecked && qtdAtual > 1
                                  ? () => setState(() => _quantidades[item.produtoId] = qtdAtual - 1)
                                  : null,
                            ),
                            Container(
                              width: 44,
                              alignment: Alignment.center,
                              child: Text(
                                '$qtdAtual',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_circle_outline, size: 20),
                              onPressed: isChecked
                                  ? () => setState(() => _quantidades[item.produtoId] = qtdAtual + 1)
                                  : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // RODAPÉ
            Row(
              children: [
                TextButton(
                  onPressed: _imprimindo ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.blue.shade900,
                    side: BorderSide(color: Colors.blue.shade300),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  onPressed: _imprimindo || _totalEtiquetas == 0 ? null : _salvarZplTxt,
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('Salvar ZPL (.TXT)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade800,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _imprimindo || _totalEtiquetas == 0 ? null : _dispararImpressao,
                  icon: _imprimindo
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.print_rounded, size: 20),
                  label: Text(
                    _imprimindo ? 'Enviando ZPL...' : 'Imprimir $_totalEtiquetas Etiquetas (Zebra)',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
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
