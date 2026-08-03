// ==========================================
// APARTADO: Historial de Vehículos
// DESCRIPCIÓN: Lista de los vehículos anteriormente reparados del cliente para consultar diagnósticos pasados.
// ==========================================

import 'package:flutter/material.dart';
import '../../repositorios/repositorio_vehiculo.dart';

class VehicleHistoryScreen extends StatefulWidget {
  const VehicleHistoryScreen({super.key});

  @override
  State<VehicleHistoryScreen> createState() => _VehicleHistoryScreenState();
}

class _VehicleHistoryScreenState extends State<VehicleHistoryScreen> {
  final _vehiculoRepository = VehiculoRepository();

  List<Map<String, dynamic>> _historialCompleto = [];
  List<Map<String, dynamic>> _historialFiltrado = [];
  List<String> _placasDisponibles = [];
  String? _placaSeleccionada;

  bool _isLoading = true;
  String? _errorMessage;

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
    _cargarHistorial();
  }

  // ── Cargar Historial ─────────────────────────────────────────────────────
  Future<void> _cargarHistorial() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final historial =
          await _vehiculoRepository.obtenerHistorialMantenimientoCliente();

      final Set<String> placas = {};
      for (final item in historial) {
        final v = item['vehiculos'] as Map<String, dynamic>?;
        final p = v?['placa']?.toString();
        if (p != null && p.isNotEmpty) placas.add(p);
      }

      if (mounted) {
        setState(() {
          _historialCompleto = historial;
          _historialFiltrado = historial;
          _placasDisponibles = ['Todos los vehículos', ...placas];
          _placaSeleccionada = 'Todos los vehículos';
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

  // ── Filtrar por Vehículo ─────────────────────────────────────────────────
  void _filtrarPorPlaca(String? placa) {
    if (placa == null) return;
    setState(() {
      _placaSeleccionada = placa;
      if (placa == 'Todos los vehículos') {
        _historialFiltrado = _historialCompleto;
      } else {
        _historialFiltrado = _historialCompleto.where((item) {
          final v = item['vehiculos'] as Map<String, dynamic>?;
          return v?['placa']?.toString() == placa;
        }).toList();
      }
    });
  }

  // ── Color por Estado ─────────────────────────────────────────────────────
  Color _obtenerColorEstado(String estado) {
    final estadoLower = estado.toLowerCase();
    if (estadoLower.contains('pendiente')) {
      return const Color(0xFF29B6F6);
    } else if (estadoLower.contains('progreso') ||
        estadoLower.contains('reparacion') ||
        estadoLower.contains('proceso')) {
      return const Color(0xFFFFB74D);
    } else if (estadoLower.contains('terminado') ||
        estadoLower.contains('listo')) {
      return const Color(0xFF66BB6A);
    } else if (estadoLower.contains('entregado')) {
      return const Color(0xFFAB47BC);
    }
    return _textSecondary;
  }

  // ── Formatear Fecha ──────────────────────────────────────────────────────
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
            Icon(Icons.history_rounded, color: _primary, size: 26),
            SizedBox(width: 10),
            Text(
              'Historial de Mantenimiento',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _cargarHistorial,
        color: _primary,
        backgroundColor: _surface,
        child: Column(
          children: [
            if (_placasDisponibles.length > 2) _buildFilterDropdown(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  // ── Selector de Filtro por Vehículo ─────────────────────────────────────
  Widget _buildFilterDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      color: _surface,
      child: Row(
        children: [
          const Icon(Icons.filter_list_rounded, color: _primary, size: 20),
          const SizedBox(width: 10),
          const Text(
            'Filtrar por auto:',
            style: TextStyle(color: _textSecondary, fontSize: 13.5),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: _surfaceLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _placaSeleccionada,
                  dropdownColor: _surfaceLight,
                  style: const TextStyle(color: _textPrimary, fontSize: 13.5),
                  isExpanded: true,
                  onChanged: _filtrarPorPlaca,
                  items: _placasDisponibles.map((String placa) {
                    return DropdownMenuItem<String>(
                      value: placa,
                      child: Text(placa, overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ],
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
                onPressed: _cargarHistorial,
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

    if (_historialFiltrado.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 140),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.history_toggle_off_rounded,
                    color: _textSecondary, size: 68),
                SizedBox(height: 20),
                Text(
                  'No hay registros de mantenimiento aún',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Los servicios realizados a tus autos aparecerán aquí.',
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
      itemCount: _historialFiltrado.length,
      itemBuilder: (context, index) {
        final item = _historialFiltrado[index];
        return _buildTimelineCard(item, isLast: index == _historialFiltrado.length - 1);
      },
    );
  }

  // ── Tarjeta en Formato Línea de Tiempo ──────────────────────────────────
  Widget _buildTimelineCard(Map<String, dynamic> orden, {required bool isLast}) {
    final String estado = orden['estado']?.toString() ?? 'Pendiente';
    final String observaciones =
        orden['observaciones']?.toString() ?? 'Sin observaciones';
    final double montoTotal =
        (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final String fechaTexto = _formatearFecha(orden['fecha_ingreso']);

    final vehiculo = orden['vehiculos'] as Map<String, dynamic>?;
    final String placa = vehiculo?['placa']?.toString() ?? 'PLACA';
    final String marca = vehiculo?['marca']?.toString() ?? '';
    final String modelo = vehiculo?['modelo']?.toString() ?? '';
    final String autoNombre = '$marca $modelo'.trim();

    final Color colorEstado = _obtenerColorEstado(estado);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Indicador de Línea de Tiempo (Timeline Node)
          Column(
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: colorEstado,
                  shape: BoxShape.circle,
                  border: Border.all(color: _bg, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: colorEstado.withValues(alpha: 0.4),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: _border,
                  ),
                ),
            ],
          ),

          const SizedBox(width: 14),

          // Tarjeta Informativa
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _border, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Cabecera: Placa + Auto + Badge Estado
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: _primary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: _primary.withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                placa,
                                style: const TextStyle(
                                  color: _primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                autoNombre.isEmpty ? 'Vehículo' : autoNombre,
                                style: const TextStyle(
                                  color: _textPrimary,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Badge de Estado
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: colorEstado.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: colorEstado.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          estado,
                          style: TextStyle(
                            color: colorEstado,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),
                  const Divider(color: _border, height: 1),
                  const SizedBox(height: 10),

                  // Fecha
                  Row(
                    children: [
                      Icon(Icons.calendar_today_outlined,
                          color: colorEstado, size: 14),
                      const SizedBox(width: 8),
                      Text(
                        fechaTexto,
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Observaciones / Trabajo Realizado
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.build_outlined,
                          color: _textSecondary, size: 14),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          observaciones,
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 13,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Presupuesto / Monto
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Monto Total:',
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '\$${montoTotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Color(0xFF66BB6A),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
