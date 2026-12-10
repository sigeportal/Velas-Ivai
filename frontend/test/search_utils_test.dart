import 'package:flutter_test/flutter_test.dart';
import 'package:pdv_portal/Utils/search_utils.dart';

void main() {
  group('normalizarTextoBusca', () {
    test('remove acentos e converte para minúsculas', () {
      expect(normalizarTextoBusca('Vela Aromática São João'), 'vela aromatica sao joao');
      expect(normalizarTextoBusca('AÇÚCAR CRISTAL 5KG'), 'acucar cristal 5kg');
    });
  });

  group('matchBuscaMultiTermo', () {
    test('encontra termos fora de ordem e sem acento', () {
      const campos = ['VELA VOTIVA 7 DIAS PARAFINA', '1042', '7891234567890', 'REF-7D', 'IVAÍ'];
      expect(matchBuscaMultiTermo('vela 7', campos), isTrue);
      expect(matchBuscaMultiTermo('7 dias votiva', campos), isTrue);
      expect(matchBuscaMultiTermo('ivai vela', campos), isTrue);
      expect(matchBuscaMultiTermo('ref-7d', campos), isTrue);
      expect(matchBuscaMultiTermo('vela 99', campos), isFalse);
    });
  });

  group('formatarQuantidade', () {
    test('formata inteiros sem casas e decimais com vírgula até 3 casas', () {
      expect(formatarQuantidade(1), '1');
      expect(formatarQuantidade(2.0), '2');
      expect(formatarQuantidade(0.5), '0,5');
      expect(formatarQuantidade(0.25), '0,25');
      expect(formatarQuantidade(1.375), '1,375');
      expect(formatarQuantidade(1.200), '1,2');
    });
  });
}
