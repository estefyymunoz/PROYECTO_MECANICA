// ==========================================
// APARTADO: Detalle de Servicio (Vista Mecánico)
// DESCRIPCIÓN: Interfaz interactiva para que el técnico asigne tareas, agregue servicios/repuestos, y marque el checklist como completado.
// ==========================================

import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../ayudantes/ayudante_foto_vehiculo.dart';
import '../../repositorios/repositorio_orden_trabajo.dart';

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

class PantallaDetalleServicioMecanico extends StatefulWidget {
  final Map<String, dynamic> vehiculo;
  final Map<String, dynamic> orden;

  const PantallaDetalleServicioMecanico({
    super.key,
    required this.vehiculo,
    required this.orden,
  });

  @override
  State<PantallaDetalleServicioMecanico> createState() =>
      _PantallaDetalleServicioMecanicoState();
}

class _PantallaDetalleServicioMecanicoState
    extends State<PantallaDetalleServicioMecanico> {
  final _ordenTrabajoRepository = OrdenTrabajoRepository();

  String? _photoPath;
  List<Map<String, dynamic>> _ordenesActivas = [];
  List<TaskItem> _todasLasTareas = [];
  bool _isLoading = false;

  // ── Paleta de colores AutoMecanic ─────────────────────────────────────────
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

  RealtimeChannel? _realtimeChannel;

  @override
  void initState() {
    super.initState();
    _cargarFoto();
    _cargarOrdenesActivas();
    _suscribirRealtime();
  }

  void _suscribirRealtime() {
    try {
      final String orderId = widget.orden['id']?.toString() ?? '';
      if (orderId.isNotEmpty) {
        _realtimeChannel = Supabase.instance.client
            .channel('public:ordenes_trabajo:mecanico_detalle_$orderId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'ordenes_trabajo',
              callback: (payload) {
                if (mounted) {
                  _cargarOrdenesActivas();
                }
              },
            )
            .subscribe();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_realtimeChannel != null) {
      Supabase.instance.client.removeChannel(_realtimeChannel!);
    }
    super.dispose();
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
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final String vehId = widget.vehiculo['id']?.toString() ?? '';
      if (vehId.isNotEmpty) {
        final data = await Supabase.instance.client
            .from('ordenes_trabajo')
            .select('*')
            .eq('vehiculo_id', vehId)
            .eq('id', widget.orden['id']?.toString() ?? '');

        if (mounted) {
          setState(() {
            _ordenesActivas = List<Map<String, dynamic>>.from(data);
            if (_ordenesActivas.isEmpty) {
              _ordenesActivas = [widget.orden];
            }
            _parsearTodasLasTareas();
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _ordenesActivas = [widget.orden];
            _parsearTodasLasTareas();
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _ordenesActivas = [widget.orden];
          _parsearTodasLasTareas();
        });
      }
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
            serviceType =
                serviceType[0].toUpperCase() + serviceType.substring(1);
          }
        }
      } else if (observaciones.contains('[Servicio:')) {
        final startIndex = observaciones.indexOf('[Servicio:') + 10;
        final endIndex = observaciones.indexOf(']', startIndex);
        if (startIndex > 10 && endIndex > startIndex) {
          serviceType = observaciones.substring(startIndex, endIndex).trim();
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

      for (final t in parsedList) {
        bool isTaskCompleted = isTerminado;
        String cleanLabel = t;
        if (t.startsWith('[X]')) {
          isTaskCompleted = true;
          cleanLabel = t.substring(3).trim();
        } else if (t.startsWith('[ ]')) {
          isTaskCompleted = false;
          cleanLabel = t.substring(3).trim();
        }
        items.add(TaskItem(
          label: cleanLabel,
          orderId: orderId,
          serviceType: serviceType,
          originalObservaciones: observaciones,
          completed: isTaskCompleted,
        ));
      }
    }

    setState(() {
      _todasLasTareas = items;
    });
  }

  Future<void> _toggleTask(TaskItem task) async {
    setState(() {
      task.completed = !task.completed;
      _isLoading = true;
    });

    try {
      final String orderId = task.orderId;
      final Map<String, dynamic> currentOrder = _ordenesActivas.firstWhere(
        (o) => o['id']?.toString() == orderId,
        orElse: () => widget.orden,
      );

      final String observaciones = currentOrder['observaciones']?.toString() ?? '';
      
      final orderTasks = _todasLasTareas.where((t) => t.orderId == orderId).toList();
      final completedConteo = orderTasks.where((t) => t.completed).length;
      final allFinished = completedConteo == orderTasks.length;

      final tasksString = orderTasks.map((t) => "${t.completed ? '[X]' : '[ ]'} ${t.label}").join(', ');

      String nuevasObservaciones = observaciones;
      if (observaciones.contains('Tareas:')) {
        final prefix = observaciones.split('Tareas:')[0];
        String cleanPrefix = prefix.replaceAll(RegExp(r'\n\[Completado:[^\]]+\]'), '');
        nuevasObservaciones = "${cleanPrefix}Tareas: $tasksString.";
      }

      double total = 0.0;
      for (final t in orderTasks) {
        if (t.completed) {
          total += _obtenerPrecioTarea(t.label);
        }
      }
      if (total <= 0) {
        total = 35.0; // Base rate
      }

      nuevasObservaciones = '$nuevasObservaciones\n[Completado: $completedConteo/${orderTasks.length} tareas. Costo total calculado: \$$total]';

      if (allFinished) {
        await _ordenTrabajoRepository.completarRevisionOrden(
          orderId,
          montoTotal: total,
          observaciones: nuevasObservaciones,
        );
        await _ordenTrabajoRepository.actualizarEstadoOrden(orderId, 'Terminado');
        _mostrarSnackBar(mensaje: '🎉 ¡Reparación finalizada con éxito!', esError: false);
      } else {
        final double montoPagado = (currentOrder['monto_pagado'] as num?)?.toDouble() ?? 0.0;
        final double nuevoSaldo = total - montoPagado < 0 ? 0.0 : total - montoPagado;
        String nuevoEstadoPago = 'Pendiente';
        if (nuevoSaldo <= 0) {
          nuevoEstadoPago = 'Pagado';
        } else if (montoPagado > 0) {
          nuevoEstadoPago = 'Abonado';
        }

        await Supabase.instance.client.from('ordenes_trabajo').update({
          'observaciones': nuevasObservaciones,
          'monto_total': total,
          'saldo_restante': nuevoSaldo,
          'estado_pago': nuevoEstadoPago,
        }).eq('id', orderId);
        _mostrarSnackBar(mensaje: 'Progreso guardado en tiempo real.', esError: false);
      }

      await _cargarOrdenesActivas();
    } catch (e) {
      if (mounted) {
        _mostrarSnackBar(mensaje: 'Error al guardar progreso: $e', esError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  double _obtenerPrecioTarea(String tarea) {
    final cleanName = tarea.toLowerCase().trim();
    for (final key in _preciosTareas.keys) {
      if (cleanName.contains(key) || key.contains(cleanName)) {
        return _preciosTareas[key]!;
      }
    }
    return 45.0; // Precio por defecto para repuestos o servicios raros
  }

  Future<void> _agregarNuevoServicio() async {
    String? servicioSeleccionado = _preciosTareas.keys.first;
    final customController = TextEditingController();
    bool esPersonalizado = false;

    final bool? aceptado = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: _surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'Añadir Servicio o Repuesto',
                style: TextStyle(
                    color: _textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Checkbox(
                        value: esPersonalizado,
                        activeColor: _primary,
                        onChanged: (val) {
                          setDialogState(() {
                            esPersonalizado = val ?? false;
                          });
                        },
                      ),
                      const Text('Servicio Personalizado',
                          style: TextStyle(color: _textPrimary, fontSize: 14)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (esPersonalizado)
                    TextField(
                      controller: customController,
                      style: const TextStyle(color: _textPrimary, fontSize: 14.5),
                      decoration: InputDecoration(
                        hintText: 'Ej. Cambio de bujías iridium',
                        hintStyle: const TextStyle(color: _textSecondary, fontSize: 13.5),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: _surfaceLight,
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      value: servicioSeleccionado,
                      dropdownColor: _surface,
                      style: const TextStyle(color: _textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: _surfaceLight,
                      ),
                      onChanged: (val) {
                        setDialogState(() {
                          servicioSeleccionado = val;
                        });
                      },
                      items: _preciosTareas.keys.map((key) {
                        return DropdownMenuItem<String>(
                          value: key,
                          child: Text(
                            '$key (\$${_preciosTareas[key]})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar',
                      style: TextStyle(color: _textSecondary)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _primary),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Aceptar',
                      style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );

    if (aceptado == true) {
      final String nombreFinal = esPersonalizado
          ? customController.text.trim()
          : (servicioSeleccionado ?? '');
      if (nombreFinal.isEmpty) return;

      setState(() => _isLoading = true);
      try {
        final String orderId = widget.orden['id']?.toString() ?? '';
        await _ordenTrabajoRepository.agregarTareaAOrden(orderId, nombreFinal);
        _mostrarSnackBar(mensaje: 'Servicio agregado con éxito.', esError: false);
        await _cargarOrdenesActivas();
      } catch (e) {
        setState(() => _isLoading = false);
        _mostrarSnackBar(
            mensaje: e.toString().replaceFirst('Exception: ', ''), esError: true);
      }
    }
  }

  Future<void> _completarRevision() async {
    setState(() => _isLoading = true);

    try {
      for (final orden in _ordenesActivas) {
        final String orderId = orden['id']?.toString() ?? '';
        final orderTasks =
            _todasLasTareas.where((t) => t.orderId == orderId).toList();

        double total = 0.0;
        int completedConteo = 0;
        for (final t in orderTasks) {
          if (t.completed) {
            total += _obtenerPrecioTarea(t.label);
            completedConteo++;
          }
        }

        if (total <= 0) {
          total = 35.0; // Cargo base mínimo
        }

        final String baseObservaciones =
            orden['observaciones']?.toString() ?? 'Servicio';
        
        // Quitar previas marcas de completado si existen
        String observacionesLimpias = baseObservaciones.replaceAll(RegExp(r'\n\[Completado:[^\]]+\]'), '');

        final String nuevasObservaciones =
            '$observacionesLimpias\n[Completado: $completedConteo/${orderTasks.length} tareas. Costo total calculado: \$$total]';

        await _ordenTrabajoRepository.completarRevisionOrden(
          orderId,
          montoTotal: total,
          observaciones: nuevasObservaciones,
        );
        
        // También cambiamos el estado del orden a "Terminado"
        await _ordenTrabajoRepository.actualizarEstadoOrden(orderId, 'Terminado');
      }

      if (!mounted) return;

      _mostrarSnackBar(
        mensaje: 'Revisión técnica completada y guardada con éxito.',
        esError: false,
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        _mostrarSnackBar(
            mensaje: e.toString().replaceFirst('Exception: ', ''), esError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _mostrarSnackBar({required String mensaje, required bool esError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(esError ? Icons.error_outline : Icons.check_circle_outline,
                color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(mensaje)),
          ],
        ),
        backgroundColor:
            esError ? const Color(0xFFD32F2F) : const Color(0xFF2E7D32),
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
    final String tituloVehiculo =
        '$marca $modelo ${anio != null ? '$anio' : ''}'.trim();

    final bool allChecked =
        _todasLasTareas.isNotEmpty && _todasLasTareas.every((t) => t.completed);

    final String estadoOrden = (_ordenesActivas.isNotEmpty
            ? _ordenesActivas.first['estado']?.toString()
            : widget.orden['estado']?.toString()) ??
        'Ingresado';
    final bool esTerminada = estadoOrden.toLowerCase() == 'terminado';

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
          'Checklist Técnico',
          style: TextStyle(
              color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Tarjeta del Vehículo
                    Container(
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
                            child: _photoPath != null
                                ? (kIsWeb
                                    ? Image.network(_photoPath!,
                                        fit: BoxFit.cover)
                                    : (File(_photoPath!).existsSync()
                                        ? Image.file(File(_photoPath!),
                                            fit: BoxFit.cover)
                                        : const Icon(
                                            Icons.directions_car_rounded,
                                            color: _primary,
                                            size: 28)))
                                : const Icon(Icons.directions_car_rounded,
                                    color: _primary, size: 28),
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
                                      fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Placa: $placa',
                                  style: const TextStyle(
                                      color: _textSecondary, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_ordenesActivas.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _buildResumenPagoMecanico(_ordenesActivas.first),
                    ],
                    const SizedBox(height: 24),

                    // 2. Encabezado Tareas
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Servicios / Checklist',
                          style: TextStyle(
                              color: _textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold),
                        ),
                        if (!esTerminada)
                          ElevatedButton.icon(
                            onPressed: _agregarNuevoServicio,
                            icon: const Icon(Icons.add, size: 16, color: Colors.white),
                            label: const Text('Añadir',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primary,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              elevation: 0,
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
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Text(
                            'Aún no hay servicios agregados a este vehículo.\nUsa el botón "Añadir" para registrar uno.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _textSecondary, height: 1.4),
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
                          final double precio = _obtenerPrecioTarea(task.label);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: task.completed ? _surfaceLight : _surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: task.completed
                                    ? _primary.withOpacity(0.4)
                                    : _border,
                                width: task.completed ? 1.5 : 1,
                              ),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: esTerminada
                                  ? null
                                  : () {
                                      _toggleTask(task);
                                    },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 14),
                                child: Row(
                                  children: [
                                    // Checkbox custom
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: task.completed
                                            ? _primary
                                            : Colors.transparent,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: task.completed
                                              ? _primary
                                              : _textSecondary
                                                  .withOpacity(0.5),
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
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            task.label,
                                            style: TextStyle(
                                              color: _textPrimary,
                                              fontSize: 14.5,
                                              fontWeight: task.completed
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              decoration: task.completed
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Precio: \$$precio',
                                            style: const TextStyle(
                                                color: _textSecondary,
                                                fontSize: 12),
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
                  ],
                ),
              ),
            ),

            // Botón de revisión completa inferior
            if (!esTerminada)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: _isLoading || !allChecked ? Colors.grey.shade400 : _primary,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: _isLoading || !allChecked
                        ? []
                        : [
                            BoxShadow(
                              color: _primary.withOpacity(0.25),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _isLoading
                          ? null
                          : (!allChecked
                              ? () {
                                  _mostrarSnackBar(
                                      mensaje:
                                          'Debes marcar todas las tareas como completadas antes de finalizar.',
                                      esError: true);
                                }
                              : _completarRevision),
                      child: Center(
                        child: _isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      _textSecondary),
                                ),
                              )
                            : const Text(
                                'Finalizar Trabajo / Guardar Costos',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.3,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.green.shade600,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Text(
                      'Revisión Completada (Realizada) ✓',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildResumenPagoMecanico(Map<String, dynamic> orden) {
    final double total = (orden['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double pagado = (orden['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldo = (orden['saldo_restante'] as num?)?.toDouble() ?? (total - pagado);
    final String estadoPago = orden['estado_pago']?.toString() ?? 'Pendiente';

    final bool isPaid = estadoPago.toLowerCase() == 'pagado' || saldo <= 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Estado de Pago:',
                style: TextStyle(color: _textSecondary, fontSize: 13, fontWeight: FontWeight.bold),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isPaid ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isPaid ? 'PAGADO ✓' : 'PENDIENTE ⏳',
                  style: TextStyle(
                    color: isPaid ? const Color(0xFF1B5E20) : const Color(0xFFC62828),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Costo Total:', style: TextStyle(color: _textSecondary, fontSize: 12.5)),
              Text('\$${total.toStringAsFixed(2)}', style: const TextStyle(color: _textPrimary, fontSize: 13.5, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Monto Pagado:', style: TextStyle(color: _textSecondary, fontSize: 12.5)),
              Text('\$${pagado.toStringAsFixed(2)}', style: const TextStyle(color: Color(0xFF2E7D32), fontSize: 13.5, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Saldo Restante:', style: TextStyle(color: _textSecondary, fontSize: 12.5)),
              Text(
                '\$${saldo.toStringAsFixed(2)}',
                style: TextStyle(
                  color: saldo <= 0 ? const Color(0xFF2E7D32) : const Color(0xFFFF7A00),
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
