import 'dart:developer';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart'; // Adicionado para cores dinâmicas

import '../Models/usuario_model.dart';
import '../Services/Local_storage.Service.dart';
import '../repositories/usuario_repository.dart';

class CustomDropDown extends StatefulWidget {
  final ValueChanged<String>? onChanged;

  const CustomDropDown({Key? key, this.onChanged}) : super(key: key);

  @override
  State<CustomDropDown> createState() => _CustomDropDownState();
}

class _CustomDropDownState extends State<CustomDropDown> {
  var dropdownValue = '';
  var listaUsuarios = <UsuarioModel>[];
  var isLoading = true;
  var isError = false;

  final localStorage = LocalStorageService();
  final repository = UsuarioRepository();

  // Função para ler as cores das configurações (igual na Login_page)
  Color _getDynamicColor(String hexString, Color fallbackColor) {
    final cleaned = hexString.trim().replaceAll('#', '').toUpperCase();
    if (cleaned.isEmpty) return fallbackColor;

    final normalized = cleaned.length == 6 ? 'FF$cleaned' : 'FFFFBF00';
    final value = int.tryParse(normalized, radix: 16);

    return value != null ? Color(value) : fallbackColor;
  }

  @override
  void initState() {
    super.initState();
    _carregarDados();
  }

  // Refatorado para suportar Modo Off-line com cache local de operadores
  Future<void> _carregarDados() async {
    try {
      setState(() {
        isLoading = true;
        isError = false;
      });

      // 1. Busca primeiro o que estava salvo no local storage
      final usuarioSalvo = await localStorage.get('usuario') ?? '';

      // 2. Busca a lista da API
      final usuariosApi = await repository.fetchUsuario();

      if (usuariosApi.isNotEmpty) {
        listaUsuarios = usuariosApi;

        // Salva cache de operadores para acesso off-line
        try {
          await localStorage.put(
            'offline_usuarios_cache',
            jsonEncode(usuariosApi.map((u) => u.toMap()).toList()),
          );
        } catch (_) {}

        // Verifica se o usuário salvo no cache ainda existe na lista da API
        bool usuarioAindaExiste =
            listaUsuarios.any((u) => u.login == usuarioSalvo);

        if (usuarioAindaExiste) {
          dropdownValue = usuarioSalvo.toString();
        } else {
          dropdownValue = listaUsuarios[0].login;
        }

        await localStorage.put('usuario', dropdownValue);
        widget.onChanged?.call(dropdownValue);
      }

      if (!mounted) return;
      setState(() {
        isLoading = false;
        isError = false;
      });
    } catch (e) {
      log('Erro ao buscar operadores da API: $e. Tentando carregar cache off-line...');

      // 1. Tenta carregar lista completa de operadores do cache local
      final cachedUsersStr = await localStorage.get('offline_usuarios_cache');
      final usuarioSalvo = await localStorage.get('usuario') ?? '';

      if (cachedUsersStr != null && cachedUsersStr.toString().trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(cachedUsersStr.toString());
          if (decoded is List) {
            final cachedUsers = decoded
                .map((e) => UsuarioModel.fromMap(Map<String, dynamic>.from(e)))
                .toList();

            if (cachedUsers.isNotEmpty) {
              listaUsuarios = cachedUsers;
              bool usuarioAindaExiste =
                  listaUsuarios.any((u) => u.login == usuarioSalvo);

              dropdownValue = usuarioAindaExiste
                  ? usuarioSalvo.toString()
                  : listaUsuarios[0].login;

              await localStorage.put('usuario', dropdownValue);
              widget.onChanged?.call(dropdownValue);

              if (!mounted) return;
              setState(() {
                isLoading = false;
                isError = false;
              });
              return;
            }
          }
        } catch (_) {}
      }

      // 2. Se não houver lista salva em cache, mas tivermos o último usuário logado:
      if (usuarioSalvo != null && usuarioSalvo.toString().trim().isNotEmpty) {
        listaUsuarios = [
          UsuarioModel(
            codigo: 1,
            login: usuarioSalvo.toString(),
            nome: usuarioSalvo.toString(),
            categoria: 'Operador',
          )
        ];
        dropdownValue = usuarioSalvo.toString();
        widget.onChanged?.call(dropdownValue);

        if (!mounted) return;
        setState(() {
          isLoading = false;
          isError = false;
        });
        return;
      }

      if (!mounted) return;
      setState(() {
        listaUsuarios = [];
        isError = true;
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) return _buildLoading();
    if (isError) return _buildError();
    if (listaUsuarios.isEmpty) return _buildEmpty();

    return _buildSuccess();
  }

  // ESTADO DE CARREGAMENTO (Modernizado)
  Widget _buildLoading() {
    return TextFormField(
      enabled: false,
      decoration: InputDecoration(
        prefixIcon: Padding(
          padding: const EdgeInsets.all(14.0),
          child: SizedBox(
            width: 20,
            height: 20,
            child:
                CircularProgressIndicator(strokeWidth: 2, color: Colors.grey),
          ),
        ),
        hintText: 'Carregando usuários...',
        filled: true,
        fillColor: Colors.grey[100], // Fundo igual ao de senha
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0), // Mesma curvatura da senha
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  // ESTADO DE ERRO (Modernizado)
  Widget _buildError() {
    return TextFormField(
      enabled: false,
      decoration: InputDecoration(
        prefixIcon: Icon(Icons.error_outline, color: Colors.red[700]),
        hintText: 'Erro ao carregar usuários!',
        hintStyle: TextStyle(color: Colors.red[800]),
        filled: true,
        fillColor: Colors.red[50], // Fundo avermelhado suave
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0),
          borderSide: BorderSide(color: Colors.red.shade200, width: 1),
        ),
      ),
    );
  }

  // CASO A API RETORNE VAZIO (Modernizado)
  Widget _buildEmpty() {
    return TextFormField(
      enabled: false,
      decoration: InputDecoration(
        prefixIcon: Icon(Icons.person_off_outlined, color: Colors.grey),
        hintText: 'Nenhum usuário encontrado.',
        filled: true,
        fillColor: Colors.grey[100],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  // ESTADO DE SUCESSO - O Dropdown propriamente dito
  Widget _buildSuccess() {
    // Pega a cor principal dinamicamente para o foco/ícone
    final primaryColor = _getDynamicColor(
        ConfigController.instance.primaryColorHex.value, Colors.red[800]!);

    // Substituímos o Container/DropdownButton puro por um DropdownButtonFormField
    // Isso nos permite usar a mesma InputDecoration do campo de Senha.
    return DropdownButtonFormField<String>(
      initialValue: dropdownValue,
      icon: Icon(Icons.keyboard_arrow_down,
          color: Colors.grey[600]), // Ícone mais suave
      elevation: 4, // Dropdown moderno tem sombras mais suaves
      dropdownColor: Colors.white, // Fundo branco para o menu aberto
      borderRadius: BorderRadius.circular(12.0), // Arredonda o menu aberto
      style: TextStyle(
        color: Colors.black87,
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        prefixIcon: Icon(Icons.person_outline,
            color: primaryColor), // Ícone na esquerda
        filled: true,
        fillColor: Colors.grey[100], // Fundo cinza suave igual ao da senha
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0),
          borderSide: BorderSide(
              color: primaryColor, width: 2), // Borda com cor dinâmica ao focar
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      ),
      items: listaUsuarios.map((model) {
        return DropdownMenuItem<String>(
          value: model.login,
          child: Text(model.login),
        );
      }).toList(),
      onChanged: (String? newValue) {
        if (newValue != null) {
          setState(() {
            dropdownValue = newValue;
          });
          localStorage.put('usuario', dropdownValue);
          widget.onChanged?.call(dropdownValue);
        }
      },
    );
  }
}
