import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../helpers/vehicle_photo_helper.dart';
import '../../repositories/orden_trabajo_repository.dart';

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
  final _ordenTrabajoRepository = OrdenTrabajoRepository();
  
  String? _photoPath;
  List<Map<String, dynamic>> _ordenesActivas = [];
  List<TaskItem> _todasLasTareas = [];
  bool _isLoading = false;

  bool get _isTerminado {
    if (_ordenesActivas.isEmpty) {
      return (widget.orden['estado']?.toString() ?? '').toLowerCase() == 'terminado';
    }
    return _ordenesActivas.any((o) => (o['estado']?.toString() ?? '').toLowerCase() == 'terminado');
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

  Future<void> _completarRevision() async {
    setState(() => _isLoading = true);
    
    try {
      // Completamos cada orden activa individualmente
      for (final orden in _ordenesActivas) {
        final String orderId = orden['id']?.toString() ?? '';
        final orderTasks = _todasLasTareas.where((t) => t.orderId == orderId).toList();
        
        double total = 0.0;
        int completedConteo = 0;
        for (final t in orderTasks) {
          if (t.completed) {
            total += _obtenerPrecioTarea(t.label);
            completedConteo++;
          }
        }
        
        if (total <= 0) {
          total = 35.0;
        }

        final String baseObservaciones = orden['observaciones']?.toString() ?? 'Servicio';
        final String nuevasObservaciones = '$baseObservaciones\n[Completado: $completedConteo/${orderTasks.length} tareas. Costo total calculado: \$$total]';

        await _ordenTrabajoRepository.completarRevisionOrden(
          orderId,
          montoTotal: total,
          observaciones: nuevasObservaciones,
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Revisión de todos los servicios completada con éxito.',
                  style: TextStyle(color: Colors.white, fontSize: 13.5),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF2E7D32),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: const Color(0xFFD32F2F),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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
                              onTap: _isTerminado
                                  ? null
                                  : () {
                                      setState(() {
                                        task.completed = !task.completed;
                                      });
                                    },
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

            // 4. Botón de Acción inferior
            Padding(
              padding: const EdgeInsets.all(24),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 52,
                decoration: BoxDecoration(
                  color: _isLoading || !allChecked || _isTerminado ? Colors.grey.shade400 : _primary,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: _isLoading || !allChecked || _isTerminado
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
                    onTap: _isLoading || _isTerminado
                        ? null
                        : (!allChecked
                            ? () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('⚠️ Debe marcar todas las tareas como completadas antes de finalizar la revisión.'),
                                    backgroundColor: Color(0xFFD32F2F),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            : _completarRevision),
                    child: Center(
                      child: _isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(_textSecondary),
                              ),
                            )
                          : Text(
                              _isTerminado ? 'Revisión Completa (Realizada)' : 'Revisión Completa',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.3,
                              ),
                            ),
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
}
