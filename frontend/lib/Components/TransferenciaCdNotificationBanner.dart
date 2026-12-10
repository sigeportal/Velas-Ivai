import 'package:flutter/material.dart';
import 'package:pdv_portal/Components/ConferenciaTransferenciaDialog.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Models/transferencia_cd_model.dart';
import 'package:pdv_portal/Services/TransferenciaCdService.dart';

class TransferenciaCdNotificationBanner extends StatefulWidget {
  final VoidCallback? onRecepcaoConcluida;

  const TransferenciaCdNotificationBanner({
    Key? key,
    this.onRecepcaoConcluida,
  }) : super(key: key);

  @override
  State<TransferenciaCdNotificationBanner> createState() =>
      _TransferenciaCdNotificationBannerState();
}

class _TransferenciaCdNotificationBannerState
    extends State<TransferenciaCdNotificationBanner> {
  final _service = TransferenciaCdService();
  TransferenciaCD? _transferenciaPendente;
  bool _dispensado = false;

  @override
  void initState() {
    super.initState();
    _verificarTransferencias();
  }

  Future<void> _verificarTransferencias() async {
    if (!ConfigController.instance.isCdConfigurado) {
      if (mounted) {
        setState(() {
          _transferenciaPendente = null;
          _dispensado = true;
        });
      }
      return;
    }

    try {
      final list = await _service.fetchTransferenciasPendentes(statusFiltro: 'PENDENTE');
      final pendentes = list.where((t) => t.isPendente).toList();

      if (!mounted) return;
      setState(() {
        _transferenciaPendente = pendentes.isNotEmpty ? pendentes.first : null;
      });
    } catch (_) {}
  }

  void _abrirConferencia() async {
    if (_transferenciaPendente == null) return;

    final primaryColor = Colors.orange.shade800;
    final sucesso = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ConferenciaTransferenciaDialog(
        transferencia: _transferenciaPendente!,
        primaryColor: primaryColor,
      ),
    );

    if (sucesso == true) {
      if (mounted) {
        setState(() {
          _transferenciaPendente = null;
          _dispensado = true;
        });
      }
      if (widget.onRecepcaoConcluida != null) {
        widget.onRecepcaoConcluida!();
      }
      _verificarTransferencias();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_transferenciaPendente == null || _dispensado) {
      return const SizedBox.shrink();
    }

    final t = _transferenciaPendente!;
    final origemTexto = t.origemNome.isNotEmpty ? t.origemNome : 'Unidade #${t.origem}';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFB74D), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withOpacity(0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.orange.shade100,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.info_outline_rounded,
                color: Color(0xFFE65100), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Atenção: Nova transferência #${t.id} enviada pela unidade [$origemTexto] está pendente de recepção e conferência!',
              style: const TextStyle(
                color: Color(0xFFE65100),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE65100),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              elevation: 1,
            ),
            onPressed: _abrirConferencia,
            icon: const Icon(Icons.fact_check_rounded, size: 16),
            label: const Text('Conferir Agora',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Fechar notificação',
            icon: const Icon(Icons.close, color: Color(0xFFE65100), size: 18),
            onPressed: () => setState(() => _dispensado = true),
          ),
        ],
      ),
    );
  }
}
