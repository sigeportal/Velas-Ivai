import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdv_portal/Services/Local_storage.Service.dart';
import '../Models/usuario_model.dart';
import '../repositories/usuario_repository.dart';

class UsuarioController extends ChangeNotifier {
  final repository = UsuarioRepository();
  final storage = LocalStorageService();

  UsuarioModel? _usuarioLogado;
  String _nomeSalvo = '';
  String _loginSalvo = '';
  String _categoriaSalva = '';

  UsuarioModel get usuarioLogado =>
      _usuarioLogado ??
      UsuarioModel(
        codigo: 1,
        login: _loginSalvo.isNotEmpty ? _loginSalvo : 'ADMIN',
        nome: _nomeSalvo.isNotEmpty ? _nomeSalvo : (_loginSalvo.isNotEmpty ? _loginSalvo : 'Operador Autenticado'),
        categoria: _categoriaSalva,
      );

  String get categoria => _usuarioLogado?.categoria ?? _categoriaSalva;
  String get funcao => categoria;

  String get nomeOuLogin {
    if (_usuarioLogado != null) {
      final nome = _usuarioLogado!.nome.trim();
      final login = _usuarioLogado!.login.trim();
      if (nome.isNotEmpty) return nome;
      if (login.isNotEmpty) return login;
    }
    if (_nomeSalvo.trim().isNotEmpty) return _nomeSalvo.trim();
    if (_loginSalvo.trim().isNotEmpty) return _loginSalvo.trim();
    return 'Operador Autenticado';
  }

  UsuarioController() {
    carregarUsuarioSalvo();
  }

  Future<void> carregarUsuarioSalvo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final login = prefs.getString('usuario_logado_login') ??
          prefs.getString('usuario') ??
          prefs.getString('login') ??
          prefs.getString('user_login') ??
          await storage.get('usuario_logado_login') ??
          await storage.get('usuario');

      final nome = prefs.getString('usuario_logado_nome') ??
          prefs.getString('nomeUsuario') ??
          prefs.getString('user_nome') ??
          await storage.get('usuario_logado_nome') ??
          await storage.get('nomeUsuario');

      final categoria = prefs.getString('usuario_logado_categoria') ??
          prefs.getString('categoriaUsuario') ??
          prefs.getString('categoria') ??
          prefs.getString('fun_categoria') ??
          prefs.getString('FUN_CATEGORIA') ??
          prefs.getString('usuario_logado_funcao') ??
          prefs.getString('funcaoUsuario') ??
          prefs.getString('funcao') ??
          prefs.getString('user_funcao') ??
          prefs.getString('cargo') ??
          await storage.get('usuario_logado_categoria') ??
          await storage.get('categoriaUsuario') ??
          await storage.get('categoria') ??
          await storage.get('usuario_logado_funcao') ??
          await storage.get('funcaoUsuario') ??
          await storage.get('funcao');

      final cod = prefs.get('usuario_logado_codigo') ?? await storage.get('usuario_logado_codigo');

      if (login != null && login.toString().trim().isNotEmpty) {
        _loginSalvo = login.toString().trim();
      }
      if (nome != null && nome.toString().trim().isNotEmpty) {
        _nomeSalvo = nome.toString().trim();
      }
      if (categoria != null && categoria.toString().trim().isNotEmpty) {
        _categoriaSalva = categoria.toString().trim();
      }

      int codigoInt = 1;
      if (cod != null) {
        codigoInt = int.tryParse(cod.toString()) ?? 1;
      }

      if (_loginSalvo.isNotEmpty || _nomeSalvo.isNotEmpty || _categoriaSalva.isNotEmpty) {
        _usuarioLogado = UsuarioModel(
          codigo: codigoInt,
          login: _loginSalvo.isNotEmpty ? _loginSalvo : (_nomeSalvo.isNotEmpty ? _nomeSalvo : 'ADMIN'),
          nome: _nomeSalvo.isNotEmpty ? _nomeSalvo : _loginSalvo,
          categoria: _categoriaSalva,
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<bool> logar(String login, String senha) async {
    final loginLimpo = login.trim();
    final senhaLimpa = senha.trim();

    try {
      final user = await repository.fetchLogin(loginLimpo, senhaLimpa);
      _usuarioLogado = user;
      _loginSalvo = user.login;
      _nomeSalvo = user.nome;
      _categoriaSalva = user.categoria;

      await storage.put('usuario_logado_codigo', user.codigo);
      await storage.put('usuario_logado_login', user.login);
      await storage.put('usuario_logado_nome', user.nome);
      await storage.put('usuario_logado_categoria', user.categoria);
      await storage.put('usuario_logado_funcao', user.categoria);
      await storage.put('usuario', user.login);
      await storage.put('nomeUsuario', user.nome);
      await storage.put('categoriaUsuario', user.categoria);
      await storage.put('funcaoUsuario', user.categoria);
      await storage.put('categoria', user.categoria);
      await storage.put('funcao', user.categoria);

      // Armazena credencial para login off-line
      try {
        await storage.put('offline_cred_${user.login.toUpperCase()}', senhaLimpa);
        await storage.put('offline_user_${user.login.toUpperCase()}', jsonEncode(user.toMap()));
      } catch (_) {}

      notifyListeners();
      return true;
    } catch (e) {
      // Falha na API / Rede: verificar se confere com as credenciais salvas no modo off-line
      final credencialSalva =
          await storage.get('offline_cred_${loginLimpo.toUpperCase()}');
      final offlineUserStr =
          await storage.get('offline_user_${loginLimpo.toUpperCase()}');

      if (credencialSalva != null &&
          credencialSalva.toString().trim() == senhaLimpa) {
        UsuarioModel user;
        if (offlineUserStr != null &&
            offlineUserStr.toString().trim().isNotEmpty) {
          try {
            final decoded = jsonDecode(offlineUserStr.toString());
            user = UsuarioModel.fromMap(Map<String, dynamic>.from(decoded));
          } catch (_) {
            user = UsuarioModel(
              codigo: 1,
              login: loginLimpo,
              nome: loginLimpo,
              categoria: 'Operador Off-line',
            );
          }
        } else {
          user = UsuarioModel(
            codigo: 1,
            login: loginLimpo,
            nome: loginLimpo,
            categoria: 'Operador Off-line',
          );
        }

        _usuarioLogado = user;
        _loginSalvo = user.login;
        _nomeSalvo = user.nome;
        _categoriaSalva = user.categoria;

        await storage.put('usuario_logado_codigo', user.codigo);
        await storage.put('usuario_logado_login', user.login);
        await storage.put('usuario_logado_nome', user.nome);
        await storage.put('usuario_logado_categoria', user.categoria);
        await storage.put('usuario', user.login);

        notifyListeners();
        return true;
      }

      throw Exception(e);
    }
  }

  Future<void> deslogar() async {
    _usuarioLogado = null;
    _nomeSalvo = '';
    _loginSalvo = '';
    _categoriaSalva = '';
    await storage.delete('usuario_logado_codigo');
    await storage.delete('usuario_logado_login');
    await storage.delete('usuario_logado_nome');
    await storage.delete('usuario_logado_categoria');
    await storage.delete('usuario_logado_funcao');
    await storage.delete('usuario');
    await storage.delete('nomeUsuario');
    await storage.delete('categoriaUsuario');
    await storage.delete('funcaoUsuario');
    await storage.delete('categoria');
    await storage.delete('funcao');
    notifyListeners();
  }
}
