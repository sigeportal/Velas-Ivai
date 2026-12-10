import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdv_portal/Models/cliente_model.dart';
import 'package:pdv_portal/Services/ClienteService.dart';
import 'package:pdv_portal/Utils/input_formatters.dart';
import 'package:pdv_portal/Utils/UpperCaseTextFormatter.dart';

class CadastroRapidoClienteDialog extends StatefulWidget {
  final Color primaryColor;

  const CadastroRapidoClienteDialog({
    Key? key,
    required this.primaryColor,
  }) : super(key: key);

  static Future<Cliente?> show(BuildContext context, {required Color primaryColor}) {
    return showDialog<Cliente?>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CadastroRapidoClienteDialog(primaryColor: primaryColor),
    );
  }

  @override
  State<CadastroRapidoClienteDialog> createState() =>
      _CadastroRapidoClienteDialogState();
}

class _CadastroRapidoClienteDialogState
    extends State<CadastroRapidoClienteDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nomeController = TextEditingController();
  final _dataNascController = TextEditingController();
  final _celularController = TextEditingController();
  final _cpfCnpjController = TextEditingController();

  final _nomeFocus = FocusNode();
  final _dataNascFocus = FocusNode();
  final _celularFocus = FocusNode();
  final _cpfFocus = FocusNode();

  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _nomeFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _dataNascController.dispose();
    _celularController.dispose();
    _cpfCnpjController.dispose();

    _nomeFocus.dispose();
    _dataNascFocus.dispose();
    _celularFocus.dispose();
    _cpfFocus.dispose();
    super.dispose();
  }

  Future<void> _selecionarDataNascimento() async {
    try {
      final DateTime now = DateTime.now();
      DateTime initial = DateTime(now.year - 25, now.month, now.day);
      if (_dataNascController.text.trim().length == 10) {
        try {
          final parts = _dataNascController.text.split('/');
          if (parts.length == 3) {
            final parsed = DateTime(
              int.parse(parts[2]),
              int.parse(parts[1]),
              int.parse(parts[0]),
            );
            if (parsed.isBefore(now)) {
              initial = parsed;
            }
          }
        } catch (_) {}
      }

      final DateTime? picked = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(1920),
        lastDate: now,
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: widget.primaryColor,
                onPrimary: Colors.white,
                surface: Colors.white,
                onSurface: Colors.black87,
              ),
            ),
            child: child!,
          );
        },
      );

      if (picked != null) {
        final formatted = DateFormat('dd/MM/yyyy').format(picked);
        setState(() {
          _dataNascController.text = formatted;
        });
        _celularFocus.requestFocus();
      }
    } catch (_) {}
  }

  Future<void> _salvarCliente() async {
    if (!_formKey.currentState!.validate()) return;

    final nome = _nomeController.text.trim();
    final dataNasc = _dataNascController.text.trim();
    final celular = _celularController.text.trim();
    final cpfCnpj = _cpfCnpjController.text.trim();

    int datanascInt = 0;
    if (dataNasc.isNotEmpty) {
      try {
        final parts = dataNasc.replaceAll('/', '').replaceAll('-', '');
        if (parts.length == 8) {
          // Converte DDMMYYYY em inteiro ou timestamp caso aplicável
          datanascInt = int.tryParse(parts) ?? 0;
        }
      } catch (_) {}
    }

    setState(() => _salvando = true);

    try {
      final payload = ClienteService.montarPayloadClienteBasico(
        nome: nome,
        celular: celular,
        dataNascimento: dataNasc,
        datanascInt: datanascInt,
        cpfCnpj: cpfCnpj,
      );

      final novoCliente = await ClienteService.criarCliente(payload);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cliente "${novoCliente.nome}" cadastrado com sucesso!'),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.pop(context, novoCliente);
    } catch (e) {
      if (!mounted) return;
      setState(() => _salvando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao cadastrar cliente: $e'),
          backgroundColor: Colors.red.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (!_salvando) Navigator.pop(context);
        },
        const SingleActivator(LogicalKeyboardKey.f10): () {
          if (!_salvando) _salvarCliente();
        },
      },
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: widget.primaryColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.person_add_alt_1_rounded,
                  color: widget.primaryColor, size: 24),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cadastro Rápido de Cliente',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      color: Colors.black87,
                    ),
                  ),
                  Text(
                    'Preencha os dados essenciais para vincular à venda',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.grey),
              onPressed: _salvando ? null : () => Navigator.pop(context),
            ),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),

                  // 1. NOME COMPLETO (OBRIGATÓRIO)
                  const Text(
                    'Nome Completo *',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _nomeController,
                    focusNode: _nomeFocus,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [UpperCaseTextFormatter()],
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Ex: Maria Silva / João Oliveira',
                      prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: widget.primaryColor, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Informe o nome do cliente';
                      }
                      if (val.trim().length < 2) {
                        return 'Nome muito curto';
                      }
                      return null;
                    },
                    onFieldSubmitted: (_) => _dataNascFocus.requestFocus(),
                  ),

                  const SizedBox(height: 14),

                  // 2. LINHA COM DATA DE NASCIMENTO E NÚMERO DE CELULAR
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // DATA DE NASCIMENTO
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Data de Nascimento',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _dataNascController,
                              focusNode: _dataNascFocus,
                              keyboardType: TextInputType.number,
                              inputFormatters: [DataInputFormatter()],
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                              decoration: InputDecoration(
                                hintText: 'DD/MM/AAAA',
                                prefixIcon: const Icon(Icons.cake_outlined, size: 20),
                                suffixIcon: IconButton(
                                  icon: const Icon(Icons.calendar_month_rounded, size: 20),
                                  tooltip: 'Selecionar no calendário',
                                  onPressed: _selecionarDataNascimento,
                                ),
                                filled: true,
                                fillColor: Colors.grey.shade50,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: Colors.grey.shade300),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: Colors.grey.shade300),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: widget.primaryColor, width: 2),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              ),
                              onFieldSubmitted: (_) => _celularFocus.requestFocus(),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 12),

                      // NÚMERO CELULAR / WHATSAPP
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Número de Celular *',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _celularController,
                              focusNode: _celularFocus,
                              keyboardType: TextInputType.phone,
                              inputFormatters: [TelefoneInputFormatter()],
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                              decoration: InputDecoration(
                                hintText: '(00) 00000-0000',
                                prefixIcon: const Icon(Icons.phone_android_rounded, size: 20),
                                filled: true,
                                fillColor: Colors.grey.shade50,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: Colors.grey.shade300),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: Colors.grey.shade300),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: widget.primaryColor, width: 2),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              ),
                              onFieldSubmitted: (_) => _cpfFocus.requestFocus(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // 3. CPF / CNPJ (OPCIONAL)
                  const Text(
                    'CPF / CNPJ (Opcional)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _cpfCnpjController,
                    focusNode: _cpfFocus,
                    keyboardType: TextInputType.number,
                    inputFormatters: [CpfCnpjInputFormatter()],
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: '000.000.000-00',
                      prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: widget.primaryColor, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                    onFieldSubmitted: (_) => _salvarCliente(),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _salvando ? null : () => Navigator.pop(context),
            child: const Text('Cancelar (Esc)',
                style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            icon: _salvando
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.check_circle_rounded, size: 18),
            label: Text(
              _salvando ? 'Salvando...' : 'Salvar e Vincular (F10)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            onPressed: _salvando ? null : _salvarCliente,
          ),
        ],
      ),
    );
  }
}
