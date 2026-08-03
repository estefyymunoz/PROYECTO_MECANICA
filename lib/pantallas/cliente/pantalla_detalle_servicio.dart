import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../ayudantes/ayudante_foto_vehiculo.dart';
import '../../ayudantes/ayudante_historial_pagos.dart';
import '../../repositorios/repositorio_autenticacion.dart';
import '../../repositorios/repositorio_vehiculo.dart';

class TaskItem {
  final String label;
  final String orderId;
  final String serviceType;
  final String originalObservaciones;
  bool completed;

  TaskItem({
    required this.label,
    required this.orderId,
    required this.serviceType,
    required this.originalObservaciones,
    this.completed = false,
  });
}

class DetalleServicioScreen extends StatefulWidget {
  final Map<String, dynamic> vehiculo;
  final Map<String, dynamic> orden;

  const DetalleServicioScreen({
    super.key,
    required this.vehiculo,
    required this.orden,
  });

  @override
  State<DetalleServicioScreen> createState() => _DetalleServicioScreenState();
}

class _DetalleServicioScreenState extends State<DetalleServicioScreen> {
  final _vehiculoRepository = VehiculoRepository();
  final _authRepository = AuthRepository();
  
  String? _photoPath;
  List<Map<String, dynamic>> _ordenesActivas = [];
  List<TaskItem> _todasLasTareas = [];
  bool _isLoading = false;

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

  // ── Paleta de colores Premium Claro/Azul ───────────────────────────────────
  static const Color _bg = Color(0xFFF3F5F9);
  static const Color _surface = Colors.white;
  static const Color _surfaceLight = Color(0xFFEDF3FD);
  static const Color _primary = Color(0xFFFF7A00);
  static const Color _textPrimary = Color(0xFF1E293B);
  static const Color _textSecondary = Color(0xFF64748B);
  static const Color _border = Color(0xFFD0DBEC);

  // Precios estimados para calcular el presupuesto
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
    _cargarFoto();
    _cargarOrdenesActivas();
  }

  Future<void> _cargarFoto() async {
    final String? id = widget.vehiculo['id']?.toString();
    if (id != null) {
      final path = await VehiclePhotoHelper.getPhotoPath(id);
      if (path != null && mounted) {
        setState(() {
          _photoPath = path;
        });
      }
    }
  }

  Future<void> _cargarOrdenesActivas() async {
    setState(() => _isLoading = true);
    try {
      final String vehId = widget.vehiculo['id']?.toString() ?? '';
      if (vehId.isNotEmpty) {
        final String currentEstado = (widget.orden['estado']?.toString() ?? '').toLowerCase();
        final List<dynamic> data;
        if (currentEstado == 'terminado') {
          data = await Supabase.instance.client
              .from('ordenes_trabajo')
              .select('*')
              .eq('vehiculo_id', vehId)
              .eq('id', widget.orden['id']?.toString() ?? '');
        } else {
          data = await Supabase.instance.client
              .from('ordenes_trabajo')
              .select('*')
              .eq('vehiculo_id', vehId)
              .not('estado', 'in', '("terminado", "cancelado")');
        }
        
        setState(() {
          _ordenesActivas = List<Map<String, dynamic>>.from(data);
          if (_ordenesActivas.isEmpty) {
            _ordenesActivas = [widget.orden];
          }
          _parsearTodasLasTareas();
        });
      } else {
        setState(() {
          _ordenesActivas = [widget.orden];
          _parsearTodasLasTareas();
        });
      }
    } catch (_) {
      setState(() {
        _ordenesActivas = [widget.orden];
        _parsearTodasLasTareas();
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _parsearTodasLasTareas() {
    final List<TaskItem> items = [];
    
    for (final orden in _ordenesActivas) {
      final String orderId = orden['id']?.toString() ?? '';
      final String observaciones = orden['observaciones']?.toString() ?? '';
      final String estado = orden['estado']?.toString() ?? 'Ingresado';
      final bool isTerminado = estado.toLowerCase() == 'terminado';
      
      String serviceType = 'Servicio General';
      if (observaciones.startsWith('[Servicio:')) {
        final startIndex = observaciones.indexOf(':') + 1;
        final endIndex = observaciones.indexOf(']');
        if (startIndex > 0 && endIndex > startIndex) {
          serviceType = observaciones.substring(startIndex, endIndex).trim();
          if (serviceType.isNotEmpty) {
            serviceType = serviceType[0].toUpperCase() + serviceType.substring(1);
          }
        }
      }
      
      List<String> parsedList = [];
      if (observaciones.contains('Tareas:')) {
        final parts = observaciones.split('Tareas:');
        if (parts.length >= 2) {
          final tasksLine = parts[1].split('\n').first;
          parsedList = tasksLine
              .split(',')
              .map((t) => t.trim())
              .where((t) => t.isNotEmpty)
              .toList();
        }
      }
      
      if (parsedList.isEmpty) {
        parsedList = ['Revisión General de $serviceType'];
      }
      
      for (final t in parsedList) {
        items.add(TaskItem(
          label: t,
          orderId: orderId,
          serviceType: serviceType,
          originalObservaciones: observaciones,
          completed: isTerminado ? true : false,
        ));
      }
    }
    
    setState(() {
      _todasLasTareas = items;
    });
  }

  double _obtenerPrecioTarea(String tarea) {
    final cleanName = tarea.toLowerCase();
    for (final key in _preciosTareas.keys) {
      if (cleanName.contains(key) || key.contains(cleanName)) {
        return _preciosTareas[key]!;
      }
    }
    return 45.0; // Precio por defecto
  }

    Future<void> _mostrarDialogoPago(Map<String, dynamic> orden) async {
    final String ordenId = orden['id']?.toString() ?? '';
    final double montoTotal = (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double montoPagado = (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldoRestante = (orden['saldo_restante'] as num?)?.toDouble() ?? (montoTotal - montoPagado);

    if (saldoRestante <= 0) {
      _mostrarSnackBar(mensaje: 'Esta orden ya está completamente pagada.', esError: false);
      return;
    }

    final abonoController = TextEditingController(text: saldoRestante.toStringAsFixed(2));
    String metodoPagoSeleccionado = 'Transferencia';
    double montoIngresado = saldoRestante;

    final bool? pagado = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            final double valorAbonar = double.tryParse(abonoController.text) ?? 0.0;
            final double nuevoSaldo = saldoRestante - valorAbonar < 0 ? 0.0 : saldoRestante - valorAbonar;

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
                    Text(
                      'Por favor, ingresa el monto que deseas abonar y tu método de pago.',
                      style: TextStyle(color: _textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 14),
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
                    const Text(
                      'Método de Pago:',
                      style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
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
                            Text(
                              'Cuenta para Transferencia:',
                              style: TextStyle(color: _primary, fontSize: 12.5, fontWeight: FontWeight.bold),
                            ),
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
                  onPressed: () async {
                    if (montoIngresado <= 0) return;
                    Navigator.pop(context, true);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: _primary),
                  child: const Text('Confirmar Pago', style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );

    if (pagado == true) {
      setState(() => _isLoading = true);
      try {
        await _vehiculoRepository.registrarPagoCliente(
          ordenId,
          montoAbono: montoIngresado,
          metodoPago: metodoPagoSeleccionado,
          montoTotalActual: montoTotal,
          montoPagadoActual: montoPagado,
        );

        final double nuevoSaldoCalculado = saldoRestante - montoIngresado;
        if (nuevoSaldoCalculado <= 0) {
          final String ownerName = _authRepository.currentUser?.userMetadata?['nombre']?.toString() ?? 'Cliente';
          await PaymentHistoryHelper.registrarPago(
            ordenId: ordenId,
            vehiculoId: widget.vehiculo['id']?.toString() ?? '',
            marca: widget.vehiculo['marca']?.toString() ?? '',
            modelo: widget.vehiculo['modelo']?.toString() ?? '',
            placa: widget.vehiculo['placa']?.toString() ?? '',
            clienteNombre: ownerName,
            montoTotal: montoTotal,
            montoPagado: montoTotal,
            metodoPago: metodoPagoSeleccionado,
            fecha: orden['fecha_ingreso'] ?? DateTime.now().toIso8601String(),
          );
        }

        _mostrarSnackBar(mensaje: '🎉 ¡Pago/Abono registrado con éxito!', esError: false);
        await _cargarOrdenesActivas();
      } catch (e) {
        _mostrarSnackBar(mensaje: e.toString(), esError: true);
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  void _mostrarSnackBar({required String mensaje, required bool esError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(esError ? Icons.error_outline : Icons.check_circle_outline, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(mensaje)),
          ],
        ),
        backgroundColor: esError ? const Color(0xFFD32F2F) : const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String marca = widget.vehiculo['marca']?.toString() ?? '';
    final String modelo = widget.vehiculo['modelo']?.toString() ?? '';
    final String placa = widget.vehiculo['placa']?.toString() ?? '';
    final int? anio = (widget.vehiculo['anio'] as num?)?.toInt();
    final String tituloVehiculo = '$marca $modelo ${anio != null ? '$anio' : ''}'.trim();

    // Fecha del servicio
    String formattedDate = 'Fecha no programada';
    if (_ordenesActivas.isNotEmpty && _ordenesActivas.first['fecha_ingreso'] != null) {
      final DateTime fecha = DateTime.parse(_ordenesActivas.first['fecha_ingreso']);
      formattedDate = "${fecha.day.toString().padLeft(2, '0')}/${fecha.month.toString().padLeft(2, '0')}/${fecha.year} a las ${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}";
    }

    final bool allChecked = _todasLasTareas.isNotEmpty && _todasLasTareas.every((t) => t.completed);

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Detalle de Servicio',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Tarjeta superior del vehículo
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _surfaceLight,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _border.withOpacity(0.5)),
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
                            child: _photoPath != null
                                ? (kIsWeb
                                    ? Image.network(_photoPath!, fit: BoxFit.cover)
                                    : (File(_photoPath!).existsSync()
                                        ? Image.file(File(_photoPath!), fit: BoxFit.cover)
                                        : const Icon(Icons.directions_car_rounded, color: _primary, size: 28)))
                                : const Icon(Icons.directions_car_rounded, color: _primary, size: 28),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tituloVehiculo,
                                  style: const TextStyle(
                                    color: _textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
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
                    ),
                    const SizedBox(height: 12),
                    // 2.1 Tarjeta del Mecánico
                    Builder(
                      builder: (context) {
                        final String observaciones = _ordenesActivas.isNotEmpty
                            ? (_ordenesActivas.first['observaciones']?.toString() ?? '')
                            : (widget.orden['observaciones']?.toString() ?? '');
                        final mec = _extraerMecanico(observaciones);
                        
                        return Container(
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
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      mec == null ? 'Sin asignar' : mec['nombre']!,
                                      style: const TextStyle(
                                        color: _textPrimary,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 18),

                    // 2. Tarjeta del Horario
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: _primary,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: _primary.withOpacity(0.15),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.calendar_today_rounded, color: Colors.white, size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  formattedDate,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.location_on_rounded, color: Colors.white70, size: 18),
                              const SizedBox(width: 10),
                              const Text(
                                'Taller AutoFix Centro',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    // 3. Tareas para el mecánico
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Tareas para el Mecánico',
                          style: TextStyle(
                            color: _textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (_ordenesActivas.length > 1)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${_ordenesActivas.length} Servicios',
                              style: const TextStyle(
                                color: _primary,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    if (_isLoading)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_todasLasTareas.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            'No hay tareas pendientes.',
                            style: TextStyle(color: _textSecondary),
                          ),
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _todasLasTareas.length,
                        itemBuilder: (context, index) {
                          final task = _todasLasTareas[index];
                          final double precioEstimado = _obtenerPrecioTarea(task.label);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: task.completed ? _surfaceLight : _surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: task.completed ? _primary.withOpacity(0.4) : _border.withOpacity(0.5),
                                width: task.completed ? 1.5 : 1,
                              ),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                child: Row(
                                  children: [
                                    // Checkbox circular custom
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: task.completed ? _primary : Colors.transparent,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: task.completed ? _primary : _textSecondary.withOpacity(0.5),
                                          width: 2,
                                        ),
                                      ),
                                      child: task.completed
                                          ? const Icon(
                                              Icons.check,
                                              size: 14,
                                              color: Colors.white,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            task.label,
                                            style: TextStyle(
                                              color: _textPrimary,
                                              fontSize: 14.5,
                                              fontWeight: task.completed ? FontWeight.bold : FontWeight.normal,
                                              decoration: task.completed ? TextDecoration.lineThrough : null,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Text(
                                                'Precio estimado: \$$precioEstimado',
                                                style: TextStyle(
                                                  color: _textSecondary.withOpacity(0.8),
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                '•  ${task.serviceType}',
                                                style: const TextStyle(
                                                  color: _primary,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    
                    if (_todasLasTareas.isNotEmpty && !allChecked) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline_rounded, color: Colors.red.shade700, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Atención: Todas las tareas para el mecánico deben estar completadas para continuar con la revisión.',
                                style: TextStyle(
                                  color: Colors.red.shade800,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // 4. Panel de Cobro y Factura (Vista Cliente)
            Builder(
              builder: (context) {
                if (_ordenesActivas.isEmpty) return const SizedBox();
                final orden = _ordenesActivas.first;
                final String estado = (orden['estado']?.toString() ?? 'Ingresado').toLowerCase();
                final double total = (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
                final double pagado = (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;
                final double saldo = (orden['saldo_restante'] as num?)?.toDouble() ?? (total - pagado);

                final bool revisionFinalizada = estado == 'terminado';

                if (!revisionFinalizada) {
                  return Container(
                    padding: const EdgeInsets.all(20),
                    margin: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _surfaceLight,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _border),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.hourglass_empty_rounded, color: _primary, size: 22),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Tu vehículo está siendo atendido. Esperando el diagnóstico de costos del mecánico.',
                            style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: _surface,
                    border: const Border(top: BorderSide(color: _border, width: 1.5)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Fila Resumen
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
                          const Text('Saldo Restante:', style: TextStyle(color: _textSecondary, fontSize: 13)),
                          Text('\$${saldo.toStringAsFixed(2)}',
                              style: const TextStyle(color: Colors.redAccent, fontSize: 14.5, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 16),

                      if (saldo > 0)
                        ElevatedButton.icon(
                          onPressed: () => _mostrarDialogoPago(orden),
                          icon: const Icon(Icons.payment_rounded, color: Colors.white),
                          label: const Text('Realizar Pago / Abonar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
