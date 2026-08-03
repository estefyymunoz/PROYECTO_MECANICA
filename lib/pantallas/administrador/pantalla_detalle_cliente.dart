// ==========================================
// APARTADO: Detalle del Cliente (Vista Administrador)
// DESCRIPCIÓN: Muestra la información de un cliente, sus vehículos asociados y sus respectivas órdenes de trabajo históricas.
// ==========================================

import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../repositorios/repositorio_orden_trabajo.dart';
import '../../ayudantes/ayudante_foto_vehiculo.dart';
import 'pantalla_formulario_orden.dart';

class ClientDetailScreen extends StatefulWidget {
  final Map<String, dynamic> cliente;

  const ClientDetailScreen({super.key, required this.cliente});

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen> {
  final _ordenRepository = OrdenTrabajoRepository();

  List<Map<String, dynamic>> _ordenes = [];
  Map<String, String> _vehiclePhotos = {};
  bool _isLoading = true;
  String? _errorMessage;

  // Lista de estados para la actualización
  static const List<String> _estados = [
    'Pendiente',
    'En Progreso',
    'Terminado',
    'Entregado',
  ];

  // ── Paleta de colores Premium Claro/Naranja (Homologado con Cliente) ─────
  static const Color _bg = Color(0xFFF3F5F9);
  static const Color _surface = Colors.white;
  static const Color _surfaceLight = Color(0xFFEDF3FD);
  static const Color _primary = Color(0xFFFF7A00);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _border = Color(0xFFD0DBEC);

  RealtimeChannel? _realtimeChannel;

  @override
  void initState() {
    super.initState();
    _cargarOrdenesDelCliente();
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    try {
      _realtimeChannel = Supabase.instance.client
          .channel('public:ordenes_trabajo:detail')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'ordenes_trabajo',
            callback: (payload) {
              if (mounted) {
                _cargarOrdenesDelCliente();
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

  // ── Cargar Órdenes del Cliente ───────────────────────────────────────────
  Future<void> _cargarOrdenesDelCliente() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final String clienteId = widget.cliente['id']?.toString() ?? '';
      final ordenes =
          await _ordenRepository.obtenerOrdenesPorCliente(clienteId);

      // Ordenar explícitamente de más reciente a más antiguo
      ordenes.sort((a, b) {
        final rawA = a['fecha_ingreso'];
        final rawB = b['fecha_ingreso'];
        if (rawA == null && rawB == null) return 0;
        if (rawA == null) return 1;
        if (rawB == null) return -1;
        final DateTime dateA = rawA is DateTime ? rawA : DateTime.tryParse(rawA.toString()) ?? DateTime(1970);
        final DateTime dateB = rawB is DateTime ? rawB : DateTime.tryParse(rawB.toString()) ?? DateTime(1970);
        return dateB.compareTo(dateA);
      });

      // Cargar fotos de los vehículos
      final Map<String, String> photos = {};
      for (final o in ordenes) {
        final vehiculo = o['vehiculos'] as Map<String, dynamic>?;
        final String? id = vehiculo?['id']?.toString();
        if (id != null) {
          final String? path = await VehiclePhotoHelper.getPhotoPath(id);
          if (path != null) {
            photos[id] = path;
          }
        }
      }

      if (mounted) {
        setState(() {
          _ordenes = ordenes;
          _vehiclePhotos = photos;
          _isLoading = false;
        });
      }
    } catch (e) {
      final errorText = e.toString().replaceFirst('Exception: ', '');
      if (errorText.contains('No hay una sesión de usuario activa')) {
        if (mounted) {
          Navigator.pushNamedAndRemoveUntil(
              context, '/login', (route) => false);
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

  // ── Actualizar Estado de Orden in-situ ───────────────────────────────────
  Future<void> _actualizarEstado(dynamic ordenId, String nuevoEstado) async {
    final index =
        _ordenes.indexWhere((o) => o['id']?.toString() == ordenId?.toString());
    final orden = index != -1 ? _ordenes[index] : null;

    if (orden != null) {
      final double montoTotal =
          (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
      final double montoPagado =
          (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;
      final double saldoRestante = orden['saldo_restante'] != null
          ? (orden['saldo_restante'] as num).toDouble()
          : (montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado);

      // Validación de Seguridad Bloqueante al Entregar
      if (nuevoEstado == 'Entregado' && saldoRestante > 0) {
        final cobradoEnModal = await _mostrarAlertaDespachoBloqueado(orden);
        if (cobradoEnModal != true) return;
      } else if (nuevoEstado == 'Terminado' || nuevoEstado == 'Entregado') {
        final cobroRealizado = await _mostrarModalCobro(orden);
        if (cobroRealizado != true) return;
      }
    }

    if (index != -1) {
      setState(() {
        _ordenes[index]['estado'] = nuevoEstado;
      });
    }

    try {
      await _ordenRepository.actualizarEstadoOrden(ordenId, nuevoEstado);

      if (!mounted) return;

      _mostrarSnackBar(
        mensaje: 'El estado se actualizó correctamente a "$nuevoEstado".',
        esError: false,
      );

      await _cargarOrdenesDelCliente();
    } catch (e) {
      if (mounted) {
        _mostrarSnackBar(
          mensaje: e.toString().replaceFirst('Exception: ', ''),
          esError: true,
        );
        _cargarOrdenesDelCliente();
      }
    }
  }

  // ── Alerta Bloqueante de Despacho sin Saldo Liquidado ────────────────────
  Future<bool?> _mostrarAlertaDespachoBloqueado(Map<String, dynamic> orden) async {
    final vehiculo = orden['vehiculos'] as Map<String, dynamic>?;
    final String placa = vehiculo?['placa']?.toString() ?? 'PLACA';
    final double montoTotal =
        (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double montoPagado =
        (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldoRestante = orden['saldo_restante'] != null
        ? (orden['saldo_restante'] as num).toDouble()
        : (montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado);

    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFD32F2F), width: 1.5),
          ),
          title: const Row(
            children: [
              Icon(Icons.block_rounded, color: Color(0xFFD32F2F), size: 28),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Entrega Bloqueada',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'El vehículo con placa "$placa" registra un saldo pendiente de \$${saldoRestante.toStringAsFixed(2)} por cobrar.',
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFD32F2F).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: const Color(0xFFD32F2F).withValues(alpha: 0.4)),
                ),
                child: const Text(
                  '⛔ Por políticas de seguridad del taller, no puedes entregar un vehículo con cuentas por cobrar abiertas.',
                  style: TextStyle(
                      color: Color(0xFFFF6B6B), fontSize: 12.5, height: 1.3),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text(
                'Cancelar Entrega',
                style: TextStyle(color: _textSecondary),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.pop(context, false);
                await _mostrarModalCobro(orden);
              },
              icon: const Icon(Icons.point_of_sale, size: 18),
              label: const Text('Registrar Cobro Ahora'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ── Modal de Cierre y Cobro (CloseOrderDialog) ───────────────────────────
  Future<bool?> _mostrarModalCobro(Map<String, dynamic> orden) async {
    final String? rawId = orden['id']?.toString();
    final String ordenId = (rawId != null && rawId.trim().isNotEmpty)
        ? rawId.trim()
        : '';

    // ignore: avoid_print
    print('ID de orden recibido en modal: $ordenId');

    if (ordenId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error: No se pudo obtener el ID de la orden de trabajo.'),
          backgroundColor: Color(0xFFD32F2F),
        ),
      );
      return false;
    }
    final double montoTotal =
        (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double montoPagadoPrevio =
        (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;

    final montoController = TextEditingController(
      text: montoPagadoPrevio > 0
          ? montoPagadoPrevio.toStringAsFixed(2)
          : montoTotal.toStringAsFixed(2),
    );

    String metodoPagoSeleccionado =
        orden['metodo_pago']?.toString() ?? 'Efectivo';

    final bool? registrado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            final double montoIngresado =
                double.tryParse(montoController.text.trim()) ?? 0.0;
            final double saldoRestante =
                montoTotal - montoIngresado < 0 ? 0.0 : montoTotal - montoIngresado;

            String estadoPagoCalculado = 'Pagado';
            if (montoIngresado <= 0) {
              estadoPagoCalculado = 'Pendiente';
            } else if (montoIngresado < montoTotal) {
              estadoPagoCalculado = 'Abono';
            } else {
              estadoPagoCalculado = 'Pagado';
            }

            return AlertDialog(
              backgroundColor: _surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: _border),
              ),
              title: const Row(
                children: [
                  Icon(Icons.point_of_sale_rounded,
                      color: _primary, size: 26),
                  SizedBox(width: 10),
                  Text(
                    'Cierre de Orden y Cobro',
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
                      'Ingresa el monto cobrado para registrar la transacción en caja y calcular saldos:',
                      style: TextStyle(color: _textSecondary, fontSize: 13.5),
                    ),
                    const SizedBox(height: 14),

                    // Cuadro de Resumen del Presupuesto Total
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _surfaceLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Presupuesto Total:',
                            style: TextStyle(
                                color: _textSecondary, fontSize: 13.5),
                          ),
                          Text(
                            '\$${montoTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              color: Color(0xFF66BB6A),
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Text(
                      'Monto Cobrado Actualmente (\$):',
                      style: TextStyle(
                          color: _textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: montoController,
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
                      'Método de Pago:',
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
                            value: 'Efectivo', child: Text('💵 Efectivo')),
                        DropdownMenuItem(
                            value: 'Transferencia',
                            child: Text('🏦 Transferencia')),
                        DropdownMenuItem(
                            value: 'Tarjeta', child: Text('💳 Tarjeta')),
                        DropdownMenuItem(value: 'Otro', child: Text('Otro')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setStateModal(() => metodoPagoSeleccionado = val);
                        }
                      },
                    ),

                    const SizedBox(height: 16),
                    // Indicador Dinámico de Saldo y Estatus
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: saldoRestante > 0
                            ? const Color(0xFFFFB74D).withValues(alpha: 0.12)
                            : const Color(0xFF66BB6A).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: saldoRestante > 0
                              ? const Color(0xFFFFB74D).withValues(alpha: 0.4)
                              : const Color(0xFF66BB6A).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Estatus Pago: $estadoPagoCalculado',
                                style: TextStyle(
                                  color: saldoRestante > 0
                                      ? const Color(0xFFFFB74D)
                                      : const Color(0xFF66BB6A),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          if (saldoRestante > 0) ...[
                            const SizedBox(height: 4),
                            Text(
                              '⚠️ Saldo pendiente: \$${saldoRestante.toStringAsFixed(2)} por cobrar al cliente.',
                              style: const TextStyle(
                                color: Color(0xFFFFB74D),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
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
                    try {
                      // ignore: avoid_print
                      print('ID de orden recibido: $ordenId');
                      await _ordenRepository.actualizarPagoOrden(
                        ordenId,
                        estadoPago: estadoPagoCalculado,
                        metodoPago: metodoPagoSeleccionado,
                        montoPagado: montoIngresado,
                        saldoRestante: saldoRestante,
                      );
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
                  child: const Text('Confirmar Cobro'),
                ),
              ],
            );
          },
        );
      },
    );

    return registrado;
  }

  // ── Eliminar Orden de Trabajo ───────────────────────────────────────────
  Future<void> _confirmarEliminacionOrden(String ordenId, String placa) async {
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
                'Eliminar Orden',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Text(
            '¿Estás seguro de que deseas eliminar la orden de trabajo para el vehículo con placa "$placa"? Esta acción no se puede deshacer.',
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
      _eliminarOrden(ordenId);
    }
  }

  Future<void> _eliminarOrden(String ordenId) async {
    try {
      await _ordenRepository.eliminarOrden(ordenId);

      if (!mounted) return;

      _mostrarSnackBar(
        mensaje: 'Orden de trabajo eliminada con éxito.',
        esError: false,
      );

      _cargarOrdenesDelCliente();
    } catch (e) {
      if (mounted) {
        _mostrarSnackBar(
          mensaje: e.toString().replaceFirst('Exception: ', ''),
          esError: true,
        );
      }
    }
  }

  void _mostrarSnackBar({required String mensaje, required bool esError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              esError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensaje,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
              ),
            ),
          ],
        ),
        backgroundColor:
            esError ? const Color(0xFFD32F2F) : const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ── Color según estado (Idéntico a AdminHomeScreen) ──────────────────────
  Color _obtenerColorEstado(String estado) {
    final estadoLower = estado.toLowerCase();
    if (estadoLower.contains('pendiente')) {
      return const Color(0xFFFFB74D); // Naranja / Amarillo
    } else if (estadoLower.contains('progreso') ||
        estadoLower.contains('reparacion') ||
        estadoLower.contains('reparación') ||
        estadoLower.contains('proceso')) {
      return const Color(0xFF29B6F6); // Azul
    } else if (estadoLower.contains('terminado') ||
        estadoLower.contains('listo')) {
      return const Color(0xFF66BB6A); // Verde
    } else if (estadoLower.contains('entregado')) {
      return const Color(0xFFAB47BC); // Púrpura
    }
    return _textSecondary;
  }

  // ── Formato de fecha (Idéntico a AdminHomeScreen) ────────────────────────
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

  // ── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final String nombreCliente = widget.cliente['nombre']?.toString() ?? 'Cliente';
    final String clienteId = widget.cliente['id']?.toString() ?? '';

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: _textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Órdenes de $nombreCliente',
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              widget.cliente['email']?.toString() ?? '',
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 12,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _cargarOrdenesDelCliente,
        color: _primary,
        backgroundColor: _surface,
        child: _buildBody(),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final resultado = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => OrdenFormScreen(
                clienteId: clienteId,
              ),
            ),
          );
          if (resultado == true && mounted) {
            _cargarOrdenesDelCliente();
          }
        },
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Nueva Orden',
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
                onPressed: _cargarOrdenesDelCliente,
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

    if (_ordenes.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 140),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.directions_car_outlined,
                    color: _textSecondary, size: 68),
                SizedBox(height: 20),
                Text(
                  'Este cliente no posee órdenes activas',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Crea una nueva orden de trabajo con el botón de abajo.',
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
      itemCount: _ordenes.length,
      itemBuilder: (context, index) {
        final orden = _ordenes[index];
        return _buildOrdenCard(orden);
      },
    );
  }

  // ── Tarjeta de Orden (Idéntica a AdminHomeScreen) ────────────────────────
  Widget _buildOrdenCard(Map<String, dynamic> orden) {
    final String ordenId = orden['id']?.toString() ?? '';
    final String estadoActual = orden['estado']?.toString() ?? 'Pendiente';
    final String observaciones =
        orden['observaciones']?.toString() ?? 'Sin observaciones';
    final double montoTotal =
        (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double montoPagado =
        (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldoRestante = orden['saldo_restante'] != null
        ? (orden['saldo_restante'] as num).toDouble()
        : (montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado);
    final String estadoPago = orden['estado_pago']?.toString() ?? 'Pendiente';
    final String fechaIngresoTexto = _formatearFecha(orden['fecha_ingreso']);

    // Extracción de datos del vehículo anidado
    final vehiculo = orden['vehiculos'] as Map<String, dynamic>?;
    final String placa = vehiculo?['placa']?.toString() ?? 'SIN PLACA';
    final String marca = vehiculo?['marca']?.toString() ?? 'Vehículo';

    final Color estadoColor = _obtenerColorEstado(estadoActual);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera Estructurada: Columna Principal
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Fila Superior (Control y Estado): Dropdown a la izquierda, Opciones (3 puntos) a la derecha
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Selector de Estado con su color característico
                    _buildEstadoDropdown(ordenId, estadoActual, estadoColor),
                    // Menú desplegable de opciones (Editar / Eliminar)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert,
                          color: _textSecondary, size: 22),
                      color: _surfaceLight,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: _border),
                      ),
                      onSelected: (option) async {
                        if (option == 'editar') {
                          final resultado = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => OrdenFormScreen(
                                ordenAEditar: orden,
                                clienteId: widget.cliente['id']?.toString(),
                              ),
                            ),
                          );
                          if (resultado == true && mounted) {
                            _cargarOrdenesDelCliente();
                          }
                        } else if (option == 'eliminar') {
                          _confirmarEliminacionOrden(ordenId, placa);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem<String>(
                          value: 'editar',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined,
                                  color: _primary, size: 18),
                              SizedBox(width: 10),
                              Text(
                                'Editar Orden',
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
                                'Eliminar Orden',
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

                const SizedBox(height: 12),

                // Fila Inferior (Identidad del Vehículo): Foto + Placa + Marca/Modelo con todo el ancho
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    // Foto del Vehículo
                    Container(
                      width: 44,
                      height: 44,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: _surfaceLight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _border, width: 1),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: (() {
                        final String? vehiculoId = vehiculo?['id']?.toString();
                        final String? photoPath = vehiculoId != null ? _vehiclePhotos[vehiculoId] : null;
                        if (photoPath != null) {
                          return kIsWeb
                              ? Image.network(photoPath, fit: BoxFit.cover)
                              : (File(photoPath).existsSync()
                                  ? Image.file(File(photoPath), fit: BoxFit.cover)
                                  : const Icon(Icons.directions_car, color: _primary, size: 24));
                        }
                        return const Icon(Icons.directions_car,
                            color: _primary, size: 24);
                      })(),
                    ),
                    // Contenedor de la Placa
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border:
                            Border.all(color: _primary.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        placa,
                        style: const TextStyle(
                          color: _primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Nombre completo del Vehículo con todo el ancho disponible
                    Expanded(
                      child: Text(
                        marca,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 14),
            const Divider(color: _border, height: 1),
            const SizedBox(height: 12),

            // Fecha de Ingreso
            Row(
              children: [
                Icon(Icons.calendar_today_outlined,
                    color: estadoColor, size: 15),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ingreso: $fechaIngresoTexto',
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Observaciones / Motivo
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.notes_outlined,
                    color: _textSecondary, size: 15),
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

            const SizedBox(height: 14),
            const Divider(color: _border, height: 1),
            const SizedBox(height: 12),

            // Monto Total
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Monto Presupuestado:',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '\$${montoTotal.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Color(0xFF66BB6A),
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Monto Pagado / Cobrado
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Monto Pagado / Cobrado:',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '\$${montoPagado.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: montoPagado > 0 ? const Color(0xFF29B6F6) : _textSecondary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            if (saldoRestante > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFB74D).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: const Color(0xFFFFB74D).withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded,
                            color: Color(0xFFFFB74D), size: 16),
                        const SizedBox(width: 6),
                        Text(
                          'Pendiente de Cobro ($estadoPago):',
                          style: const TextStyle(
                            color: Color(0xFFFFB74D),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '\$${saldoRestante.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Color(0xFFFFB74D),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Dropdown de Estado (Idéntico a AdminHomeScreen) ──────────────────────
  Widget _buildEstadoDropdown(
      dynamic ordenId, String estadoActual, Color estadoColor) {
    final valorSeleccionado =
        _estados.contains(estadoActual) ? estadoActual : _estados.first;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: estadoColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: estadoColor.withValues(alpha: 0.4)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: valorSeleccionado,
          icon: Icon(Icons.arrow_drop_down, color: estadoColor, size: 20),
          dropdownColor: _surfaceLight,
          style: TextStyle(
            color: estadoColor,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
          onChanged: (nuevoEstado) {
            if (nuevoEstado != null && nuevoEstado != estadoActual) {
              _actualizarEstado(ordenId, nuevoEstado);
            }
          },
          items: _estados.map((String estado) {
            final colorItem = _obtenerColorEstado(estado);
            return DropdownMenuItem<String>(
              value: estado,
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colorItem,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    estado,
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
        ),
      ),
    );
  }
}
