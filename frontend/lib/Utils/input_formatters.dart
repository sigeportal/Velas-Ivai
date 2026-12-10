import 'package:flutter/services.dart';

/// Formatador de Data de Nascimento (DD/MM/AAAA)
class DataInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digitsOnly = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
    final length = digitsOnly.length;

    if (length > 8) {
      return oldValue;
    }

    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < length; i++) {
      buffer.write(digitsOnly[i]);
      if ((i == 1 || i == 3) && i != length - 1) {
        buffer.write('/');
      }
    }

    final string = buffer.toString();
    return TextEditingValue(
      text: string,
      selection: TextSelection.collapsed(offset: string.length),
    );
  }
}

/// Formatador dinâmico de Telefone e Celular ((00) 0000-0000 ou (00) 00000-0000)
class TelefoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digitsOnly = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
    final length = digitsOnly.length;

    if (length > 11) {
      return oldValue;
    }

    final StringBuffer buffer = StringBuffer();

    if (length > 0) {
      buffer.write('(');
      if (length <= 2) {
        buffer.write(digitsOnly);
      } else {
        buffer.write(digitsOnly.substring(0, 2));
        buffer.write(') ');

        if (length <= 6) {
          buffer.write(digitsOnly.substring(2));
        } else if (length <= 10) {
          // Formato fixo: (00) 0000-0000
          buffer.write(digitsOnly.substring(2, 6));
          buffer.write('-');
          buffer.write(digitsOnly.substring(6));
        } else {
          // Formato celular: (00) 00000-0000
          buffer.write(digitsOnly.substring(2, 7));
          buffer.write('-');
          buffer.write(digitsOnly.substring(7));
        }
      }
    }

    final string = buffer.toString();
    return TextEditingValue(
      text: string,
      selection: TextSelection.collapsed(offset: string.length),
    );
  }
}

/// Formatador dinâmico de CPF (000.000.000-00) ou CNPJ (00.000.000/0000-00)
class CpfCnpjInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digitsOnly = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
    final length = digitsOnly.length;

    if (length > 14) {
      return oldValue;
    }

    final StringBuffer buffer = StringBuffer();

    if (length <= 11) {
      // CPF: 000.000.000-00
      for (int i = 0; i < length; i++) {
        buffer.write(digitsOnly[i]);
        if ((i == 2 || i == 5) && i != length - 1) {
          buffer.write('.');
        } else if (i == 8 && i != length - 1) {
          buffer.write('-');
        }
      }
    } else {
      // CNPJ: 00.000.000/0000-00
      for (int i = 0; i < length; i++) {
        buffer.write(digitsOnly[i]);
        if ((i == 1 || i == 4) && i != length - 1) {
          buffer.write('.');
        } else if (i == 7 && i != length - 1) {
          buffer.write('/');
        } else if (i == 11 && i != length - 1) {
          buffer.write('-');
        }
      }
    }

    final string = buffer.toString();
    return TextEditingValue(
      text: string,
      selection: TextSelection.collapsed(offset: string.length),
    );
  }
}
