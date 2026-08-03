// ==========================================
// APARTADO: Formulario de Orden de Trabajo
// DESCRIPCIÓN: Formulario interactivo para registrar el ingreso del vehículo, agregar fotos de inventario inicial y configurar el presupuesto.
// ==========================================

import 'package:flutter/material.dart';
import '../../entidades/orden_trabajo.dart';
import '../../repositorios/repositorio_orden_trabajo.dart';

class OrdenFormScreen extends StatefulWidget {
  final Map<String, dynamic>? ordenAEditar;
  final String? clienteId;
  final String? preselectedVehiculoId;

  const OrdenFormScreen({
    super.key,
    this.ordenAEditar,
    this.clienteId,
    this.preselectedVehiculoId,
  });

  @override
  State<OrdenFormScreen> createState() => _OrdenFormScreenState();
}

class _OrdenFormScreenState extends State<OrdenFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _observacionesController = TextEditingController();
  final _montoController = TextEditingController();
  final _montoPagadoController = TextEditingController(text: '0');
  String _metodoPagoSeleccionado = 'Efectivo';

  final _ordenRepository = OrdenTrabajoRepository();

  List<Map<String, dynamic>> _vehiculos = [];
  String? _vehiculoSeleccionadoId;
  bool _isLoadingVehiculos = true;
  bool _isSaving = false;
  String? _errorMessageVehiculos;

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
    if (widget.ordenAEditar != null) {
      final o = widget.ordenAEditar!;
      _observacionesController.text = o['observaciones']?.toString() ?? '';
      _montoController.text = o['monto_total']?.toString() ?? '';
      _montoPagadoController.text = o['monto_pagado']?.toString() ?? '0';
      _metodoPagoSeleccionado = o['metodo_pago']?.toString() ?? 'Efectivo';
      _vehiculoSeleccionadoId =
          o['vehiculo_id']?.toString() ?? o['vehiculos']?['id']?.toString();
    } else if (widget.preselectedVehiculoId != null) {
      _vehiculoSeleccionadoId = widget.preselectedVehiculoId;
    }
    _cargarVehiculos();
  }

  @override
  void dispose() {
    _observacionesController.dispose();
    _montoController.dispose();
    _montoPagadoController.dispose();
    super.dispose();
  }

  // ── Cargar Lista de Vehículos (Filtrada por Cliente si aplica) ─────────
  Future<void> _cargarVehiculos() async {
    setState(() {
      _isLoadingVehiculos = true;
      _errorMessageVehiculos = null;
    });

    try {
      final List<Map<String, dynamic>> vehiculos;
      if (widget.clienteId != null && widget.clienteId!.isNotEmpty) {
        vehiculos = await _ordenRepository
            .obtenerVehiculosPorCliente(widget.clienteId!);
      } else {
        vehiculos = await _ordenRepository.obtenerTodosLosVehiculos();
      }

      if (mounted) {
        setState(() {
          _vehiculos = vehiculos;
          _isLoadingVehiculos = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessageVehiculos = e.toString().replaceFirst('Exception: ', '');
          _isLoadingVehiculos = false;
        });
      }
    }
  }

  // ── Lógica de Guardado (Creación / Edición) ──────────────────────────────
  Future<void> _guardarOrden() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_vehiculoSeleccionadoId == null) {
      _mostrarSnackBar(
        mensaje: 'Por favor, selecciona un vehículo.',
        esError: true,
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final bool esEdicion = widget.ordenAEditar != null;
      final String observaciones = _observacionesController.text.trim();
      final double montoTotal = double.parse(_montoController.text.trim());
      final double montoPagado =
          double.tryParse(_montoPagadoController.text.trim()) ?? 0.0;
      final double saldoRestante =
          montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado;

      String estadoPagoCalculado = 'Pendiente';
      if (montoPagado <= 0) {
        estadoPagoCalculado = 'Pendiente';
      } else if (montoPagado < montoTotal) {
        estadoPagoCalculado = 'Abonado';
      } else {
        estadoPagoCalculado = 'Pagado';
      }

      final String? metodoPagoParaGuardar =
          montoPagado > 0 ? _metodoPagoSeleccionado : null;

      if (esEdicion) {
        final String ordenId = widget.ordenAEditar!['id'].toString();
        await _ordenRepository.actualizarOrden(ordenId, {
          'vehiculo_id': _vehiculoSeleccionadoId,
          'observaciones': observaciones,
          'monto_total': montoTotal,
          'monto_pagado': montoPagado,
          'saldo_restante': saldoRestante,
          'estado_pago': estadoPagoCalculado,
          'metodo_pago': metodoPagoParaGuardar,
        });
      } else {
        final nuevaOrden = OrdenTrabajo(
          vehiculoId: _vehiculoSeleccionadoId!,
          fechaIngreso: DateTime.now(),
          estado: 'Pendiente',
          presupuestoAprobado: false,
          observaciones: observaciones,
          montoTotal: montoTotal,
          montoPagado: montoPagado,
          saldoRestante: saldoRestante,
          estadoPago: estadoPagoCalculado,
          metodoPago: metodoPagoParaGuardar,
        );
        await _ordenRepository.crearOrdenTrabajo(nuevaOrden);
      }

      if (!mounted) return;

      _mostrarSnackBar(
        mensaje: esEdicion
            ? 'Orden de trabajo actualizada con éxito.'
            : 'Orden de trabajo registrada con éxito.',
        esError: false,
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _mostrarSnackBar(
        mensaje: e.toString().replaceFirst('Exception: ', ''),
        esError: true,
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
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

  // ── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final bool esEdicion = widget.ordenAEditar != null;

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
        title: Text(
          esEdicion ? 'Editar Orden de Trabajo' : 'Nueva Orden de Trabajo',
          style: const TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeaderInfo(esEdicion),
              const SizedBox(height: 24),
              _buildFormCard(),
              const SizedBox(height: 28),
              _buildSubmitButton(esEdicion),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header Informativo ───────────────────────────────────────────────────
  Widget _buildHeaderInfo(bool esEdicion) {
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: _primary.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _primary.withValues(alpha: 0.3)),
          ),
          child: Icon(
            esEdicion ? Icons.edit_note : Icons.assignment_add,
            color: _primary,
            size: 28,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                esEdicion ? 'Modificar Orden' : 'Ingreso a Taller',
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                esEdicion
                    ? 'Actualiza las observaciones o el presupuesto asignado.'
                    : 'Genera una orden de reparación para un vehículo registrado.',
                style: const TextStyle(color: _textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Card del Formulario ──────────────────────────────────────────────────
  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(24),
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
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Dropdown de Selección de Vehículo
            _buildFieldLabel('Vehículo'),
            const SizedBox(height: 8),
            _buildVehiculoDropdown(),
            const SizedBox(height: 20),

            // Campo Observaciones / Motivo
            _buildFieldLabel('Observaciones / Motivo de ingreso'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _observacionesController,
              maxLines: 3,
              style: const TextStyle(color: _textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                hint: 'ej. Cambio de aceite, diagnóstico de frenos...',
                icon: Icons.notes_outlined,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa una descripción del trabajo u observaciones';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),

            // Campo Monto Total
            _buildFieldLabel('Monto Presupuestado (\$ USD)'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _montoController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: _textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                hint: 'ej. 150.00',
                icon: Icons.attach_money,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Ingresa el monto de la orden';
                }
                final parsed = double.tryParse(value.trim());
                if (parsed == null || parsed < 0) {
                  return 'Ingresa un monto válido mayor o igual a 0';
                }
                return null;
              },
            ),

            const SizedBox(height: 24),
            const Divider(color: _border, height: 1),
            const SizedBox(height: 20),

            // Título de Sección Estado y Cobro Inicial
            const Row(
              children: [
                Icon(Icons.payments_outlined, color: _primary, size: 22),
                SizedBox(width: 8),
                Text(
                  'Estado y Cobro Inicial',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Campo Monto Pagado / Anticipo
            _buildFieldLabel('Monto Pagado Hoy / Anticipo (\$ USD)'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _montoPagadoController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: _textPrimary, fontSize: 15),
              decoration: _inputDecoration(
                hint: '0.00',
                icon: Icons.payments_outlined,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),

            // Selector Método de Pago (se activa si anticipo > 0)
            Builder(
              builder: (context) {
                final double anticipo =
                    double.tryParse(_montoPagadoController.text.trim()) ?? 0.0;
                final bool estaHabilitado = anticipo > 0;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel('Método de Pago'),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _metodoPagoSeleccionado,
                      dropdownColor: _surfaceLight,
                      style: TextStyle(
                        color: estaHabilitado ? _textPrimary : _textSecondary,
                        fontSize: 14.5,
                      ),
                      decoration: _inputDecoration(
                        hint: 'Selecciona método',
                        icon: Icons.payment_outlined,
                      ).copyWith(
                        fillColor:
                            estaHabilitado ? _surfaceLight : _bg,
                      ),
                      onChanged: estaHabilitado
                          ? (String? val) {
                              if (val != null) {
                                setState(() => _metodoPagoSeleccionado = val);
                              }
                            }
                          : null,
                      items: const [
                        DropdownMenuItem(
                            value: 'Efectivo', child: Text('💵 Efectivo')),
                        DropdownMenuItem(
                            value: 'Transferencia',
                            child: Text('🏦 Transferencia')),
                        DropdownMenuItem(
                            value: 'Tarjeta', child: Text('💳 Tarjeta')),
                        DropdownMenuItem(
                            value: 'Otro', child: Text('Otro')),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ── Dropdown de Vehículos ────────────────────────────────────────────────
  Widget _buildVehiculoDropdown() {
    if (_isLoadingVehiculos) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _surfaceLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: _primary),
            ),
            SizedBox(width: 12),
            Text(
              'Cargando vehículos...',
              style: TextStyle(color: _textSecondary, fontSize: 14),
            ),
          ],
        ),
      );
    }

    if (_errorMessageVehiculos != null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFD32F2F).withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD32F2F)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline,
                color: Color(0xFFD32F2F), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _errorMessageVehiculos!,
                style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 13),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh, color: _textPrimary, size: 18),
              onPressed: _cargarVehiculos,
            ),
          ],
        ),
      );
    }

    if (_vehiculos.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _surfaceLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: const Text(
          'No hay vehículos registrados en el sistema',
          style: TextStyle(color: _textSecondary, fontSize: 14),
        ),
      );
    }

    return DropdownButtonFormField<String>(
      initialValue: _vehiculoSeleccionadoId,
      dropdownColor: _surfaceLight,
      style: const TextStyle(color: _textPrimary, fontSize: 14.5),
      decoration: _inputDecoration(
        hint: 'Selecciona un vehículo',
        icon: Icons.directions_car_outlined,
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Selecciona un vehículo de la lista';
        }
        return null;
      },
      onChanged: (String? nuevoValor) {
        setState(() => _vehiculoSeleccionadoId = nuevoValor);
      },
      items: _vehiculos.map((vehiculo) {
        final String id = vehiculo['id']?.toString() ?? '';
        final String placa = vehiculo['placa']?.toString() ?? 'SIN PLACA';
        final String marca = vehiculo['marca']?.toString() ?? '';
        final String modelo = vehiculo['modelo']?.toString() ?? '';
        final String label = '[$placa] $marca $modelo'.trim();

        return DropdownMenuItem<String>(
          value: id,
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
    );
  }

  // ── Botón de Guardar ─────────────────────────────────────────────────────
  Widget _buildSubmitButton(bool esEdicion) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        gradient: _isSaving
            ? null
            : const LinearGradient(
                colors: [_primary, _primaryDark],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
        color: _isSaving ? _surfaceLight : null,
        borderRadius: BorderRadius.circular(14),
        boxShadow: _isSaving
            ? []
            : [
                BoxShadow(
                  color: _primary.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _isSaving ? null : _guardarOrden,
          child: Center(
            child: _isSaving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(_textSecondary),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        esEdicion
                            ? Icons.check_rounded
                            : Icons.assignment_turned_in_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        esEdicion ? 'Guardar Cambios' : 'Crear Orden de Trabajo',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: _textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _textSecondary, fontSize: 14),
      prefixIcon: Icon(icon, color: _textSecondary, size: 20),
      filled: true,
      fillColor: _surfaceLight,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _border, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD32F2F), width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD32F2F), width: 1.5),
      ),
      errorStyle: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 12),
    );
  }
}
