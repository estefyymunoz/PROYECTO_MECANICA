import 'package:flutter/material.dart';
import '../../repositories/vehiculo_repository.dart';
import 'cliente_home_screen.dart';

class ClientNotificationsScreen extends StatefulWidget {
  const ClientNotificationsScreen({super.key});

  @override
  State<ClientNotificationsScreen> createState() =>
      _ClientNotificationsScreenState();
}

class _ClientNotificationsScreenState
    extends State<ClientNotificationsScreen> {
  final _vehiculoRepository = VehiculoRepository();

  List<Map<String, dynamic>> _notificaciones = [];
  bool _isLoading = true;
  String? _errorMessage;

  // ── Paleta de colores Premium Oscura ────────────────────────────────────
  static const Color _bg = Color(0xFF0F1117);
  static const Color _surface = Color(0xFF1A1D27);
  static const Color _primary = Color(0xFFFF6B35);
  static const Color _textPrimary = Color(0xFFF0F0F0);
  static const Color _textSecondary = Color(0xFF9A9DB0);
  static const Color _border = Color(0xFF2E3246);

  @override
  void initState() {
    super.initState();
    _cargarNotificaciones();
  }

  // ── Cargar Notificaciones de Cobro Pendiente ─────────────────────────────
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

          // Genera alerta únicamente si hay dinero por cobrar o estado no pagado al 100%
          if (saldoRestante > 0 || estadoPago != 'pagado') {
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
                  '¡Estás al día! No tienes cobros ni mantenimientos pendientes.',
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

    final String estadoServicio = orden['estado']?.toString() ?? 'En Taller';
    final String estadoPago = orden['estado_pago']?.toString() ?? 'Pendiente';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFFB74D).withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 5),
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
                    color: const Color(0xFFFFB74D).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.notifications_active,
                      color: Color(0xFFFFB74D), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aviso de Pago: $autoNombre',
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 15.5,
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
                              color: _primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              placa,
                              style: const TextStyle(
                                color: _primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Estado Servicio: $estadoServicio',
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
            const Divider(color: _border, height: 1),
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Saldo Pendiente:',
                  style: TextStyle(color: _textSecondary, fontSize: 13),
                ),
                Text(
                  '\$${saldoRestante.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Color(0xFFFFB74D),
                    fontSize: 17,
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
                    color: const Color(0xFFFFB74D).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: const Color(0xFFFFB74D).withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    estadoPago,
                    style: const TextStyle(
                      color: Color(0xFFFFB74D),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Botón de Acción Directa
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ClienteHomeScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.payment_rounded, size: 18),
                label: const Text(
                  'Pagar / Liquidar Ahora',
                  style: TextStyle(fontWeight: FontWeight.bold),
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
        ),
      ),
    );
  }
}
