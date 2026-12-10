import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../Services/PixService.dart';
import '../Services/PrinterService.dart';

/// Resultado retornado ao fechar o diálogo PIX.
class PixDialogResult {
  final bool pago;
  final String txid;
  final String e2e;
  final String copiaECola;

  PixDialogResult({
    required this.pago,
    required this.txid,
    required this.e2e,
    required this.copiaECola,
  });
}

/// Modal de cobrança PIX com QR Code dinâmico.
/// Exibe o QR Code gerado pelo PSP via ACBrPIXCD e faz polling do status até
/// o pagamento ser confirmado, então fecha automaticamente com sucesso.
class PixQrCodeDialog extends StatefulWidget {
  final double valor;
  final String? nomeCliente;
  final String? cpfCnpj;
  final String? identificadorVenda;
  final int expiracaoSegundos;

  const PixQrCodeDialog({
    Key? key,
    required this.valor,
    this.nomeCliente,
    this.cpfCnpj,
    this.identificadorVenda,
    this.expiracaoSegundos = 3600,
  }) : super(key: key);

  @override
  State<PixQrCodeDialog> createState() => _PixQrCodeDialogState();

  /// Abre o diálogo e aguarda o resultado. Retorna [PixDialogResult] ou null se cancelado.
  static Future<PixDialogResult?> show(
    BuildContext context, {
    required double valor,
    String? nomeCliente,
    String? cpfCnpj,
    String? identificadorVenda,
  }) {
    return showDialog<PixDialogResult>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PixQrCodeDialog(
        valor: valor,
        nomeCliente: nomeCliente,
        cpfCnpj: cpfCnpj,
        identificadorVenda: identificadorVenda,
      ),
    );
  }
}

class _PixQrCodeDialogState extends State<PixQrCodeDialog>
    with TickerProviderStateMixin {
  // Estados
  bool _carregando = true;
  bool _pago = false;
  bool _cancelado = false;
  bool _cancelando = false; // feedback visual imediato ao cancelar
  bool _erro = false;
  String _mensagemErro = '';

  // Dados da cobrança
  String _txid = '';
  String _copiaECola = '';
  String _e2e = '';

  // Timer/Polling
  Timer? _pollingTimer;
  int _segundosRestantes = 3600;
  int _tentativas = 0;
  static const int _maxTentativas = 180; // 180 x 2.5s = 7.5 minutos

  // Animações
  late AnimationController _pulseController;
  late AnimationController _checkController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _checkAnimation;

  @override
  void initState() {
    super.initState();
    _segundosRestantes = widget.expiracaoSegundos;

    // Animação pulsante (aguardando pagamento)
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
    _pulseAnimation =
        Tween<double>(begin: 0.85, end: 1.0).animate(_pulseController);

    // Animação de check (pagamento confirmado)
    _checkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _checkAnimation = CurvedAnimation(
      parent: _checkController,
      curve: Curves.elasticOut,
    );

    // Iniciar geração da cobrança
    _gerarCobranca();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _pulseController.dispose();
    _checkController.dispose();
    super.dispose();
  }

  Future<void> _gerarCobranca() async {
    setState(() {
      _carregando = true;
      _erro = false;
    });
    try {
      final cobranca = await PixService.instance.gerarCobranca(
        valor: widget.valor,
        identificador: widget.identificadorVenda ?? '',
        nomeDevedor: widget.nomeCliente ?? '',
        cpfCnpj: widget.cpfCnpj ?? '',
        expiracao: widget.expiracaoSegundos,
      );
      setState(() {
        _txid = cobranca.txid;
        _copiaECola = cobranca.copiaECola;
        _carregando = false;
        _segundosRestantes = widget.expiracaoSegundos;
      });
      _iniciarPolling();
    } catch (e) {
      setState(() {
        _carregando = false;
        _erro = true;
        _mensagemErro = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  void _iniciarPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(milliseconds: 2500), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _tentativas++;
      if (_tentativas > _maxTentativas) {
        timer.cancel();
        setState(() {
          _erro = true;
          _mensagemErro = 'Tempo de espera esgotado. Tente novamente.';
        });
        return;
      }
      setState(() {
        if (_segundosRestantes > 0) _segundosRestantes -= 3;
      });
      _consultarStatus();
    });
  }

  Future<void> _consultarStatus() async {
    if (_txid.isEmpty) return;
    try {
      final status = await PixService.instance.consultarStatus(_txid);
      if (!mounted) return;

      if (status.pago) {
        _pollingTimer?.cancel();
        setState(() {
          _pago = true;
          _e2e = status.e2e;
        });
        _checkController.forward();
        // Fecha automaticamente após animação de sucesso
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) {
          Navigator.of(context).pop(PixDialogResult(
            pago: true,
            txid: _txid,
            e2e: _e2e,
            copiaECola: _copiaECola,
          ));
        }
      } else if (status.status == 'CANCELADA' || status.status == 'CANCELADA_PSP') {
        _pollingTimer?.cancel();
        setState(() {
          _cancelado = true;
          _mensagemErro = 'Cobrança cancelada pelo PSP.';
        });
      }
    } catch (_) {
      // Ignora erros de consulta individuais e tenta na próxima iteração
    }
  }

  Future<void> _copiarCodigo() async {
    if (_copiaECola.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _copiaECola));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 8),
              Text('Código PIX copiado!'),
            ],
          ),
          backgroundColor: Color(0xFF00BFA6),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _cancelarCobranca() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancelar PIX?'),
        content: const Text('Deseja cancelar esta cobrança PIX?\nO QR Code será invalidado.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Não'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sim, cancelar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    // 1. Para o polling imediatamente
    _pollingTimer?.cancel();

    // 2. Mostra feedback visual de cancelamento (não bloqueia a UI)
    if (mounted) {
      setState(() => _cancelando = true);
    }

    // 3. Tenta cancelar no backend (fire-and-forget com timeout)
    try {
      if (_txid.isNotEmpty) {
        await PixService.instance
            .cancelarCobranca(_txid)
            .timeout(const Duration(seconds: 8));
      }
    } catch (_) {
      // Ignora erro do cancelamento — o QR já está inativado pelo timeout
    }

    // 4. Fecha o diálogo independente do resultado da API
    if (mounted) {
      Navigator.of(context).pop(null);
    }
  }

  String _formatarTempo(int segundos) {
    final m = segundos ~/ 60;
    final s = segundos % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _formatarValor(double v) {
    return 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      elevation: 16,
      child: Container(
        width: 440,
        constraints: const BoxConstraints(maxHeight: 680),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: Colors.white,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            Flexible(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF00BFA6), Color(0xFF00897B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.pix, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pagamento via PIX',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _formatarValor(widget.valor),
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          // Badge de status (oculto durante cancelamento)
          if (!_pago && !_carregando && !_erro && !_cancelando)
            ScaleTransition(
              scale: _pulseAnimation,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.amber,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _formatarTempo(_segundosRestantes),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_cancelando) return _buildCancelando();
    if (_carregando) return _buildCarregando();
    if (_erro || _cancelado) return _buildErro();
    if (_pago) return _buildPago();
    return _buildQRCode();
  }

  Widget _buildCancelando() {
    return Padding(
      padding: const EdgeInsets.all(48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              shape: BoxShape.circle,
            ),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(
                color: Colors.red,
                strokeWidth: 3,
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Cancelando cobrança PIX...',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Aguarde. O QR Code está sendo invalidado.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _buildCarregando() {
    return const Padding(
      padding: EdgeInsets.all(48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Color(0xFF00BFA6)),
          SizedBox(height: 20),
          Text(
            'Gerando cobrança PIX...',
            style: TextStyle(fontSize: 16, color: Colors.black54),
          ),
          SizedBox(height: 8),
          Text(
            'Aguarde a confirmação do banco.',
            style: TextStyle(fontSize: 13, color: Colors.black38),
          ),
        ],
      ),
    );
  }

  Widget _buildErro() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 64),
          const SizedBox(height: 16),
          const Text(
            'Erro ao processar PIX',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            _mensagemErro,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54, fontSize: 14),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(null),
                child: const Text('Fechar'),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00BFA6)),
                onPressed: _gerarCobranca,
                icon: const Icon(Icons.refresh, color: Colors.white),
                label: const Text('Tentar novamente', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPago() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScaleTransition(
            scale: _checkAnimation,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: const Color(0xFF00BFA6).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle, color: Color(0xFF00BFA6), size: 80),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Pagamento Confirmado!',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.green[700],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _formatarValor(widget.valor),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: Color(0xFF00897B),
            ),
          ),
          const SizedBox(height: 8),
          if (widget.nomeCliente != null && widget.nomeCliente!.isNotEmpty)
            Text(
              widget.nomeCliente!,
              style: const TextStyle(fontSize: 15, color: Colors.black54),
            ),
          const SizedBox(height: 8),
          const Text(
            'Fechando automaticamente...',
            style: TextStyle(color: Colors.black38, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildQRCode() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Informações do cliente
          if (widget.nomeCliente != null && widget.nomeCliente!.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.person_outline, color: Color(0xFF00BFA6), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.nomeCliente!,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Instrução
          const Text(
            'Aponte a câmera do celular para o QR Code',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 14),

          // QR Code
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF00BFA6), width: 2),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF00BFA6).withOpacity(0.12),
                  blurRadius: 16,
                  spreadRadius: 2,
                ),
              ],
            ),
            padding: const EdgeInsets.all(12),
            child: _copiaECola.isNotEmpty
                ? QrImageView(
                    data: _copiaECola,
                    version: QrVersions.auto,
                    size: 220,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF00897B),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF004D40),
                    ),
                  )
                : const SizedBox(
                    width: 220,
                    height: 220,
                    child: Center(child: CircularProgressIndicator()),
                  ),
          ),
          const SizedBox(height: 16),

          // Status pulsante
          ScaleTransition(
            scale: _pulseAnimation,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, color: Colors.amber.shade600, size: 10),
                  const SizedBox(width: 8),
                  const Text(
                    'Aguardando pagamento do cliente...',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Botões de ação
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF00BFA6)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _copiarCodigo,
                  icon: const Icon(Icons.copy, color: Color(0xFF00BFA6), size: 18),
                  label: const Text(
                    'Copiar\nPIX',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF00897B), fontSize: 12, height: 1.2),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF25D366)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _copiaECola.isNotEmpty ? _enviarWhatsApp : null,
                  icon: const Icon(Icons.send, color: Color(0xFF25D366), size: 18),
                  label: const Text(
                    'WhatsApp',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF25D366), fontSize: 12),
                  ),
                ),
              ),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF1976D2)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _copiaECola.isNotEmpty ? _imprimirQrCode80mm : null,
                  icon: const Icon(Icons.print, color: Color(0xFF1976D2), size: 18),
                  label: const Text(
                    'Imprimir\n80mm',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF1976D2), fontSize: 11, height: 1.1),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.grey.shade400),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _cancelarCobranca,
                  icon: Icon(Icons.close, color: Colors.grey.shade600, size: 18),
                  label: Text(
                    'Cancelar',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _imprimirQrCode80mm() async {
    if (_copiaECola.isEmpty) return;
    try {
      final ok = await PrinterService.printPixQrCode(
        valor: widget.valor,
        copiaECola: _copiaECola,
        txid: _txid,
        nomeCliente: widget.nomeCliente,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok
                ? 'QR Code impresso na impressora 80mm!'
                : 'Falha ao comunicar com a impressora de 80mm.'),
            backgroundColor: ok ? const Color(0xFF00BFA6) : Colors.red,
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao imprimir: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _enviarWhatsApp() async {
    // Copia para clipboard e orienta o usuário
    await Clipboard.setData(ClipboardData(text: _copiaECola));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Código PIX copiado! Cole no WhatsApp do cliente.'),
          backgroundColor: Color(0xFF25D366),
          duration: Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
