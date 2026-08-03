// ==========================================
// APARTADO: Notificaciones del Cliente
// DESCRIPCIÓN: Pantalla de alertas y avisos en tiempo real para mantener informado al cliente sobre el estado de sus vehículos y permitir pagos directos.
// ==========================================

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../repositorios/repositorio_vehiculo.dart';
import '../../repositorios/repositorio_autenticacion.dart';
import '../../ayudantes/ayudante_historial_pagos.dart';

class ClientNotificationsScreen extends StatefulWidget {
  const ClientNotificationsScreen({super.key});

  @override
  State<ClientNotificationsScreen> createState() =>
      _ClientNotificationsScreenState();
}

class _ClientNotificationsScreenState
    extends State<ClientNotificationsScreen> {
  final _vehiculoRepository = VehiculoRepository();
  final _authRepository = AuthRepository();

  List<Map<String, dynamic>> _notificaciones = [];
  bool _isLoading = true;
  String? _errorMessage;
  RealtimeChannel? _realtimeChannel;

  // ── Paleta de colores Premium Claro/Azul ─────────────────────────────────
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
    _cargarNotificaciones();
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    try {
      _realtimeChannel = Supabase.instance.client
          .channel('public:ordenes_trabajo:notificaciones')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'ordenes_trabajo',
            callback: (payload) {
              if (mounted) {
                _cargarNotificaciones();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'vehiculos',
            callback: (payload) {
              if (mounted) {
                _cargarNotificaciones();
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

  // ── Cargar Notificaciones de Cobro Pendiente y Estado de Servicios ────────
  Future<void> _cargarNotificaciones() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final vehiculos =
          await _vehiculoRepository.obtenerMisVehiculosConEstado();

      final itemsNotificacion = <Map<String, dynamic>>[];

      for (final v in vehiculos) {
        final ordenes = v['ordenes_trabajo'] as List<dynamic>? ?? [];
        for (final o in ordenes) {
          final double montoTotal =
              (o['monto_total'] as num?)?.toDouble() ?? 0.0;
          final double montoPagado =
              (o['monto_pagado'] as num?)?.toDouble() ?? 0.0;
          final double saldoRestante = o['saldo_restante'] != null
              ? (o['saldo_restante'] as num).toDouble()
              : (montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado);

          final String estadoPago =
              (o['estado_pago']?.toString() ?? 'Pendiente').toLowerCase();
          final String estado =
              (o['estado']?.toString() ?? 'Ingresado').toLowerCase();

          // Criterios de notificación: orden activa en taller (no entregada) OR saldo pendiente
          final bool inWorkshop = estado != 'entregado';
          final bool hasBalance = saldoRestante > 0 || estadoPago != 'pagado';

          if (inWorkshop || hasBalance) {
            itemsNotificacion.add({
              'vehiculo': v,
              'orden': o,
              'saldo_restante': saldoRestante,
              'monto_total': montoTotal,
              'monto_pagado': montoPagado,
            });
          }
        }
      }

      if (mounted) {
        setState(() {
          _notificaciones = itemsNotificacion;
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

  // ── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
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
        title: Row(
          children: [
            const Icon(Icons.notifications_active_rounded,
                color: _primary, size: 26),
            const SizedBox(width: 10),
            const Text(
              'Notificaciones',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (_notificaciones.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFD32F2F),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_notificaciones.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _cargarNotificaciones,
        color: _primary,
        backgroundColor: _surface,
        child: _buildBody(),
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
                onPressed: _cargarNotificaciones,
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

    if (_notificaciones.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 140),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.notifications_none_rounded,
                    color: _textSecondary, size: 68),
                SizedBox(height: 20),
                Text(
                  'Sin notificaciones pendientes',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  '¡Estás al día! No tienes cobros ni mantenimientos activos.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _textSecondary, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(18),
      itemCount: _notificaciones.length,
      itemBuilder: (context, index) {
        final item = _notificaciones[index];
        return _buildNotificationCard(item);
      },
    );
  }

  // ── Tarjeta de Notificación Interactiva ─────────────────────────────────
  Widget _buildNotificationCard(Map<String, dynamic> item) {
    final vehiculo = item['vehiculo'] as Map<String, dynamic>;
    final orden = item['orden'] as Map<String, dynamic>;
    final double saldoRestante = (item['saldo_restante'] as num).toDouble();
    final double montoTotal = (item['monto_total'] as num).toDouble();
    final double montoPagado = (item['monto_pagado'] as num).toDouble();

    final String placa = vehiculo['placa']?.toString() ?? 'PLACA';
    final String marca = vehiculo['marca']?.toString() ?? '';
    final String modelo = vehiculo['modelo']?.toString() ?? '';
    final String autoNombre = '$marca $modelo'.trim();

    final String estadoServicio = orden['estado']?.toString() ?? 'Ingresado';
    final String estadoPago = orden['estado_pago']?.toString() ?? 'Pendiente';
    final String observaciones = orden['observaciones']?.toString() ?? '';

    // Determinar ícono, color, título y descripción según estado
    IconData icon;
    Color statusColor;
    String notificationTitle;
    String notificationDesc;

    final String estadoLower = estadoServicio.toLowerCase();
    if (estadoLower == 'terminado') {
      icon = Icons.check_circle_rounded;
      statusColor = const Color(0xFF66BB6A); // Verde
      notificationTitle = '🛠️ Reparación Finalizada: $autoNombre';
      notificationDesc = '¡Tu vehículo está listo! Todas las tareas fueron completadas por el técnico. Puedes proceder al retiro y liquidación de saldo.';
    } else if (estadoLower == 'en progreso' || estadoLower == 'reparacion' || estadoLower == 'proceso') {
      icon = Icons.handyman_rounded;
      statusColor = const Color(0xFFFFB74D); // Naranja
      notificationTitle = '⚙️ Servicio en Curso: $autoNombre';
      
      // Extraer tareas realizadas/totales de observaciones
      String progresoTareas = '';
      if (observaciones.contains('[Completado:')) {
        final start = observaciones.indexOf('[Completado:');
        final end = observaciones.indexOf(']', start);
        if (end > start) {
          progresoTareas = ' ' + observaciones.substring(start + 1, end).replaceAll('tareas.', 'tareas realizadas.');
        }
      }
      notificationDesc = 'El técnico está trabajando activamente en tu auto.$progresoTareas\nEl estado se actualiza en tiempo real.';
    } else if (estadoLower == 'ingresado' || estadoLower == 'pendiente') {
      icon = Icons.content_paste_search_rounded;
      statusColor = const Color(0xFF29B6F6); // Azul
      notificationTitle = '📋 Vehículo Ingresado: $autoNombre';
      notificationDesc = 'Tu vehículo ha sido recibido en taller y se encuentra en cola para asignación de tareas.';
    } else {
      // Entregado pero con saldo
      icon = Icons.monetization_on_rounded;
      statusColor = const Color(0xFFFF7A00); // Naranja
      notificationTitle = '💰 Saldo Pendiente: $autoNombre';
      notificationDesc = 'Tu vehículo ya fue retirado del taller, pero registra un saldo pendiente de \$${saldoRestante.toStringAsFixed(2)} por cancelar.';
    }

    final bool isPaid = estadoPago.toLowerCase() == 'pagado' || saldoRestante <= 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: statusColor.withOpacity(0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: statusColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notificationTitle,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: _primary.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              placa,
                              style: const TextStyle(
                                  color: _primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Estado: $estadoServicio',
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              notificationDesc,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            const Divider(color: _border, height: 1),
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Saldo por Cobrar:',
                  style: TextStyle(color: _textSecondary, fontSize: 13),
                ),
                Text(
                  '\$${saldoRestante.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: isPaid ? const Color(0xFF66BB6A) : const Color(0xFFFFB74D),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Abonado \$${montoPagado.toStringAsFixed(2)} de \$${montoTotal.toStringAsFixed(2)}',
                  style: const TextStyle(color: _textSecondary, fontSize: 12),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (isPaid ? const Color(0xFF66BB6A) : const Color(0xFFFFB74D)).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: (isPaid ? const Color(0xFF66BB6A) : const Color(0xFFFFB74D)).withOpacity(0.3)),
                  ),
                  child: Text(
                    isPaid ? 'Pagado' : estadoPago,
                    style: TextStyle(
                      color: isPaid ? const Color(0xFF66BB6A) : const Color(0xFFFFB74D),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            
            if (!isPaid) ...[
              const SizedBox(height: 14),
              // Botón de Pago Directo desde la notificación
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    _mostrarDialogoPagoCliente(vehiculo, orden);
                  },
                  icon: const Icon(Icons.payment_rounded, size: 18, color: Colors.white),
                  label: const Text(
                    'Pagar / Abonar Ahora',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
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
                      await _vehiculoRepository.registrarPagoCliente(
                        ordenId,
                        montoAbono: montoIngresado,
                        metodoPago: metodoPagoSeleccionado,
                        montoTotalActual: montoTotal,
                        montoPagadoActual: montoPagado,
                      );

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
      _cargarNotificaciones();
    }
  }
}
