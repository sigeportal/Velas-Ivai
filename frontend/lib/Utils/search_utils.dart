/// Utilitários de normalização de busca multi-termo sem acento e formatação de quantidades fracionadas.

String normalizarTextoBusca(String texto) {
  if (texto.isEmpty) return '';
  const comAcento = 'áàâãäéèêëíìîïóòôõöúùûüçñýÿÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑÝ';
  const semAcento = 'aaaaaeeeeiiiiooooouuuucnyyAAAAAEEEEIIIIOOOOOUUUUCNY';

  final buffer = StringBuffer();
  for (int i = 0; i < texto.length; i++) {
    final ch = texto[i];
    final idx = comAcento.indexOf(ch);
    buffer.write(idx >= 0 ? semAcento[idx] : ch);
  }
  return buffer.toString().toLowerCase();
}

/// Verifica se todos os termos separados por espaço da busca aparecem em pelo menos
/// um dos campos fornecidos (em qualquer ordem e ignorando acentos/maiúsculas).
bool matchBuscaMultiTermo(String query, List<String> campos) {
  final normalizada = normalizarTextoBusca(query).trim();
  if (normalizada.isEmpty) return true;

  final tokens = normalizada.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  if (tokens.isEmpty) return true;

  final camposNormalizados = campos.map(normalizarTextoBusca).where((c) => c.isNotEmpty).toList();
  if (camposNormalizados.isEmpty) return false;

  for (final token in tokens) {
    final encontrou = camposNormalizados.any((campo) => campo.contains(token));
    if (!encontrou) return false;
  }
  return true;
}

/// Formata quantidades decimais ou inteiras no padrão brasileiro (ex: 2 -> "2", 0.5 -> "0,5", 1.25 -> "1,25").
String formatarQuantidade(double qtd) {
  if (qtd.isNaN || qtd.isInfinite) return '0';
  final arredondada = double.parse(qtd.toStringAsFixed(3));
  if (arredondada % 1 == 0) {
    return arredondada.toInt().toString();
  }
  return arredondada
      .toStringAsFixed(3)
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll(RegExp(r'\.$'), '')
      .replaceAll('.', ',');
}
