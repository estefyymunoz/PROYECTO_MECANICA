// ==========================================
// APARTADO: Panel de Control del Administrador (Dashboard)
// DESCRIPCIÓN: Pantalla de inicio para el administrador. Muestra resúmenes de vehículos en taller, estados de reparación y accesos directos.
// ==========================================

import 'package:flutter/material.dart';
import '../../repositorios/repositorio_autenticacion.dart';
import '../../repositorios/repositorio_cliente.dart';
import 'pantalla_clientes_administrador.dart';
import 'pantalla_finanzas_administrador.dart';
import 'pantalla_mecanicos_administrador.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _authRepository = AuthRepository();
  final _clienteRepository = ClienteRepository();

  int _totalClientes = 0;
  bool _isLoadingStats = true;

  // ── Paleta de colores Premium Claro/Naranja (Homologado con Cliente) ─────
  static const Color _bg = Color(0xFFF3F5F9);
  static const Color _surface = Colors.white;
  static const Color _surfaceLight = Color(0xFFEDF3FD);
  static const Color _primary = Color(0xFFFF7A00);
  static const Color _primaryDark = Color(0xFFE06C00);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _border = Color(0xFFD0DBEC);

  @override
  void initState() {
    super.initState();
    _cargarEstadisticas();
  }

  Future<void> _cargarEstadisticas() async {
    try {
      final clientes = await _clienteRepository.obtenerTodosLosClientes();
      if (mounted) {
        setState(() {
          _totalClientes = clientes.length;
          _isLoadingStats = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingStats = false);
      }
    }
  }

  // ── Logout ───────────────────────────────────────────────────────────────
  Future<void> _handleLogout() async {
    try {
      await _authRepository.logout();
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/login');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cerrar sesión: $e'),
            backgroundColor: const Color(0xFFD32F2F),
          ),
        );
      }
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        centerTitle: false,
        title: const Row(
          children: [
            Icon(Icons.precision_manufacturing_rounded,
                color: _primary, size: 28),
            SizedBox(width: 10),
            Text(
              'Panel de Control',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: _primary),
            tooltip: 'Cerrar Sesión',
            onPressed: _handleLogout,
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildWelcomeBanner(),
              const SizedBox(height: 24),
              _buildSectionTitle('Módulos del Taller'),
              const SizedBox(height: 14),
              _buildModulesGrid(),
            ],
          ),
        ),
      ),
    );
  }

  // ── Drawer Menú Lateral ──────────────────────────────────────────────────
  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: _surface,
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              color: _surfaceLight,
              border: Border(bottom: BorderSide(color: _border)),
            ),
            currentAccountPicture: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [_primary, _primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.admin_panel_settings_rounded,
                  color: Colors.white, size: 36),
            ),
            accountName: const Text(
              'Administrador',
              style: TextStyle(
                color: _textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            accountEmail: const Text(
              'admin@taller.com',
              style: TextStyle(color: _textSecondary, fontSize: 13),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dashboard_rounded, color: _primary),
            title: const Text('Inicio / Panel',
                style: TextStyle(color: _textPrimary)),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.people_alt_rounded, color: _textSecondary),
            title: const Text('Directorio de Clientes',
                style: TextStyle(color: _textPrimary)),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AdminClientsScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.monetization_on_rounded, color: _textSecondary),
            title: const Text('Finanzas y Caja',
                style: TextStyle(color: _textPrimary)),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AdminFinanceScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.badge_outlined, color: _textSecondary),
            title: const Text('Gestión de Mecánicos',
                style: TextStyle(color: _textPrimary)),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AdminMecanicosScreen(),
                ),
              );
            },
          ),
          const Divider(color: _border),
          ListTile(
            leading: const Icon(Icons.logout, color: Color(0xFFFF6B6B)),
            title: const Text('Cerrar Sesión',
                style: TextStyle(color: Color(0xFFFF6B6B))),
            onTap: () {
              Navigator.pop(context);
              _handleLogout();
            },
          ),
        ],
      ),
    );
  }

  // ── Banner de Bienvenida y Resumen ───────────────────────────────────────
  Widget _buildWelcomeBanner() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _surface,
            _surfaceLight,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '¡Bienvenido, Administrador!',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Gestiona los clientes, sus vehículos y las órdenes de trabajo activas.',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 13.5,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildStatChip(
                      icon: Icons.people_alt_outlined,
                      label: _isLoadingStats
                          ? '...'
                          : '$_totalClientes Clientes Activos',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: _primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _primary.withValues(alpha: 0.3)),
            ),
            child: const Icon(
              Icons.directions_car_filled_rounded,
              color: _primary,
              size: 30,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _primary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _primary, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: _primary,
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: _textPrimary,
        fontSize: 17,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.3,
      ),
    );
  }

  // ── Grid de Tarjetas de Módulos ──────────────────────────────────────────
  Widget _buildModulesGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 1.05,
      children: [
        // Módulo 1: Directorio de Clientes (Activo - Gestión Principal)
        _buildModuleCard(
          title: 'Directorio de Clientes',
          subtitle: 'Clientes, Garaje y Órdenes',
          icon: Icons.supervisor_account_rounded,
          color: _primary,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const AdminClientsScreen(),
              ),
            );
          },
        ),

        // Módulo 2: Inventario (Reserva Futura)
        _buildModuleCard(
          title: 'Inventario',
          subtitle: 'Gestión de Repuestos',
          icon: Icons.inventory_2_outlined,
          color: const Color(0xFFAB47BC),
          badgeText: 'Próximamente',
          isDisabled: true,
        ),

        // Módulo 3: Finanzas y Caja (Activo)
        _buildModuleCard(
          title: 'Finanzas y Caja',
          subtitle: 'Ingresos y Cobros',
          icon: Icons.monetization_on_rounded,
          color: const Color(0xFF66BB6A),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const AdminFinanceScreen(),
              ),
            );
          },
        ),

        // Módulo 4: Personal Técnico (Mecánicos)
        _buildModuleCard(
          title: 'Gestión de Mecánicos',
          subtitle: 'Personal y Trabajos',
          icon: Icons.badge_outlined,
          color: const Color(0xFF29B6F6),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const AdminMecanicosScreen(),
              ),
            );
          },
        ),
      ],
    );
  }

  // ── Tarjeta de Módulo Estilizada ─────────────────────────────────────────
  Widget _buildModuleCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
    String? badgeText,
    bool isDisabled = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: isDisabled ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: color.withValues(alpha: 0.3)),
                      ),
                      child: Icon(icon, color: color, size: 26),
                    ),
                    if (badgeText != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _surfaceLight,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _border),
                        ),
                        child: Text(
                          badgeText,
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    else
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: color.withValues(alpha: 0.8),
                        size: 16,
                      ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: isDisabled ? _textSecondary : _textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
