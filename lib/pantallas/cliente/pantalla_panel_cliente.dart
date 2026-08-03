// ==========================================
// APARTADO: Panel de Navegación del Cliente (Dashboard)
// DESCRIPCIÓN: Menú principal de los clientes que organiza el acceso a su garaje activo, su historial histórico y notificaciones.
// ==========================================

import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../repositorios/repositorio_autenticacion.dart';
import '../../repositorios/repositorio_vehiculo.dart';
import 'pantalla_notificaciones_cliente.dart';
import 'pantalla_inicio_cliente.dart';
import 'pantalla_historial_vehiculo.dart';
import 'pantalla_detalle_servicio.dart';
import '../../ayudantes/ayudante_foto_vehiculo.dart';
import '../../componentes/contenedor_borde_animado.dart';

class ClientDashboardScreen extends StatefulWidget {
  const ClientDashboardScreen({super.key});

  @override
  State<ClientDashboardScreen> createState() => _ClientDashboardScreenState();
}

class _ClientDashboardScreenState extends State<ClientDashboardScreen> {
  final _authRepository = AuthRepository();
  final _vehiculoRepository = VehiculoRepository();

  bool _isLoadingStats = true;
  String _nombreUsuario = 'Cliente';
  Map<String, dynamic>? _proximaCita;

  // ── Paleta de colores Premium Claro/Azul (Figma) ──────────────────────────
  static const Color _bg = Color(0xFFF3F5F9);
  static const Color _surface = Colors.white;
  static const Color _surfaceLight = Color(0xFFEDF3FD);
  static const Color _primary = Color(0xFFFF7A00);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _border = Color(0xFFD0DBEC);

  List<Map<String, dynamic>> _vehiculos = [];
  String? _firstVehiclePhotoPath;
  int _totalNotificaciones = 0;

  RealtimeChannel? _realtimeChannel;

  @override
  void initState() {
    super.initState();
    _cargarResumenCliente();
    _suscribirRealtime();
  }

  @override
  void dispose() {
    if (_realtimeChannel != null) {
      Supabase.instance.client.removeChannel(_realtimeChannel!);
    }
    super.dispose();
  }

  Future<void> _cargarResumenCliente() async {
    try {
      final user = _authRepository.currentUser;
      if (user != null) {
        final metadata = user.userMetadata;
        if (metadata != null && metadata['nombre'] != null) {
          _nombreUsuario = metadata['nombre'].toString();
        } else {
          _nombreUsuario = user.email?.split('@').first ?? 'Cliente';
        }
      }

      final listadoVehiculos =
          await _vehiculoRepository.obtenerMisVehiculosConEstado();

      int conteoNotificaciones = 0;
      Map<String, dynamic>? proximaOrden;
      DateTime? masCercano;

      for (final v in listadoVehiculos) {
        final ordenes = v['ordenes_trabajo'] as List<dynamic>? ?? [];
        for (final o in ordenes) {
          final String estado = (o['estado']?.toString() ?? 'Ingresado').toLowerCase();
          if (estado != 'terminado' && estado != 'cancelado') {
            final String? fechaStr = o['fecha_ingreso']?.toString();
            if (fechaStr != null) {
              final fecha = DateTime.parse(fechaStr);
              if (masCercano == null || fecha.isBefore(masCercano)) {
                masCercano = fecha;
                proximaOrden = {
                  ...o,
                  'vehiculo_info': "${v['marca']} ${v['modelo']} (${v['placa']?.toString().toUpperCase()})"
                };
              }
            }
          }

          final String estadoPago =
              (o['estado_pago']?.toString() ?? 'Pendiente').toLowerCase();

          final double montoTotal =
              (o['monto_total'] as num?)?.toDouble() ?? 0.0;
          final double montoPagado =
              (o['monto_pagado'] as num?)?.toDouble() ?? 0.0;
          final double saldoRestante = o['saldo_restante'] != null
              ? (o['saldo_restante'] as num).toDouble()
              : (montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado);

          final bool inWorkshop = estado != 'entregado';
          final bool hasBalance = saldoRestante > 0 || estadoPago != 'pagado';

          if (inWorkshop || hasBalance) {
            conteoNotificaciones++;
          }
        }
      }

      String? firstPhotoPath;
      if (listadoVehiculos.isNotEmpty) {
        final String? firstId = listadoVehiculos.first['id']?.toString();
        if (firstId != null) {
          firstPhotoPath = await VehiclePhotoHelper.getPhotoPath(firstId);
        }
      }

      if (mounted) {
        setState(() {
          _vehiculos = listadoVehiculos;
          _proximaCita = proximaOrden;
          _firstVehiclePhotoPath = firstPhotoPath;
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
        backgroundColor: _primary,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'AutoMecanic',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 26),
            tooltip: 'Recargar Dashboard',
            onPressed: () {
              _cargarResumenCliente();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Dashboard actualizado con éxito.'),
                  duration: Duration(seconds: 1),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_rounded,
                    color: Colors.white, size: 26),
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
            icon: const Icon(Icons.logout, color: Colors.white),
            tooltip: 'Cerrar Sesión',
            onPressed: _handleLogout,
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildWelcomeHeader(),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSearchBar(),
                    const SizedBox(height: 24),
                    _buildSectionHeader('Servicios rápidos'),
                    const SizedBox(height: 14),
                    _buildQuickServices(),
                    const SizedBox(height: 24),
                    _buildSectionHeader('Tu próxima cita'),
                    const SizedBox(height: 14),
                    _buildUpcomingAppointment(),
                    const SizedBox(height: 24),
                    _buildSectionHeader(
                      'Mis vehículos',
                      actionText: 'Ver todos',
                      onActionTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ClienteHomeScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    _buildVehiclesList(),
                    const SizedBox(height: 16),
                    _buildAddVehicleButton(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Drawer Menú Lateral ──────────────────────────────────────────────────
  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              color: _primary,
            ),
            currentAccountPicture: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_rounded,
                  color: _primary, size: 36),
            ),
            accountName: Text(
              _nombreUsuario,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            accountEmail: Text(
              _authRepository.currentUser?.email ?? 'Cliente',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dashboard_rounded, color: _primary),
            title: const Text('Inicio',
                style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.directions_car_filled, color: _textSecondary),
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
          const Spacer(),
          const Divider(color: _border),
          ListTile(
            leading: const Icon(Icons.logout, color: Color(0xFFD32F2F)),
            title: const Text('Cerrar Sesión',
                style: TextStyle(color: Color(0xFFD32F2F))),
            onTap: () {
              Navigator.pop(context);
              _handleLogout();
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // ── Encabezado de Bienvenida Azul (Figma) ─────────────────────────────────
  Widget _buildWelcomeHeader() {
    return Container(
      padding: const EdgeInsets.only(left: 24, right: 24, bottom: 32, top: 16),
      decoration: const BoxDecoration(
        color: _primary,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Hola, $_nombreUsuario',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text('👋', style: TextStyle(fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  '¿Qué necesita el auto hoy?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: Colors.white30,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person, color: Colors.white, size: 28),
          ),
        ],
      ),
    );
  }

  // ── Campo de Búsqueda ─────────────────────────────────────────────────────
  Widget _buildSearchBar() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: const TextField(
        style: TextStyle(color: _textPrimary, fontSize: 15),
        decoration: InputDecoration(
          hintText: 'Buscar servicio',
          hintStyle: TextStyle(color: _textSecondary, fontSize: 14),
          prefixIcon: Icon(Icons.search_rounded, color: _textSecondary, size: 22),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, {String? actionText, VoidCallback? onActionTap}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (actionText != null)
          TextButton(
            onPressed: onActionTap,
            child: Text(
              actionText,
              style: const TextStyle(
                color: _primary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  // ── Servicios Rápidos (Figma) ─────────────────────────────────────────────
  Widget _buildQuickServices() {
    final services = [
      {'id': 'mecanica', 'label': 'Mecánica', 'icon': Icons.build_rounded},
      {'id': 'llantas', 'label': 'Llantas', 'icon': Icons.adjust_rounded},
      {'id': 'aceite', 'label': 'Aceite', 'icon': Icons.opacity_rounded},
      {'id': 'bateria', 'label': 'Batería', 'icon': Icons.battery_charging_full_rounded},
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: services.map((s) {
        return GestureDetector(
          onTap: () {
            Navigator.pushNamed(
              context,
              '/servicio_checklist',
              arguments: s['id'] as String,
            );
          },
          child: Column(
            children: [
              AnimatedBorderContainer(
                borderRadius: 16,
                borderWidth: 2.0,
                duration: const Duration(seconds: 5),
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: _surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    s['icon'] as IconData,
                    color: _textPrimary,
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s['label'] as String,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ── Próxima Cita (Figma) ──────────────────────────────────────────────────
  Widget _buildUpcomingAppointment() {
    if (_isLoadingStats) {
      return Container(
        height: 100,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(color: _primary),
      );
    }

    if (_proximaCita == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.01),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Column(
          children: [
            Icon(Icons.calendar_today_rounded, color: _textSecondary, size: 30),
            SizedBox(height: 10),
            Text(
              'No tienes citas programadas',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Solicita un servicio rápido arriba para agendar tu cita.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    // Si hay cita
    final String labelServicio = _proximaCita!['observaciones']?.toString() ?? 'Servicio General';
    
    // Extraer título limpio del servicio
    String tituloServicio = 'Servicio Automotriz';
    if (labelServicio.startsWith('[Servicio:')) {
      final startIndex = labelServicio.indexOf(':') + 1;
      final endIndex = labelServicio.indexOf(']');
      if (startIndex > 0 && endIndex > startIndex) {
        tituloServicio = labelServicio.substring(startIndex, endIndex).trim();
      }
    }

    final String vehiculoInfo = _proximaCita!['vehiculo_info'] ?? 'Vehículo';
    final DateTime fecha = DateTime.parse(_proximaCita!['fecha_ingreso']);
    final String formattedDate = "${fecha.day.toString().padLeft(2, '0')}/${fecha.month.toString().padLeft(2, '0')}/${fecha.year} a las ${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}";

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _primary.withOpacity(0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: _primary,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            final String vehId = _proximaCita!['vehiculo_id']?.toString() ?? '';
            final Map<String, dynamic> vehiculo = _vehiculos.firstWhere(
              (v) => v['id']?.toString() == vehId,
              orElse: () => <String, dynamic>{},
            );

            if (vehiculo.isNotEmpty) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => DetalleServicioScreen(
                    vehiculo: vehiculo,
                    orden: _proximaCita!,
                  ),
                ),
              ).then((val) {
                if (val == true) {
                  _cargarResumenCliente();
                }
              });
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        tituloServicio,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Icon(Icons.pending_actions_rounded, color: Colors.white70, size: 20),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.access_time_filled_rounded, color: Colors.white70, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      formattedDate,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.directions_car_filled_rounded, color: Colors.white70, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        vehiculoInfo,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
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

  // ── Lista de Vehículos (Figma) ────────────────────────────────────────────
  Widget _buildVehiclesList() {
    if (_isLoadingStats) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_vehiculos.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _border),
        ),
        child: const Center(
          child: Text(
            'Aún no tienes vehículos registrados.',
            style: TextStyle(color: _textSecondary, fontSize: 13.5),
          ),
        ),
      );
    }

    final v = _vehiculos.first;
    final String marca = v['marca']?.toString() ?? '';
    final String modelo = v['modelo']?.toString() ?? '';
    final String placa = v['placa']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _surfaceLight,
              shape: BoxShape.circle,
            ),
            clipBehavior: Clip.antiAlias,
            child: _firstVehiclePhotoPath != null
                ? (kIsWeb
                    ? Image.network(_firstVehiclePhotoPath!, fit: BoxFit.cover)
                    : (File(_firstVehiclePhotoPath!).existsSync()
                        ? Image.file(File(_firstVehiclePhotoPath!), fit: BoxFit.cover)
                        : const Icon(Icons.directions_car_rounded, color: _primary, size: 24)))
                : const Icon(Icons.directions_car_rounded, color: _primary, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () {
                    final ordenes = v['ordenes_trabajo'] as List<dynamic>? ?? [];
                    final Map<String, dynamic>? ordenActiva =
                        ordenes.isNotEmpty ? ordenes.first as Map<String, dynamic> : null;

                    if (ordenActiva == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Este vehículo no tiene una revisión de servicio activa.'),
                          backgroundColor: Color(0xFFD32F2F),
                        ),
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DetalleServicioScreen(
                          vehiculo: v,
                          orden: ordenActiva,
                        ),
                      ),
                    ).then((val) {
                      if (val == true) {
                        _cargarResumenCliente();
                      }
                    });
                  },
                  child: Text(
                    '$marca $modelo',
                    style: const TextStyle(
                      color: _primary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Placa $placa',
                  style: const TextStyle(
                    color: _textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Botón Agregar otro vehículo (Figma) ───────────────────────────────────
  Widget _buildAddVehicleButton() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.transparent,
      ),
      child: OutlinedButton(
        onPressed: () async {
          final res = await Navigator.pushNamed(context, '/agregar_vehiculo');
          if (res == true) {
            _cargarResumenCliente();
          }
        },
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: _primary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, color: _primary, size: 20),
            SizedBox(width: 6),
            Text(
              'Agregar otro vehículo',
              style: TextStyle(
                color: _primary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _suscribirRealtime() {
    try {
      _realtimeChannel = Supabase.instance.client
          .channel('public:taller_dashboard_realtime')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'ordenes_trabajo',
            callback: (payload) {
              if (mounted) {
                _cargarResumenCliente();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'vehiculos',
            callback: (payload) {
              if (mounted) {
                _cargarResumenCliente();
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }
}
