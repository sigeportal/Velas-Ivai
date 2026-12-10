import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:get/get.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Controller/usuario_controller.dart';
import 'package:pdv_portal/Services/OfflineSyncService.dart';
import 'package:pdv_portal/Pages/Principal_page.dart';

/// Menu Lateral Moderno e Harmonizado
/// Unifica a identidade visual corporativa do PDV Novo com a agilidade do fluxo móvel (Ganço).
class MenuLateralMobile extends StatefulWidget {
  final Paginas paginaSelecionada;
  final Function(Paginas pagina) onSelectPage;
  final VoidCallback? onLogout;

  const MenuLateralMobile({
    Key? key,
    required this.paginaSelecionada,
    required this.onSelectPage,
    this.onLogout,
  }) : super(key: key);

  @override
  State<MenuLateralMobile> createState() => _MenuLateralMobileState();
}

class _MenuLateralMobileState extends State<MenuLateralMobile> {
  final _syncService = OfflineSyncService();
  bool _isSincronizando = false;

  Color _getPrimaryColor() => Constants.primaryColor;

  String _formatarUltimaSync(DateTime? data) {
    if (data == null) return 'Nenhuma sincronização realizada';
    final hora = DateFormat('HH\'h\'mm').format(data);
    final dia = DateFormat('dd/MM/yy').format(data);
    return 'Última sincronização: $hora $dia';
  }

  Future<void> _acionarSincronizacao() async {
    if (_isSincronizando) return;
    setState(() => _isSincronizando = true);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sincronizando dados com o servidor...'),
        duration: Duration(seconds: 2),
      ),
    );

    final ok = await _syncService.sincronizarTudo();

    if (mounted) {
      setState(() => _isSincronizando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok
              ? 'Sincronização concluída com sucesso!'
              : 'Modo Offline: Não foi possível alcançar o servidor.'),
          backgroundColor: ok ? Colors.green[800] : Colors.orange[800],
        ),
      );
    }
  }

  void _fazerLogout() {
    if (widget.onLogout != null) {
      widget.onLogout!();
    } else {
      Get.offAllNamed('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = _getPrimaryColor();
    final usuarioController = Provider.of<UsuarioController>(context, listen: false);
    final nomeUsuario = usuarioController.nomeOuLogin.isNotEmpty
        ? usuarioController.nomeOuLogin
        : 'Operador';

    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Corporativo com Gradiente Harmonioso e Avatar Elegante
          Container(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 18,
              bottom: 22,
              left: 20,
              right: 20,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primaryColor,
                  Constants.shade(primaryColor, -0.12),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      nomeUsuario.isNotEmpty ? nomeUsuario[0].toUpperCase() : 'U',
                      style: TextStyle(
                        color: primaryColor,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        nomeUsuario,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.3,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Sessão Conectada',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Lista de Opções do Menu
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _buildMenuItem(
                  icon: Icons.receipt_long_rounded,
                  titulo: 'Pedidos & Força de Vendas',
                  subtitulo: 'Crie e gerencie pedidos e orçamentos',
                  isSelected: widget.paginaSelecionada == Paginas.pedidosMobile,
                  onTap: () => widget.onSelectPage(Paginas.pedidosMobile),
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.people_alt_outlined,
                  titulo: 'Clientes',
                  subtitulo: 'Cadastro e consulta de clientes',
                  isSelected: widget.paginaSelecionada == Paginas.clientes,
                  onTap: () => widget.onSelectPage(Paginas.clientes),
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.inventory_2_outlined,
                  titulo: 'Produtos & Estoque',
                  subtitulo: 'Catálogo de itens e tabela de preços',
                  isSelected: widget.paginaSelecionada == Paginas.estoque,
                  onTap: () => widget.onSelectPage(Paginas.estoque),
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.account_balance_wallet_outlined,
                  titulo: 'Financeiro / Fluxo de Caixa',
                  subtitulo: 'Posição e controle financeiro',
                  isSelected: widget.paginaSelecionada == Paginas.fluxoCaixa,
                  onTap: () => widget.onSelectPage(Paginas.fluxoCaixa),
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.query_builder_rounded,
                  titulo: 'Relatórios & Comissões',
                  subtitulo: 'Desempenho de vendas por período',
                  isSelected: widget.paginaSelecionada == Paginas.relatoriosVendas,
                  onTap: () => widget.onSelectPage(Paginas.relatoriosVendas),
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.settings_outlined,
                  titulo: 'Configurações',
                  subtitulo: 'Preferências do aplicativo',
                  isSelected: widget.paginaSelecionada == Paginas.configuracao,
                  onTap: () => widget.onSelectPage(Paginas.configuracao),
                ),
                _buildDivider(),
                ValueListenableBuilder<DateTime?>(
                  valueListenable: _syncService.ultimaSync,
                  builder: (context, dataSync, _) {
                    return _buildMenuItem(
                      icon: _isSincronizando
                          ? Icons.hourglass_top_rounded
                          : Icons.sync_rounded,
                      titulo: 'Sincronizar Dados',
                      subtitulo: _formatarUltimaSync(dataSync),
                      isSelected: false,
                      onTap: _acionarSincronizacao,
                    );
                  },
                ),
              ],
            ),
          ),

          // Rodapé Harmonioso: Status de Conectividade + Botão SAIR
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              border: Border(
                top: BorderSide(color: Colors.grey.shade800, width: 0.5),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _syncService.isOnline,
                    builder: (context, online, _) {
                      return Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: online ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: (online ? const Color(0xFF10B981) : const Color(0xFFEF4444))
                                      .withValues(alpha: 0.5),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            online ? 'ONLINE (4G/Wi-Fi)' : 'OFFLINE',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _fazerLogout,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.red.shade600,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(Icons.logout_rounded, color: Colors.white, size: 16),
                          SizedBox(width: 6),
                          Text(
                            'SAIR',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String titulo,
    String? subtitulo,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final primaryColor = _getPrimaryColor();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: isSelected ? primaryColor.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: Icon(
          icon,
          size: 24,
          color: isSelected ? primaryColor : const Color(0xFF64748B),
        ),
        title: Text(
          titulo,
          style: TextStyle(
            fontSize: 15,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            color: isSelected ? primaryColor : const Color(0xFF1E293B),
          ),
        ),
        subtitle: subtitulo != null
            ? Text(
                subtitulo,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF94A3B8),
                ),
              )
            : null,
        onTap: () {
          Navigator.pop(context); // Fecha o drawer
          onTap();
        },
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      ),
    );
  }

  Widget _buildDivider() {
    return const Divider(height: 1, thickness: 0.5, color: Color(0xFFF1F5F9), indent: 16, endIndent: 16);
  }
}
