// ==========================================
// APARTADO: Panel Financiero del Administrador
// DESCRIPCIÓN: Visualización consolidada de ingresos cobrados, saldos pendientes y el historial detallado de abonos realizados por los clientes.
// ==========================================

import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../repositorios/repositorio_orden_trabajo.dart';
import '../../ayudantes/ayudante_historial_pagos.dart';
import '../../ayudantes/ayudante_foto_vehiculo.dart';

class AdminFinanceScreen extends StatefulWidget {
  const AdminFinanceScreen({super.key});

  @override
  State<AdminFinanceScreen> createState() => _AdminFinanceScreenState();
}

class _AdminFinanceScreenState extends State<AdminFinanceScreen> {
  final _ordenRepository = OrdenTrabajoRepository();

  List<Map<String, dynamic>> _todasLasOrdenes = [];
  List<Map<String, dynamic>> _ordenesFiltradas = [];
  Map<String, String> _vehiclePhotos = {};

  double _ingresosDia = 0.0;
  double _ingresosMes = 0.0;
  double _cuentasPorCobrar = 0.0;

  String _filtroEstadoPago = 'Todos';
  bool _isLoading = true;
  String? _errorMessage;
  RealtimeChannel? _realtimeChannel;

  // ── Paleta de colores Premium Claro/Naranja (Homologado con Cliente) ─────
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
    _cargarDatosFinancieros();
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    try {
      _realtimeChannel = Supabase.instance.client
          .channel('public:ordenes_trabajo:finance')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'ordenes_trabajo',
            callback: (payload) {
              if (mounted) {
                _cargarDatosFinancieros();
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

  // ── Cargar Datos y Calcular KPIs ────────────────────────────────────────
  Future<void> _cargarDatosFinancieros() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final dbOrdenes = await _ordenRepository.obtenerHistorialFinanciero();
      final localOrdenes = await PaymentHistoryHelper.obtenerPagosArchivados();
      final List<Map<String, dynamic>> ordenes = [...dbOrdenes, ...localOrdenes];

      // Ordenar las transacciones por fecha desc (más recientes primero)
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

      final ahora = DateTime.now();
      double acumuladoDia = 0.0;
      double acumuladoMes = 0.0;
      double acumuladoPendiente = 0.0;

      for (final o in ordenes) {
        final double montoTotal = (o['monto_total'] as num?)?.toDouble() ?? 0.0;
        final double montoPagado = (o['monto_pagado'] as num?)?.toDouble() ??
            ((o['estado_pago']?.toString().toLowerCase() == 'pagado')
                ? montoTotal
                : 0.0);
        final double saldoRestante = o['saldo_restante'] != null
            ? (o['saldo_restante'] as num).toDouble()
            : (montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado);

        final dynamic fechaRaw = o['fecha_ingreso'];

        DateTime? fecha;
        if (fechaRaw != null) {
          fecha = fechaRaw is DateTime
              ? fechaRaw
              : DateTime.tryParse(fechaRaw.toString());
        }

        // Ingresos cobrados efectivamente (sea abono o pagado total)
        if (montoPagado > 0) {
          if (fecha != null) {
            if (fecha.year == ahora.year &&
                fecha.month == ahora.month &&
                fecha.day == ahora.day) {
              acumuladoDia += montoPagado;
            }
            if (fecha.year == ahora.year && fecha.month == ahora.month) {
              acumuladoMes += montoPagado;
            }
          } else {
            acumuladoMes += montoPagado;
          }
        }

        // Cuentas por cobrar (saldo pendiente)
        acumuladoPendiente += saldoRestante;
      }

      if (mounted) {
        setState(() {
          _todasLasOrdenes = ordenes;
          _ordenesFiltradas = ordenes;
          _vehiclePhotos = photos;
          _ingresosDia = acumuladoDia;
          _ingresosMes = acumuladoMes;
          _cuentasPorCobrar = acumuladoPendiente;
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

  // ── Filtrado por Estatus de Pago ─────────────────────────────────────────
  void _aplicarFiltro(String estatus) {
    setState(() {
      _filtroEstadoPago = estatus;
      if (estatus == 'Todos') {
        _ordenesFiltradas = _todasLasOrdenes;
      } else {
        _ordenesFiltradas = _todasLasOrdenes.where((o) {
          final estadoPago =
              (o['estado_pago']?.toString() ?? 'Pendiente').toLowerCase();
          return estadoPago == estatus.toLowerCase();
        }).toList();
      }
    });
  }

  // ── Formato de Fecha ─────────────────────────────────────────────────────
  String _formatearFecha(dynamic fechaRaw) {
    if (fechaRaw == null) return 'Sin fecha';
    try {
      final fecha = fechaRaw is DateTime
          ? fechaRaw
          : DateTime.parse(fechaRaw.toString());
      final dia = fecha.day.toString().padLeft(2, '0');
      final mes = fecha.month.toString().padLeft(2, '0');
      final anio = fecha.year;
      return '$dia/$mes/$anio';
    } catch (_) {
      return fechaRaw.toString();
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
        title: const Row(
          children: [
            Icon(Icons.monetization_on_rounded, color: _primary, size: 26),
            SizedBox(width: 10),
            Text(
              'Finanzas y Caja Diaria',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _cargarDatosFinancieros,
        color: _primary,
        backgroundColor: _surface,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildKpiSection(),
              const SizedBox(height: 22),
              _buildFilterChips(),
              const SizedBox(height: 16),
              _buildSectionTitle('Bitácora de Transacciones (${_ordenesFiltradas.length})'),
              const SizedBox(height: 12),
              _buildTransactionsList(),
            ],
          ),
        ),
      ),
    );
  }

  // ── Sección de Tarjetas KPI ──────────────────────────────────────────────
  Widget _buildKpiSection() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                title: 'Ingresos del Día',
                amount: _ingresosDia,
                icon: Icons.today_rounded,
                color: const Color(0xFF66BB6A),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildKpiCard(
                title: 'Ingresos del Mes',
                amount: _ingresosMes,
                icon: Icons.calendar_month_rounded,
                color: const Color(0xFF29B6F6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildKpiCard(
          title: 'Cuentas por Cobrar',
          amount: _cuentasPorCobrar,
          icon: Icons.pending_actions_rounded,
          color: const Color(0xFFFFB74D),
          isFullWidth: true,
        ),
      ],
    );
  }

  Widget _buildKpiCard({
    required String title,
    required double amount,
    required IconData icon,
    required Color color,
    bool isFullWidth = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withValues(alpha: 0.3)),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '\$${amount.toStringAsFixed(2)}',
            style: TextStyle(
              color: color,
              fontSize: isFullWidth ? 22 : 19,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ── Chips de Filtro ──────────────────────────────────────────────────────
  Widget _buildFilterChips() {
    final opciones = ['Todos', 'Pagado', 'Pendiente'];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: opciones.map((opcion) {
          final isSelected = _filtroEstadoPago == opcion;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(opcion),
              selected: isSelected,
              onSelected: (_) => _aplicarFiltro(opcion),
              selectedColor: _primary,
              backgroundColor: _surface,
              side: BorderSide(
                color: isSelected ? _primary : _border,
              ),
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : _textSecondary,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: _textPrimary,
        fontSize: 16.5,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.3,
      ),
    );
  }

  // ── Lista de Transacciones ───────────────────────────────────────────────
  Widget _buildTransactionsList() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: CircularProgressIndicator(color: _primary),
        ),
      );
    }

    if (_errorMessage != null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFD32F2F).withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFD32F2F)),
        ),
        child: Text(
          _errorMessage!,
          style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 14),
        ),
      );
    }

    if (_ordenesFiltradas.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _border),
        ),
        child: const Column(
          children: [
            Icon(Icons.receipt_long_outlined,
                color: _textSecondary, size: 56),
            SizedBox(height: 14),
            Text(
              'No hay transacciones registradas bajo este filtro',
              textAlign: TextAlign.center,
              style: TextStyle(color: _textSecondary, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _ordenesFiltradas.length,
      itemBuilder: (context, index) {
        final orden = _ordenesFiltradas[index];
        return _buildTransactionCard(orden);
      },
    );
  }

  // ── Tarjeta de Transacción ───────────────────────────────────────────────
  Widget _buildTransactionCard(Map<String, dynamic> orden) {
    final String estadoPago = orden['estado_pago']?.toString() ?? 'Pendiente';
    final String metodoPago = orden['metodo_pago']?.toString() ?? 'N/A';
    final double montoTotal = (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double montoPagado = (orden['monto_pagado'] as num?)?.toDouble() ??
        (estadoPago.toLowerCase() == 'pagado' ? montoTotal : 0.0);
    final double saldoRestante = orden['saldo_restante'] != null
        ? (orden['saldo_restante'] as num).toDouble()
        : (montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado);

    final String fecha = _formatearFecha(orden['fecha_ingreso']);

    final vehiculo = orden['vehiculos'] as Map<String, dynamic>?;
    final cliente = vehiculo?['usuarios'] as Map<String, dynamic>?;

    final String clienteNombre =
        cliente?['nombre']?.toString() ?? 'Cliente';
    final String placa = vehiculo?['placa']?.toString() ?? 'PLACA';
    final String marca = vehiculo?['marca']?.toString() ?? 'Auto';

    final isPagado = estadoPago.toLowerCase() == 'pagado';
    final colorBadge = isPagado
        ? const Color(0xFF66BB6A)
        : const Color(0xFFFFB74D);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  clienteNombre,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '+\$${montoPagado.toStringAsFixed(2)}',
                    style: TextStyle(
                      color: colorBadge,
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (saldoRestante > 0)
                    Text(
                      'Debe \$${saldoRestante.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Color(0xFFFFB74D),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Foto del Vehículo (Miniatura)
              Container(
                width: 36,
                height: 36,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: _surfaceLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _border, width: 0.5),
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
                            : const Icon(Icons.directions_car, color: _primary, size: 20));
                  }
                  return const Icon(Icons.directions_car,
                      color: _primary, size: 20);
                })(),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  placa,
                  style: const TextStyle(
                    color: _primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                marca,
                style: const TextStyle(color: _textSecondary, fontSize: 13),
              ),
              const Spacer(),
              Text(
                fecha,
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.payment_rounded,
                      color: _textSecondary, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    'Método: $metodoPago',
                    style: const TextStyle(
                        color: _textSecondary, fontSize: 12.5),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorBadge.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colorBadge.withValues(alpha: 0.4)),
                ),
                child: Text(
                  estadoPago,
                  style: TextStyle(
                    color: colorBadge,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
