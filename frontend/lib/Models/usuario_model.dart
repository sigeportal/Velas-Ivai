import 'dart:convert';

class UsuarioModel {
  final int codigo;
  final int fun_codigo;
  final String login;
  final String nome;
  final String categoria;
  final List<String> permissoes;

  UsuarioModel({
    required this.codigo,
    int? fun_codigo,
    required this.login,
    String? nome,
    String? categoria,
    List<String>? permissoes,
  })  : fun_codigo = fun_codigo ?? codigo,
        nome = (nome != null && nome.isNotEmpty) ? nome : login,
        categoria = (categoria != null && categoria.isNotEmpty)
            ? categoria
            : 'VENDEDOR',
        permissoes = permissoes ?? const [];

  String get funcao => categoria;

  Map<String, dynamic> toMap() {
    return {
      'codigo': codigo,
      'fun_codigo': fun_codigo,
      'login': login,
      'nome': nome,
      'categoria': categoria,
      'permissoes': permissoes,
    };
  }

  factory UsuarioModel.fromMap(Map<String, dynamic> map) {
    final loginVal = map['login'] ?? map['Login'] ?? '';
    final rawCod = map['codigo'] ?? map['fun_codigo'] ?? map['fun_Codigo'] ?? 0;
    final int cod = int.tryParse(rawCod.toString()) ?? 0;
    final rawFunCod = map['fun_codigo'] ??
        map['fun_Codigo'] ??
        map['codigo'] ??
        map['Codigo'] ??
        0;
    final int fun_codigo = int.tryParse(rawFunCod.toString()) ?? 0;

    final nomeVal = map['nome'] ??
        map['fun_nome'] ??
        map['Nome'] ??
        map['fun_Nome'] ??
        map['funcionario'] ??
        map['Funcionario'] ??
        loginVal;
    final categoriaVal = map['categoria'] ??
        map['fun_categoria'] ??
        map['fun_Categoria'] ??
        map['FUN_CATEGORIA'] ??
        map['Categoria'] ??
        map['funcao'] ??
        map['cargo'] ??
        map['permissao'] ??
        map['fun_cargo'];

    List<String> perms = [];
    if (map['permissoes'] is List) {
      perms = (map['permissoes'] as List).map((e) => e.toString()).toList();
    } else if (map['Permissoes'] is List) {
      perms = (map['Permissoes'] as List).map((e) => e.toString()).toList();
    }

    return UsuarioModel(
      codigo: cod,
      fun_codigo: fun_codigo,
      login: loginVal.toString(),
      nome: nomeVal.toString(),
      categoria: categoriaVal != null ? categoriaVal.toString() : 'VENDEDOR',
      permissoes: perms,
    );
  }

  String toJson() => json.encode(toMap());

  factory UsuarioModel.fromJson(String source) =>
      UsuarioModel.fromMap(json.decode(source));
}
