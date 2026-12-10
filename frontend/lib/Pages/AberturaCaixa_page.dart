import 'package:flutter/material.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Controller/Caixa.Controller.dart';
import 'package:pdv_portal/Controller/usuario_controller.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:provider/provider.dart';

class AberturaCaixaPage extends StatefulWidget {
  const AberturaCaixaPage({Key? key}) : super(key: key);

  @override
  State<AberturaCaixaPage> createState() => _AberturaCaixaPageState();
}

class _AberturaCaixaPageState extends State<AberturaCaixaPage> {
  final TextEditingController _valorController = TextEditingController();
  bool _isProcessando = false;

  Color _getPrimaryColor() {
    final hexString = ConfigController.instance.primaryColorHex.value;
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return Constants.primaryColor;
    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);
    return value != null ? Color(value) : Constants.primaryColor;
  }

  Color _getTextColorForBackground(Color bg) {
    return bg.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;
  }

  @override
  void dispose() {
    _valorController.dispose();
    super.dispose();
  }

  Future<void> _abrirCaixa() async {
    setState(() => _isProcessando = true);

    try {
      // Obtém o ID do funcionário logado
      final usuarioController =
          Provider.of<UsuarioController>(context, listen: false);
      final idFuncionario = usuarioController.usuarioLogado.codigo;

      // Chama o controller passando o valor e o ID do funcionário
      bool sucesso = await CaixaController.instance.abrirCaixa(idFuncionario);

      if (!mounted) return;
      setState(() => _isProcessando = false);

      if (sucesso) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Caixa aberto com sucesso!',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white)),
              backgroundColor: Colors.green),
        );
        Navigator.pop(context); // Fecha o modal
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: const Text(
                  'Erro ao comunicar com o servidor para abrir o caixa.',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white)),
              backgroundColor: Colors.red[800]),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', ''),
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.white)),
            backgroundColor: Colors.red[800]),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();
    final textColorOnPrimary = _getTextColorForBackground(primaryColor);

    return AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.grey.shade400, width: 2)),
      backgroundColor: Colors.white,
      contentPadding: EdgeInsets.all(20.0),
      content: SizedBox(
        width: 450,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: const BorderRadius.all(Radius.circular(18.0)),
              ),
              child: Column(
                children: [
                  Icon(Icons.point_of_sale,
                      size: 60, color: textColorOnPrimary),
                  const SizedBox(height: 16),
                  Text(
                    'Abertura de Caixa',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: textColorOnPrimary),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isProcessando
                              ? null
                              : () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              side: const BorderSide(
                                  color: Colors.black87, width: 2),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12))),
                          child: const Text('Cancelar',
                              style: TextStyle(
                                  color: Colors.black87,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900)),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: textColorOnPrimary,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _isProcessando ? null : _abrirCaixa,
                          child: _isProcessando
                              ? SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                      color: textColorOnPrimary,
                                      strokeWidth: 3))
                              : const Text('Confirmar Abertura',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ],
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
