import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/vehiculo_repository.dart';
import 'vehiculo_form_screen.dart';
import 'detalle_servicio_screen.dart';
import '../../helpers/vehicle_photo_helper.dart';
import '../../helpers/payment_history_helper.dart';

class ClienteHomeScreen extends StatefulWidget {
  const ClienteHomeScreen({super.key});

  @override
  State<ClienteHomeScreen> createState() => _ClienteHomeScreenState();
}

class _ClienteHomeScreenState extends State<ClienteHomeScreen> {
  final _vehiculoRepository = VehiculoRepository();
  final _authRepository = AuthRepository();

  List<Map<String, dynamic>> _vehiculos = [];
  Map<String, String> _vehiclePhotos = {};
  bool _isLoading = true;
  String? _errorMessage;
  RealtimeChannel? _realtimeChannel;

  // ── Paleta de colores ────────────────────────────────────────────────────
  static const Color _bg = Color(0xFFF3F5F9);
  static const Color _surface = Colors.white;
  static const Color _surfaceLight = Color(0xFFEDF3FD);
  static const Color _primary = Color(0xFFFF7A00);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _border = Color(0xFFD0DBEC);

  @override
  void initState() {
    super.initState();
    _cargarVehiculos();
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    try {
      _realtimeChannel = Supabase.instance.client
          .channel('public:ordenes_trabajo:garaje')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'ordenes_trabajo',
            callback: (payload) {
              if (mounted) {
                _cargarVehiculos();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'vehiculos',
            callback: (payload) {
              if (mounted) {
                _cargarVehiculos();
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_realtimeChannel != null) {
      Supabase.instance.client.removeChannel(_realtimeChannel!);
    }
    super.dispose();
  }

  // ── Cargar Vehículos ─────────────────────────────────────────────────────
  Future<void> _cargarVehiculos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final vehiculos = await _vehiculoRepository.obtenerMisVehiculosConEstado();

      final Map<String, String> photos = {};
      for (final v in vehiculos) {
        final String? id = v['id']?.toString();
        if (id != null) {
          final String? path = await VehiclePhotoHelper.getPhotoPath(id);
          if (path != null) {
            photos[id] = path;
          }
        }
      }

      if (mounted) {
        setState(() {
          _vehiculos = vehiculos;
          _vehiclePhotos = photos;
          _isLoading = false;
        });
      }
    } catch (e) {
      final String errorText = e.toString().replaceFirst('Exception: ', '');
      if (errorText.contains('No hay una sesión de usuario activa')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sesión no encontrada. Redirigiendo a inicio de sesión...'),
              backgroundColor: Color(0xFFD32F2F),
              duration: Duration(seconds: 2),
            ),
          );
          Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
        }
        return;
      }
      if (mounted) {
        setState(() {
          _errorMessage = errorText;
          _isLoading = false;
        });
      }
    }
  }

  // ── Eliminar Vehículo ───────────────────────────────────────────────────
  Future<void> _confirmarEliminacion(String vehiculoId, String placa) async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: _border),
          ),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded,
                  color: Color(0xFFFF6B6B), size: 26),
              SizedBox(width: 10),
              Text(
                'Eliminar Vehículo',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Text(
            '¿Estás seguro de que deseas eliminar el vehículo con placa "$placa"? Esta acción no se puede deshacer.',
            style: const TextStyle(
                color: _textSecondary, fontSize: 14, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text(
                'Cancelar',
                style: TextStyle(
                    color: _textSecondary, fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD32F2F),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );

    if (confirmar == true) {
      _eliminarVehiculo(vehiculoId);
    }
  }

  Future<void> _eliminarVehiculo(String vehiculoId) async {
    try {
      await _vehiculoRepository.eliminarVehiculo(vehiculoId);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Vehículo eliminado con éxito.',
                  style: TextStyle(color: Colors.white, fontSize: 13.5),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF2E7D32),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 3),
        ),
      );

      _cargarVehiculos();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    e.toString().replaceFirst('Exception: ', ''),
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFFD32F2F),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            margin: const EdgeInsets.all(16),
            duration: const Duration(seconds: 4),
          ),
        );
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

  // ── Color según estado de orden ──────────────────────────────────────────
  Color _obtenerColorEstado(String estado) {
    final estadoLower = estado.toLowerCase();
    if (estadoLower.contains('listo') || estadoLower.contains('terminado')) {
      return const Color(0xFF66BB6A); // Verde para Listo / Terminado
    } else if (estadoLower.contains('reparacion') ||
        estadoLower.contains('reparación') ||
        estadoLower.contains('progreso') ||
        estadoLower.contains('proceso')) {
      return const Color(0xFFFFB74D); // Amarillo / Naranja para En Progreso
    } else if (estadoLower.contains('pendiente') ||
        estadoLower.contains('ingresado')) {
      return const Color(0xFF29B6F6); // Azul para Pendiente
    } else if (estadoLower.contains('entregado')) {
      return const Color(0xFFAB47BC); // Púrpura
    }
    return _textSecondary; // Gris para "Sin reparaciones activas"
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
            Icon(Icons.directions_car_filled_outlined,
                color: _primary, size: 28),
            SizedBox(width: 10),
            Text(
              'Mi Garaje',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w600,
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
      body: RefreshIndicator(
        onRefresh: _cargarVehiculos,
        color: _primary,
        backgroundColor: _surface,
        child: _buildBody(),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final resultado =
              await Navigator.pushNamed(context, '/agregar_vehiculo');
          if (resultado == true && mounted) {
            _cargarVehiculos();
          }
        },
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Agregar Vehículo',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: _primary),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, color: Color(0xFFD32F2F), size: 54),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _textSecondary, fontSize: 14),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _cargarVehiculos,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Reintentar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_vehiculos.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 140),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.directions_car_outlined,
                    color: _textSecondary, size: 72),
                SizedBox(height: 20),
                Text(
                  'Aún no tienes vehículos registrados',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Presiona el botón de abajo para registrar uno.',
                  style: TextStyle(color: _textSecondary, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      itemCount: _vehiculos.length,
      itemBuilder: (context, index) {
        final vehiculo = _vehiculos[index];
        return _buildVehiculoCard(vehiculo);
      },
    );
  }

  // ── Tarjeta de Vehículo Premium ──────────────────────────────────────────
  Widget _buildVehiculoCard(Map<String, dynamic> vehiculo) {
    final String vehiculoId = vehiculo['id']?.toString() ?? '';
    final String marca = vehiculo['marca']?.toString() ?? '';
    final String modelo = vehiculo['modelo']?.toString() ?? '';
    final String placa = vehiculo['placa']?.toString() ?? 'SIN PLACA';
    final int? anio = (vehiculo['anio'] as num?)?.toInt();

    final String tituloVehiculo =
        '$marca $modelo ${anio != null ? '($anio)' : ''}'.trim();

    // Obtención de la primera orden de trabajo asociada (si existe)
    final ordenes = vehiculo['ordenes_trabajo'] as List<dynamic>? ?? [];
    final Map<String, dynamic>? ordenActiva =
        ordenes.isNotEmpty ? ordenes.first as Map<String, dynamic> : null;

    final String estadoTexto =
        ordenActiva?['estado']?.toString() ?? 'Sin reparaciones activas';
    final String? observaciones = ordenActiva?['observaciones']?.toString();
    final double montoTotalCalc =
        (ordenActiva?['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double montoPagadoCalc =
        (ordenActiva?['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldoRestanteCalc = ordenActiva?['saldo_restante'] != null
        ? (ordenActiva!['saldo_restante'] as num).toDouble()
        : (montoTotalCalc - montoPagadoCalc < 0
            ? 0.0
            : montoTotalCalc - montoPagadoCalc);
    final String estadoPagoCalc =
        ordenActiva?['estado_pago']?.toString().toLowerCase() ?? 'pendiente';

    final Color estadoColor = _obtenerColorEstado(estadoTexto);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera: Ícono + Marca/Modelo + Menú tres puntos (Editar/Eliminar)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                 Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _surfaceLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: (() {
                    final String? photoPath = _vehiclePhotos[vehiculo['id']?.toString()];
                    if (photoPath != null) {
                      return kIsWeb
                          ? Image.network(photoPath, fit: BoxFit.cover)
                          : (File(photoPath).existsSync()
                              ? Image.file(File(photoPath), fit: BoxFit.cover)
                              : const Icon(Icons.directions_car, color: _primary, size: 26));
                    }
                    return const Icon(Icons.directions_car,
                        color: _primary, size: 26);
                  })(),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () {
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
                                vehiculo: vehiculo,
                                orden: ordenActiva,
                              ),
                            ),
                          ).then((val) {
                            if (val == true) {
                              _cargarVehiculos();
                            }
                          });
                        },
                        child: Text(
                          tituloVehiculo.isEmpty ? 'Vehículo' : tituloVehiculo,
                          style: const TextStyle(
                            color: _primary,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            decoration: TextDecoration.underline,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.pin_outlined,
                              color: _textSecondary, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            'Placa: $placa',
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Menú PopupMenuButton con Opciones Editar / Eliminar
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert,
                      color: _textSecondary, size: 22),
                  color: _surfaceLight,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: _border),
                  ),
                  onSelected: (option) async {
                    if (option == 'editar') {
                      final resultado = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => VehiculoFormScreen(
                            vehiculoAEditar: vehiculo,
                          ),
                        ),
                      );
                      if (resultado == true && mounted) {
                        _cargarVehiculos();
                      }
                    } else if (option == 'eliminar') {
                      _confirmarEliminacion(vehiculoId, placa);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem<String>(
                      value: 'editar',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, color: _primary, size: 18),
                          SizedBox(width: 10),
                          Text(
                            'Editar',
                            style: TextStyle(
                              color: _textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'eliminar',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline,
                              color: Color(0xFFFF6B6B), size: 18),
                          SizedBox(width: 10),
                          Text(
                            'Eliminar',
                            style: TextStyle(
                              color: Color(0xFFFF6B6B),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 16),
            const Divider(color: _border, height: 1),
            const SizedBox(height: 14),

            // Badge de Estado de Orden
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Estado del servicio:',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: estadoColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: estadoColor.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: estadoColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        estadoTexto,
                        style: TextStyle(
                          color: estadoColor,
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Detalles de la orden activa si está presente
            if (ordenActiva != null) ...[
              const SizedBox(height: 12),
              if (observaciones != null && observaciones.isNotEmpty) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline,
                        color: _textSecondary, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        observaciones,
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 13,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (montoTotalCalc > 0) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Presupuesto total:',
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      '\$${montoTotalCalc.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Color(0xFF66BB6A),
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (saldoRestanteCalc <= 0 || estadoPagoCalc == 'pagado') ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF66BB6A).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF66BB6A).withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_rounded,
                            color: Color(0xFF66BB6A), size: 18),
                        SizedBox(width: 8),
                        Text(
                          '✅ Pagado al 100%',
                          style: TextStyle(
                            color: Color(0xFF66BB6A),
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        if (estadoTexto.toLowerCase() != 'terminado') {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Primero son los servicios y después es la paga'),
                              backgroundColor: Color(0xFFD32F2F),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        } else {
                          _mostrarDialogoPagoCliente(vehiculo, ordenActiva);
                        }
                      },
                      icon: const Icon(Icons.payment_rounded, size: 18),
                      label: Text(
                        'Cancelar (\$${saldoRestanteCalc.toStringAsFixed(2)})',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }

  // ── Diálogo de Pago y Abono para el Cliente ──────────────────────────────
  Future<void> _mostrarDialogoPagoCliente(Map<String, dynamic> vehiculo, Map<String, dynamic> orden) async {
    final String? rawId = orden['id']?.toString();
    final String ordenId = (rawId != null && rawId.trim().isNotEmpty)
        ? rawId.trim()
        : '';

    // ignore: avoid_print
    print('ID de orden recibido en cliente: $ordenId');

    if (ordenId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error: No se encontró un ID válido para esta orden de trabajo.'),
          backgroundColor: Color(0xFFD32F2F),
        ),
      );
      return;
    }
    final double montoTotal =
        (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double montoPagado =
        (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldoRestante = orden['saldo_restante'] != null
        ? (orden['saldo_restante'] as num).toDouble()
        : (montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado);

    final abonoController = TextEditingController(
      text: saldoRestante > 0
          ? saldoRestante.toStringAsFixed(2)
          : montoTotal.toStringAsFixed(2),
    );

    String metodoPagoSeleccionado = 'Transferencia';

    final bool? pagado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            final double montoIngresado =
                double.tryParse(abonoController.text.trim()) ?? 0.0;
            final double nuevoSaldo =
                saldoRestante - montoIngresado < 0 ? 0.0 : saldoRestante - montoIngresado;

            return AlertDialog(
              backgroundColor: _surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: _border),
              ),
              title: const Row(
                children: [
                  Icon(Icons.payment_rounded, color: _primary, size: 26),
                  SizedBox(width: 10),
                  Text(
                    'Realizar Pago / Abono',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ingresa el monto que deseas abonar o pagar en esta transacción:',
                      style: TextStyle(color: _textSecondary, fontSize: 13.5),
                    ),
                    const SizedBox(height: 14),

                    // Resumen Financiero de la Orden
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _surfaceLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _border),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Presupuesto Total:',
                                  style: TextStyle(
                                      color: _textSecondary, fontSize: 13)),
                              Text('\$${montoTotal.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                      color: _textPrimary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Abonado Previamente:',
                                  style: TextStyle(
                                      color: _textSecondary, fontSize: 13)),
                              Text('\$${montoPagado.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                      color: Color(0xFF66BB6A),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Saldo Restante:',
                                  style: TextStyle(
                                      color: _textSecondary, fontSize: 13)),
                              Text('\$${saldoRestante.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                      color: Color(0xFFFFB74D),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14)),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Text(
                      'Monto a Pagar Ahora (\$):',
                      style: TextStyle(
                          color: _textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: abonoController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style:
                          const TextStyle(color: _textPrimary, fontSize: 14.5),
                      decoration: InputDecoration(
                        hintText: '0.00',
                        prefixIcon: const Icon(Icons.attach_money_rounded,
                            color: _primary, size: 20),
                        filled: true,
                        fillColor: _surfaceLight,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 12),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: _primary, width: 1.5),
                        ),
                      ),
                      onChanged: (_) => setStateModal(() {}),
                    ),

                    const SizedBox(height: 14),
                    const Text(
                      'Selecciona Método de Pago:',
                      style: TextStyle(
                          color: _textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: metodoPagoSeleccionado,
                      dropdownColor: _surfaceLight,
                      style: const TextStyle(
                          color: _textPrimary, fontSize: 13.5),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: _surfaceLight,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _border),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'Transferencia',
                            child: Text('🏦 Transferencia bancaria')),
                        DropdownMenuItem(
                            value: 'Tarjeta',
                            child: Text('💳 Tarjeta de Crédito/Débito')),
                        DropdownMenuItem(
                            value: 'Efectivo', child: Text('💵 Efectivo en Taller')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setStateModal(() => metodoPagoSeleccionado = val);
                        }
                      },
                    ),

                    // Campos adicionales según el método de pago
                    if (metodoPagoSeleccionado == 'Tarjeta') ...[
                      const SizedBox(height: 14),
                      const Text(
                        'Datos de la Tarjeta:',
                        style: TextStyle(
                            color: _textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Número de Tarjeta (16 dígitos)',
                          prefixIcon: const Icon(Icons.credit_card_rounded, color: _primary, size: 20),
                          filled: true,
                          fillColor: _surfaceLight,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              decoration: InputDecoration(
                                hintText: 'MM/AA',
                                filled: true,
                                fillColor: _surfaceLight,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              keyboardType: TextInputType.datetime,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              decoration: InputDecoration(
                                hintText: 'CVV',
                                filled: true,
                                fillColor: _surfaceLight,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              keyboardType: TextInputType.number,
                              obscureText: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Nombre del Titular',
                          prefixIcon: const Icon(Icons.person_outline_rounded, color: _primary, size: 20),
                          filled: true,
                          fillColor: _surfaceLight,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ] else if (metodoPagoSeleccionado == 'Transferencia') ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _primary.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _primary.withOpacity(0.2)),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Datos de la Cuenta para Transferencia:',
                              style: TextStyle(
                                  color: _primary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold),
                            ),
                            SizedBox(height: 8),
                            Text('🏦 Banco Pichincha (Ahorros)',
                                style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
                            SizedBox(height: 2),
                            Text('Número de cuenta: 2204567890',
                                style: TextStyle(color: _textSecondary, fontSize: 12.5)),
                            SizedBox(height: 2),
                            Text('Propietario: Taller AutoFix Centro S.A.',
                                style: TextStyle(color: _textSecondary, fontSize: 12.5)),
                            SizedBox(height: 2),
                            Text('RUC: 1792345678001',
                                style: TextStyle(color: _textSecondary, fontSize: 12.5)),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _surfaceLight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Nuevo Saldo Tras Pago:',
                              style: TextStyle(
                                  color: _textSecondary, fontSize: 12.5)),
                          Text(
                            '\$${nuevoSaldo.toStringAsFixed(2)}',
                            style: TextStyle(
                              color: nuevoSaldo == 0
                                  ? const Color(0xFF66BB6A)
                                  : const Color(0xFFFFB74D),
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text(
                    'Cancelar',
                    style: TextStyle(color: _textSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (montoIngresado <= 0) return;
                    try {
                      // ignore: avoid_print
                      print('ID de orden recibido: $ordenId');
                      await _vehiculoRepository.registrarPagoCliente(
                        ordenId,
                        montoAbono: montoIngresado,
                        metodoPago: metodoPagoSeleccionado,
                        montoTotalActual: montoTotal,
                        montoPagadoActual: montoPagado,
                      );

                      // Si el saldo resultante es 0, el carro sale del taller (se elimina del todo para el cliente)
                      if (nuevoSaldo <= 0) {
                        final String ownerName = _authRepository.currentUser?.userMetadata?['nombre']?.toString() ?? 'Cliente';
                        final String vehId = vehiculo['id']?.toString() ?? '';
                        
                        await PaymentHistoryHelper.registrarPago(
                          ordenId: ordenId,
                          vehiculoId: vehId,
                          marca: vehiculo['marca']?.toString() ?? '',
                          modelo: vehiculo['modelo']?.toString() ?? '',
                          placa: vehiculo['placa']?.toString() ?? '',
                          clienteNombre: ownerName,
                          montoTotal: montoTotal,
                          montoPagado: montoTotal,
                          metodoPago: metodoPagoSeleccionado,
                          fecha: orden['fecha_ingreso'] ?? DateTime.now().toIso8601String(),
                        );

                        // Se elimina el vehículo para que desaparezca de todo en la vista del cliente
                        if (vehId.isNotEmpty) {
                          await _vehiculoRepository.eliminarVehiculo(vehId);
                        }
                      }

                      if (context.mounted) {
                        Navigator.pop(context, true);
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(e.toString()),
                            backgroundColor: const Color(0xFFD32F2F),
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Confirmar Pago'),
                ),
              ],
            );
          },
        );
      },
    );

    if (pagado == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 ¡Pago/Abono registrado con éxito!'),
          backgroundColor: Color(0xFF2E7D32),
          behavior: SnackBarBehavior.floating,
        ),
      );
      _cargarVehiculos();
    }
  }
}
