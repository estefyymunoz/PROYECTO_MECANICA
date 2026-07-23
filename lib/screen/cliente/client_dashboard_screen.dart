import 'package:flutter/material.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/vehiculo_repository.dart';
import 'client_notifications_screen.dart';
import 'cliente_home_screen.dart';
import 'vehicle_history_screen.dart';

class ClientDashboardScreen extends StatefulWidget {
  const ClientDashboardScreen({super.key});

  @override
  State<ClientDashboardScreen> createState() => _ClientDashboardScreenState();
}

class _ClientDashboardScreenState extends State<ClientDashboardScreen> {
  final _authRepository = AuthRepository();
  final _vehiculoRepository = VehiculoRepository();

  int _totalVehiculos = 0;
  bool _isLoadingStats = true;

  // ── Paleta de colores Premium Oscura ────────────────────────────────────
  static const Color _bg = Color(0xFF0F1117);
  static const Color _surface = Color(0xFF1A1D27);
  static const Color _surfaceLight = Color(0xFF252836);
  static const Color _primary = Color(0xFFFF6B35);
  static const Color _primaryDark = Color(0xFFE85D25);
  static const Color _textPrimary = Color(0xFFF0F0F0);
  static const Color _textSecondary = Color(0xFF9A9DB0);
  static const Color _border = Color(0xFF2E3246);

  List<Map<String, dynamic>> _vehiculosTerminados = [];
  int _totalNotificaciones = 0;

  @override
  void initState() {
    super.initState();
    _cargarResumenCliente();
  }

  Future<void> _cargarResumenCliente() async {
    try {
      final vehiculos =
          await _vehiculoRepository.obtenerMisVehiculosConEstado();

      int conteoNotificaciones = 0;
      final terminados = <Map<String, dynamic>>[];

      for (final v in vehiculos) {
        final ordenes = v['ordenes_trabajo'] as List<dynamic>? ?? [];
        for (final o in ordenes) {
          final estado = (o['estado']?.toString() ?? '').toLowerCase();
          final String estadoPago =
              (o['estado_pago']?.toString() ?? 'Pendiente').toLowerCase();

          final double montoTotal =
              (o['monto_total'] as num?)?.toDouble() ?? 0.0;
          final double montoPagado =
              (o['monto_pagado'] as num?)?.toDouble() ?? 0.0;
          final double saldoRestante = o['saldo_restante'] != null
              ? (o['saldo_restante'] as num).toDouble()
              : (montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado);

          if (saldoRestante > 0 || estadoPago != 'pagado') {
            conteoNotificaciones++;
          }

          if (estado == 'terminado' || estado == 'entregado') {
            terminados.add({
              'vehiculo': v,
              'orden': o,
            });
          }
        }
      }

      if (mounted) {
        setState(() {
          _totalVehiculos = vehiculos.length;
          _vehiculosTerminados = terminados;
          _totalNotificaciones = conteoNotificaciones;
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
            Icon(Icons.directions_car_rounded, color: _primary, size: 28),
            SizedBox(width: 10),
            Text(
              'Mi Panel Taller',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_rounded,
                    color: _primary, size: 26),
                tooltip: 'Notificaciones',
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ClientNotificationsScreen(),
                    ),
                  );
                  _cargarResumenCliente();
                },
              ),
              if (_totalNotificaciones > 0)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Color(0xFFD32F2F),
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      '$_totalNotificaciones',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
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
              if (_vehiculosTerminados.isNotEmpty) ...[
                _buildNotificationBanner(),
                const SizedBox(height: 18),
              ],
              _buildWelcomeBanner(),
              const SizedBox(height: 24),
              _buildSectionTitle('Servicios para tu Vehículo'),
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
              child: const Icon(Icons.person_rounded,
                  color: Colors.white, size: 36),
            ),
            accountName: const Text(
              'Mi Cuenta',
              style: TextStyle(
                color: _textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            accountEmail: const Text(
              'Cliente Registrado',
              style: TextStyle(color: _textSecondary, fontSize: 13),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dashboard_rounded, color: _primary),
            title: const Text('Inicio',
                style: TextStyle(color: _textPrimary)),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading:
                const Icon(Icons.directions_car_filled, color: _textSecondary),
            title: const Text('Mi Garaje',
                style: TextStyle(color: _textPrimary)),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ClienteHomeScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.history_rounded, color: _textSecondary),
            title: const Text('Historial de Mantenimiento',
                style: TextStyle(color: _textPrimary)),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const VehicleHistoryScreen(),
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

  // ── Banner de Notificación de Vehículo Terminado ─────────────────────────
  Widget _buildNotificationBanner() {
    final primerItem = _vehiculosTerminados.first;
    final vehiculo = primerItem['vehiculo'] as Map<String, dynamic>;
    final orden = primerItem['orden'] as Map<String, dynamic>;

    final String placa = vehiculo['placa']?.toString() ?? '';
    final String marca = vehiculo['marca']?.toString() ?? '';
    final String modelo = vehiculo['modelo']?.toString() ?? '';

    final double montoTotal =
        (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double montoPagado =
        (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldoRestante = orden['saldo_restante'] != null
        ? (orden['saldo_restante'] as num).toDouble()
        : (montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF66BB6A).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF66BB6A).withValues(alpha: 0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF66BB6A).withValues(alpha: 0.1),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFF66BB6A),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🎉 ¡Tu $marca $modelo está LISTO!',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Placa: $placa',
                      style: const TextStyle(
                          color: Color(0xFF81C784), fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            saldoRestante > 0
                ? 'El mantenimiento ha finalizado. Tienes un saldo pendiente por liquidar de \$${saldoRestante.toStringAsFixed(2)}.'
                : 'El mantenimiento ha finalizado y la cuenta está 100% pagada. Puedes retirar tu vehículo.',
            style: const TextStyle(color: _textPrimary, fontSize: 13, height: 1.3),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ClienteHomeScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.directions_car, size: 18),
                label: Text(
                  saldoRestante > 0 ? 'Pagar / Ver Auto' : 'Ver Garaje',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF66BB6A),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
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
                  '¡Hola, bienvenido de nuevo!',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Consulta el estado de reparación de tus autos y su historial de servicios.',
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
                      icon: Icons.directions_car_outlined,
                      label: _isLoadingStats
                          ? '...'
                          : '$_totalVehiculos Auto${_totalVehiculos == 1 ? '' : 's'} en Garaje',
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
              Icons.car_repair,
              color: _primary,
              size: 32,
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

  // ── Grid de Módulos para Cliente ─────────────────────────────────────────
  Widget _buildModulesGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 1.05,
      children: [
        // Módulo 1: Mi Garaje
        _buildModuleCard(
          title: 'Mi Garaje',
          subtitle: 'Mis autos y reparación',
          icon: Icons.directions_car_filled,
          color: _primary,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ClienteHomeScreen(),
              ),
            );
          },
        ),

        // Módulo 2: Historial de Mantenimiento
        _buildModuleCard(
          title: 'Historial',
          subtitle: 'Bitácora de mantenimientos',
          icon: Icons.history_rounded,
          color: const Color(0xFF66BB6A),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const VehicleHistoryScreen(),
              ),
            );
          },
        ),

        // Módulo 3: Soporte del Taller (Próximamente)
        _buildModuleCard(
          title: 'Soporte Taller',
          subtitle: 'Contacto y asistencia',
          icon: Icons.headset_mic_outlined,
          color: const Color(0xFF29B6F6),
          badgeText: 'Próximamente',
          isDisabled: true,
        ),

        // Módulo 4: Notificaciones (Próximamente)
        _buildModuleCard(
          title: 'Avisos',
          subtitle: 'Alertas de entrega',
          icon: Icons.notifications_none_rounded,
          color: const Color(0xFFAB47BC),
          badgeText: 'Próximamente',
          isDisabled: true,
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
