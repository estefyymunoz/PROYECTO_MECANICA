// ==========================================
// APARTADO: Pantalla Principal Simplificada del Cliente
// DESCRIPCIÓN: Interfaz exclusiva para el rol Cliente. Muestra únicamente el estado del auto en mantenimiento, tareas realizadas por el mecánico, costo total, nombre del técnico y la opción de pago directo.
// ==========================================

import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../ayudantes/ayudante_foto_vehiculo.dart';
import '../../ayudantes/ayudante_historial_pagos.dart';
import '../../repositorios/repositorio_autenticacion.dart';
import '../../repositorios/repositorio_vehiculo.dart';
import 'pantalla_formulario_vehiculo.dart';

class PantallaClienteSimple extends StatefulWidget {
  const PantallaClienteSimple({super.key});

  @override
  State<PantallaClienteSimple> createState() => _PantallaClienteSimpleState();
}

class _PantallaClienteSimpleState extends State<PantallaClienteSimple> {
  final _authRepository = AuthRepository();
  final _vehiculoRepository = VehiculoRepository();
  final SupabaseClient _client = Supabase.instance.client;

  List<Map<String, dynamic>> _misVehiculos = [];
  Map<String, String> _vehiclePhotos = {};
  List<Map<String, dynamic>> _historialServicios = [];
  bool _isLoading = true;
  String? _errorMessage;
  RealtimeChannel? _realtimeChannel;

  // ── Paleta de colores Premium Claro/Naranja (AutoMecanic) ─────────────────
  static const Color _bg = Color(0xFFF3F5F9);
  static const Color _surface = Colors.white;
  static const Color _surfaceLight = Color(0xFFEDF3FD);
  static const Color _primary = Color(0xFFFF7A00);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _border = Color(0xFFD0DBEC);

  static const Map<String, double> _preciosTareas = {
    'amortiguadores delanteros': 110.0,
    'amortiguadores traseros': 90.0,
    'pastillas delanteras': 45.0,
    'pastillas traseras': 40.0,
    'discos de freno': 130.0,
    'líquido de frenos': 25.0,
    'batería nueva': 95.0,
    'bornes de batería': 15.0,
    'limpieza de alternador': 45.0,
    'cambio de aceite': 55.0,
    'filtro de aceite': 15.0,
    'lavado de motor': 20.0,
    'aditivo de motor': 12.0,
    'rotación de llantas': 18.0,
    'alineación': 35.0,
    'balanceo': 20.0,
    'presión de aire': 5.0,
    'suspensión delantera': 150.0,
    'amortiguador': 80.0,
  };

  @override
  void initState() {
    super.initState();
    _cargarDatosCliente();
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    try {
      _realtimeChannel = _client
          .channel('public:ordenes_trabajo:simple')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'ordenes_trabajo',
            callback: (payload) {
              if (mounted) {
                _cargarDatosCliente();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'vehiculos',
            callback: (payload) {
              if (mounted) {
                _cargarDatosCliente();
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_realtimeChannel != null) {
      _client.removeChannel(_realtimeChannel!);
    }
    super.dispose();
  }

  Future<void> _cargarDatosCliente() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final user = _authRepository.currentUser;
      if (user == null) {
        throw Exception('No hay una sesión de usuario activa.');
      }

      // Obtener vehículos de este cliente junto con todas sus órdenes filtradas
      final list = await _vehiculoRepository.obtenerMisVehiculosConEstado();

      final Map<String, String> photos = {};
      for (final v in list) {
        final String? id = v['id']?.toString();
        if (id != null) {
          final String? path = await VehiclePhotoHelper.getPhotoPath(id);
          if (path != null) {
            photos[id] = path;
          }
        }
      }

      // Cargar historial de reparaciones para las tarjetas inferiores
      final historial = await _vehiculoRepository.obtenerHistorialMantenimientoCliente();

      if (mounted) {
        setState(() {
          _misVehiculos = list;
          _vehiclePhotos = photos;
          _historialServicios = historial;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  // ── Métodos Auxiliares de Parseo ──────────────────────────────────────────
  Map<String, String>? _extraerMecanico(String observaciones) {
    final match = RegExp(r'\[Mecanico:\s*([^\s|]+)\s*\|\s*([^\]]+)\]')
        .firstMatch(observaciones);
    if (match != null) {
      return {
        'id': match.group(1)!.trim(),
        'nombre': match.group(2)!.trim(),
      };
    }
    return null;
  }

  List<Map<String, dynamic>> _extraerTareas(String observaciones, bool isTerminado) {
    if (observaciones.contains('Tareas:')) {
      final parts = observaciones.split('Tareas:');
      if (parts.length >= 2) {
        final tasksLine = parts[1].split('\n').first;
        return tasksLine
            .split(',')
            .map((t) => t.trim())
            .where((t) => t.isNotEmpty)
            .map((t) {
              bool comp = isTerminado;
              String label = t;
              if (t.startsWith('[X]')) {
                comp = true;
                label = t.substring(3).trim();
              } else if (t.startsWith('[ ]')) {
                comp = isTerminado ? true : false;
                label = t.substring(3).trim();
              }
              return {
                'label': label,
                'completed': comp,
              };
            })
            .toList();
      }
    }
    return [];
  }

  double _obtenerPrecioTarea(String tarea) {
    final cleanName = tarea.toLowerCase().trim();
    for (final key in _preciosTareas.keys) {
      if (cleanName.contains(key) || key.contains(cleanName)) {
        return _preciosTareas[key]!;
      }
    }
    return 45.0; // Valor por defecto
  }

  String _formatearFecha(dynamic fechaRaw) {
    if (fechaRaw == null) return 'Fecha no registrada';
    try {
      final fecha = fechaRaw is DateTime
          ? fechaRaw
          : DateTime.parse(fechaRaw.toString());
      final dia = fecha.day.toString().padLeft(2, '0');
      final mes = fecha.month.toString().padLeft(2, '0');
      final anio = fecha.year;
      final hora = fecha.hour.toString().padLeft(2, '0');
      final min = fecha.minute.toString().padLeft(2, '0');
      return '$dia/$mes/$anio a las $hora:$min';
    } catch (_) {
      return fechaRaw.toString();
    }
  }

  // ── Dialogo de Pago Directo ───────────────────────────────────────────────
  Future<void> _mostrarDialogoPago(Map<String, dynamic> orden, Map<String, dynamic> vehiculo) async {
    final String ordenId = orden['id']?.toString() ?? '';
    final double total = (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double pagado = (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldo = (orden['saldo_restante'] as num?)?.toDouble() ?? (total - pagado);

    final abonoController = TextEditingController(text: saldo.toStringAsFixed(2));
    String metodoPagoSeleccionado = 'Transferencia';
    double montoIngresado = saldo;

    final bool? pagadoOk = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            final double valorAbonar = double.tryParse(abonoController.text) ?? 0.0;
            final double nuevoSaldo = saldo - valorAbonar < 0 ? 0.0 : saldo - valorAbonar;

            return AlertDialog(
              backgroundColor: _surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Text(
                'Registrar Pago / Abono',
                style: TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Monto a Abonar (\$):',
                        style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: abonoController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                      decoration: InputDecoration(
                        hintText: '0.00',
                        prefixIcon: const Icon(Icons.attach_money_rounded, color: _primary, size: 20),
                        filled: true,
                        fillColor: _surfaceLight,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onChanged: (val) {
                        setStateModal(() {
                          montoIngresado = double.tryParse(val) ?? 0.0;
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    const Text('Método de Pago:',
                        style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: metodoPagoSeleccionado,
                      dropdownColor: _surfaceLight,
                      style: const TextStyle(color: _textPrimary, fontSize: 13.5),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: _surfaceLight,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Transferencia', child: Text('🏦 Transferencia bancaria')),
                        DropdownMenuItem(value: 'Tarjeta', child: Text('💳 Tarjeta de Crédito/Débito')),
                        DropdownMenuItem(value: 'Efectivo', child: Text('💵 Efectivo en Taller')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setStateModal(() => metodoPagoSeleccionado = val);
                        }
                      },
                    ),
                    if (metodoPagoSeleccionado == 'Tarjeta') ...[
                      const SizedBox(height: 14),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Número de Tarjeta (16 dígitos)',
                          prefixIcon: const Icon(Icons.credit_card_rounded, color: _primary, size: 20),
                          filled: true,
                          fillColor: _surfaceLight,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        keyboardType: TextInputType.number,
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
                            Text('Cuenta para Transferencia:',
                                style: TextStyle(color: _primary, fontSize: 12.5, fontWeight: FontWeight.bold)),
                            SizedBox(height: 6),
                            Text('🏦 Banco Pichincha (Ahorros)',
                                style: TextStyle(color: _textPrimary, fontSize: 12, fontWeight: FontWeight.bold)),
                            Text('Cuenta: 2204567890',
                                style: TextStyle(color: _textSecondary, fontSize: 11.5)),
                            Text('Taller AutoFix Centro S.A.',
                                style: TextStyle(color: _textSecondary, fontSize: 11.5)),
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
                          const Text('Nuevo Saldo:', style: TextStyle(color: _textSecondary, fontSize: 12.5)),
                          Text(
                            '\$${nuevoSaldo.toStringAsFixed(2)}',
                            style: TextStyle(
                              color: nuevoSaldo == 0 ? const Color(0xFF2E7D32) : const Color(0xFFFF7A00),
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
                  child: const Text('Cancelar', style: TextStyle(color: _textSecondary)),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: ElevatedButton.styleFrom(backgroundColor: _primary),
                  child: const Text('Confirmar Pago', style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );

    if (pagadoOk == true) {
      setState(() => _isLoading = true);
      try {
        await _vehiculoRepository.registrarPagoCliente(
          ordenId,
          montoAbono: montoIngresado,
          metodoPago: metodoPagoSeleccionado,
          montoTotalActual: total,
          montoPagadoActual: pagado,
        );

        final double nuevoSaldoCalculado = saldo - montoIngresado;
        if (nuevoSaldoCalculado <= 0) {
          final String ownerName = _authRepository.currentUser?.userMetadata?['nombre']?.toString() ?? 'Cliente';
          await PaymentHistoryHelper.registrarPago(
            ordenId: ordenId,
            vehiculoId: vehiculo['id']?.toString() ?? '',
            marca: vehiculo['marca']?.toString() ?? '',
            modelo: vehiculo['modelo']?.toString() ?? '',
            placa: vehiculo['placa']?.toString() ?? '',
            clienteNombre: ownerName,
            montoTotal: total,
            montoPagado: total,
            metodoPago: metodoPagoSeleccionado,
            fecha: orden['fecha_ingreso'] ?? DateTime.now().toIso8601String(),
          );
        }

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎉 ¡Pago/Abono registrado con éxito!'),
            backgroundColor: Color(0xFF2E7D32),
          ),
        );
        _cargarDatosCliente();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al procesar el pago: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        title: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.directions_car_rounded, color: _primary),
            SizedBox(width: 8),
            Text(
              'Estado de mi Vehículo',
              style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded, color: _primary),
            tooltip: 'Registrar Vehículo',
            onPressed: () async {
              final res = await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const VehiculoFormScreen()),
              );
              if (res == true) {
                _cargarDatosCliente();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: _textPrimary),
            onPressed: _cargarDatosCliente,
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            onPressed: () async {
              await _authRepository.logout();
              if (context.mounted) {
                Navigator.pushReplacementNamed(context, '/login');
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
                ? _buildErrorWidget()
                : _misVehiculos.isEmpty
                    ? _buildNoVehicleState()
                    : _buildContent(),
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 48),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'Ocurrió un error al cargar la información.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _cargarDatosCliente,
              style: ElevatedButton.styleFrom(backgroundColor: _primary),
              child: const Text('Reintentar', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoVehicleState() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _border, width: 1),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(color: _surfaceLight, shape: BoxShape.circle),
                  child: const Icon(Icons.construction_outlined, color: _textSecondary, size: 48),
                ),
                const SizedBox(height: 16),
                const Text(
                  'No tienes vehículos en reparación activa.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Si registraste tu vehículo recientemente, espera a que el mecánico asigne los servicios necesarios. Tu auto aparecerá aquí.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _textSecondary, fontSize: 13.5, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildHistorialSection(),
        ],
      ),
    );
  }

  Widget _buildContent() {
    // Tomamos el primer vehículo con orden activa del cliente
    final vehiculo = _misVehiculos.first;
    final String id = vehiculo['id']?.toString() ?? '';
    final String? photo = _vehiclePhotos[id];

    // Buscar orden activa
    final ordenes = List<Map<String, dynamic>>.from(vehiculo['ordenes_trabajo'] ?? []);
    final ordenActiva = ordenes.isNotEmpty
        ? ordenes.firstWhere(
            (o) => (o['estado']?.toString() ?? '').toLowerCase() != 'cancelado',
            orElse: () => ordenes.first,
          )
        : null;

    if (ordenActiva == null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildVehicleHeader(vehiculo),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _border),
              ),
              child: Column(
                children: [
                  Icon(Icons.check_circle_outline_rounded, color: Colors.green.shade600, size: 48),
                  const SizedBox(height: 16),
                  const Text(
                    '¡Tu vehículo no tiene órdenes de trabajo activas!\nEstá completamente al día.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _textSecondary, fontSize: 14.5, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _buildHistorialSection(),
          ],
        ),
      );
    }

    final String observaciones = ordenActiva['observaciones']?.toString() ?? '';
    final String estado = (ordenActiva['estado']?.toString() ?? 'Ingresado').toLowerCase();
    final bool isTerminado = estado == 'terminado';
    final mec = _extraerMecanico(observaciones);
    final listTareas = _extraerTareas(observaciones, isTerminado);

    final double total = (ordenActiva['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double pagado = (ordenActiva['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldo = (ordenActiva['saldo_restante'] as num?)?.toDouble() ?? (total - pagado);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isTerminado && saldo > 0) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32), size: 28),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '¡Reparación Finalizada!',
                                style: TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tu carro ya terminó la reparación y está listo. Por favor realiza tu pago de \$${saldo.toStringAsFixed(2)} para retirarlo.',
                                style: const TextStyle(color: Color(0xFF1B5E20), fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                // 1. Tarjeta del Vehículo
                _buildVehicleHeader(vehiculo),
                const SizedBox(height: 20),

                // 2. Tarjeta del Mecánico Asignado
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _border.withOpacity(0.5)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _primary.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.handyman_rounded, color: _primary, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Técnico Responsable',
                              style: TextStyle(color: _textSecondary, fontSize: 12),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              mec == null ? 'Sin asignar' : mec['nombre']!,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 3. Tareas que le van a hacer al carro (Checklist de Solo Lectura)
                const Text(
                  'Servicios y Reparaciones Realizadas:',
                  style: TextStyle(color: _textPrimary, fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                if (listTareas.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'El mecánico está evaluando el vehículo...',
                        style: TextStyle(color: _textSecondary, fontStyle: FontStyle.italic),
                      ),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: listTareas.length,
                    itemBuilder: (context, index) {
                      final t = listTareas[index];
                      final String label = t['label'] as String;
                      final bool completed = t['completed'] as bool;
                      final double precio = _obtenerPrecioTarea(label);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: completed ? _surfaceLight : _surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _border.withOpacity(0.6)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              completed ? Icons.check_circle : Icons.pending_actions_rounded,
                              color: completed ? const Color(0xFF2E7D32) : Colors.amber.shade700,
                              size: 18,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: _textPrimary,
                                  fontWeight: completed ? FontWeight.bold : FontWeight.normal,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Text(
                              '\$${precio.toStringAsFixed(2)}',
                              style: const TextStyle(color: _textSecondary, fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                
                const SizedBox(height: 24),
                // 4. Historial de Reparaciones pasadas en la parte inferior
                _buildHistorialSection(),
              ],
            ),
          ),
        ),
        // Panel de Pago Fijo al Fondo
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isTerminado) ...[
                Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: _primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tu vehículo está siendo atendido. Esperando el diagnóstico final de costos del mecánico.',
                        style: TextStyle(color: Colors.amber.shade900, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Presupuesto:', style: TextStyle(color: _textSecondary, fontSize: 13)),
                    Text('\$${total.toStringAsFixed(2)}',
                        style: const TextStyle(color: _textPrimary, fontSize: 14.5, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Abonado:', style: TextStyle(color: _textSecondary, fontSize: 13)),
                    Text('\$${pagado.toStringAsFixed(2)}',
                        style: const TextStyle(color: Color(0xFF2E7D32), fontSize: 14.5, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Saldo Restante (Por pagar):', style: TextStyle(color: _textSecondary, fontSize: 13)),
                    Text('\$${saldo.toStringAsFixed(2)}',
                        style: const TextStyle(color: Colors.redAccent, fontSize: 14.5, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 18),
                if (saldo > 0)
                  ElevatedButton.icon(
                    onPressed: () => _mostrarDialogoPago(ordenActiva, vehiculo),
                    icon: const Icon(Icons.payment_rounded, color: Colors.white),
                    label: const Text('Cancelar servicio', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle, color: Colors.green.shade800, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Servicio Totalmente Pagado ✓',
                          style: TextStyle(color: Colors.green.shade900, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVehicleHeader(Map<String, dynamic> vehiculo) {
    final String marca = vehiculo['marca']?.toString() ?? 'Auto';
    final String modelo = vehiculo['modelo']?.toString() ?? '';
    final String placa = vehiculo['placa']?.toString() ?? 'SIN PLACA';
    final String? anio = vehiculo['anio']?.toString();
    final String id = vehiculo['id']?.toString() ?? '';
    final String? photo = _vehiclePhotos[id];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surfaceLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            clipBehavior: Clip.antiAlias,
            child: photo != null
                ? (kIsWeb
                    ? Image.network(photo, fit: BoxFit.cover)
                    : (File(photo).existsSync()
                        ? Image.file(File(photo), fit: BoxFit.cover)
                        : const Icon(Icons.directions_car_rounded, color: _primary, size: 28)))
                : const Icon(Icons.directions_car_rounded, color: _primary, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$marca $modelo ${anio != null ? '$anio' : ''}'.trim(),
                  style: const TextStyle(color: _textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Placa: $placa',
                  style: const TextStyle(color: _textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
          // Menú Popup para editar datos en caso de error de escritura
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: _textSecondary, size: 22),
            color: _surface,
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
                if (resultado == true) {
                  _cargarDatosCliente();
                }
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
                      'Corregir Datos',
                      style: TextStyle(
                        color: _textPrimary,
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
    );
  }

  Widget _buildHistorialSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Historial de Servicios Realizados:',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (_historialServicios.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _border.withOpacity(0.5)),
            ),
            child: const Text(
              'No tienes registros de reparaciones pasadas.',
              style: TextStyle(color: _textSecondary, fontSize: 13, fontStyle: FontStyle.italic),
              textAlign: TextAlign.center,
            ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _historialServicios.length,
            itemBuilder: (context, index) {
              final h = _historialServicios[index];
              return _buildHistorialCard(h);
            },
          ),
      ],
    );
  }

  Widget _buildHistorialCard(Map<String, dynamic> orden) {
    final double total = (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final String fecha = _formatearFecha(orden['fecha_ingreso']);

    final vehiculo = orden['vehiculos'] as Map<String, dynamic>? ?? {};
    final String marca = vehiculo['marca']?.toString() ?? '';
    final String modelo = vehiculo['modelo']?.toString() ?? '';
    final String placa = vehiculo['placa']?.toString() ?? 'PLACA';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.015),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _mostrarDetallesHistorialDialog(orden),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: Color(0xFFE8F5E9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32), size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$marca $modelo ($placa)'.trim(),
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fecha,
                      style: const TextStyle(color: _textSecondary, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '\$${total.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: Color(0xFF2E7D32),
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Ver detalles',
                    style: TextStyle(color: _primary, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _mostrarDetallesHistorialDialog(Map<String, dynamic> orden) {
    final String observaciones = orden['observaciones']?.toString() ?? '';
    final double total = (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final String fecha = _formatearFecha(orden['fecha_ingreso']);

    final vehiculo = orden['vehiculos'] as Map<String, dynamic>? ?? {};
    final String marca = vehiculo['marca']?.toString() ?? '';
    final String modelo = vehiculo['modelo']?.toString() ?? '';
    final String placa = vehiculo['placa']?.toString() ?? 'PLACA';
    final String? anio = vehiculo['anio']?.toString();

    final mec = _extraerMecanico(observaciones);
    final listTareas = _extraerTareas(observaciones, true);

    final double pagado = (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldo = orden['saldo_restante'] != null
        ? (orden['saldo_restante'] as num).toDouble()
        : (total - pagado < 0 ? 0.0 : total - pagado);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.assignment_turned_in_rounded, color: _primary, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Detalle de Servicio',
                  style: const TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _surfaceLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$marca $modelo ${anio != null ? '($anio)' : ''}'.trim(),
                        style: const TextStyle(color: _textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text('Placa: $placa', style: const TextStyle(color: _textSecondary, fontSize: 12.5)),
                      const SizedBox(height: 2),
                      Text('Fecha: $fecha', style: const TextStyle(color: _textSecondary, fontSize: 12.5)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.engineering_rounded, color: _primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Mecánico Realizó', style: TextStyle(color: _textSecondary, fontSize: 11)),
                          Text(mec == null ? 'Sin asignar' : mec['nombre']!, style: const TextStyle(color: _textPrimary, fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Tareas Realizadas:',
                  style: TextStyle(color: _textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (listTareas.isEmpty)
                  const Text('No se registraron tareas en el checklist.', style: TextStyle(color: _textSecondary, fontSize: 13, fontStyle: FontStyle.italic))
                else
                  ...listTareas.map((t) {
                    final String label = t['label'] as String;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32), size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              label,
                              style: const TextStyle(color: _textPrimary, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                const SizedBox(height: 16),
                const Divider(color: _border),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Servicio:', style: TextStyle(color: _textSecondary, fontSize: 13.5, fontWeight: FontWeight.bold)),
                    Text('\$${total.toStringAsFixed(2)}', style: const TextStyle(color: Color(0xFF2E7D32), fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                if (saldo <= 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_rounded, color: Colors.green.shade700, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          'Servicio Pagado',
                          style: TextStyle(color: Colors.green.shade800, fontSize: 12.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar', style: TextStyle(color: _textSecondary)),
            ),
            if (saldo > 0)
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _mostrarDialogoPago(orden, vehiculo);
                },
                icon: const Icon(Icons.payment_rounded, color: Colors.white, size: 18),
                label: const Text('Cancelar servicio', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
          ],
        );
      },
    );
  }
}
