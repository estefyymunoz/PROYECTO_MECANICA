// ==========================================
// APARTADO: Repositorio de Órdenes de Trabajo
// DESCRIPCIÓN: Administra la creación, consulta y actualización de las órdenes de trabajo y detalles de servicio en Supabase.
// ==========================================

import 'package:supabase_flutter/supabase_flutter.dart';
import '../entidades/orden_trabajo.dart';

/// Repositorio encargado de gestionar la lógica de base de datos
/// para las órdenes de trabajo desde el panel de administración.
class OrdenTrabajoRepository {
  final SupabaseClient _client = Supabase.instance.client;

  // ─────────────────────────────────────────────────────────────────────────
  // Consultas
  // ─────────────────────────────────────────────────────────────────────────

  /// Obtiene todas las órdenes de trabajo incluyendo los datos
  /// del vehículo asociado y la información de contacto del usuario (dueño).
  Future<List<Map<String, dynamic>>> obtenerOrdenesConVehiculos() async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final List<dynamic> data = await _client
          .from('ordenes_trabajo')
          .select('*, vehiculos(*, usuarios(nombre, telefono))')
          .order('fecha_ingreso', ascending: false);

      return List<Map<String, dynamic>>.from(data);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al obtener las órdenes de trabajo: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al consultar las órdenes de trabajo: $e',
      );
    }
  }

  /// Obtiene las órdenes de trabajo para el panel de administración
  /// trayendo los datos básicos del vehículo asociado (placa, marca),
  /// ordenadas por fecha de ingreso descendente.
  Future<List<Map<String, dynamic>>> obtenerOrdenesAdmin() async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final List<dynamic> data = await _client
          .from('ordenes_trabajo')
          .select('*, vehiculos(placa, marca)')
          .order('fecha_ingreso', ascending: false);

      return List<Map<String, dynamic>>.from(data);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al obtener las órdenes del administrador: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al consultar las órdenes: $e',
      );
    }
  }

  /// Obtiene las órdenes de trabajo filtradas exclusivamente para un cliente específico,
  /// trayendo los datos del vehículo asociado (placa, marca), ordenadas por fecha descendente.
  Future<List<Map<String, dynamic>>> obtenerOrdenesPorCliente(
      String clienteId) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final List<dynamic> data = await _client
          .from('ordenes_trabajo')
          .select('*, vehiculos!inner(placa, marca, usuario_id)')
          .eq('vehiculos.usuario_id', clienteId)
          .order('fecha_ingreso', ascending: false);

      return List<Map<String, dynamic>>.from(data);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al obtener las órdenes del cliente: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al consultar las órdenes del cliente: $e',
      );
    }
  }

  /// Obtiene la lista de todos los vehículos registrados (id, placa, marca, modelo).
  /// Útil para poblar los selectores de vehículos (Dropdowns) al crear una orden.
  Future<List<Map<String, dynamic>>> obtenerTodosLosVehiculos() async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final List<dynamic> data = await _client
          .from('vehiculos')
          .select('id, placa, marca, modelo')
          .order('placa', ascending: true);

      return List<Map<String, dynamic>>.from(data);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al consultar los vehículos: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al obtener los vehículos: $e',
      );
    }
  }

  /// Obtiene los vehículos pertenecientes a un cliente específico (id, placa, marca, modelo).
  /// Útil para prefiltrar el selector (Dropdown) al crear una orden para ese cliente.
  Future<List<Map<String, dynamic>>> obtenerVehiculosPorCliente(
      String clienteId) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final List<dynamic> data = await _client
          .from('vehiculos')
          .select('id, placa, marca, modelo')
          .eq('usuario_id', clienteId)
          .order('placa', ascending: true);

      return List<Map<String, dynamic>>.from(data);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al consultar los vehículos del cliente: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al obtener los vehículos del cliente: $e',
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Mutaciones (Inserciones / Actualizaciones / Eliminaciones)
  // ─────────────────────────────────────────────────────────────────────────

  /// Crea una nueva orden de trabajo en la base de datos.
  Future<void> crearOrdenTrabajo(OrdenTrabajo orden) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      await _client.from('ordenes_trabajo').insert(orden.toJson());
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al crear la orden de trabajo: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al crear la orden de trabajo: $e',
      );
    }
  }

  /// Actualiza los datos generales de una orden de trabajo existente.
  Future<void> actualizarOrden(
    String ordenId,
    Map<String, dynamic> datos,
  ) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final String cleanId = ordenId.trim();
      if (cleanId.isEmpty) {
        throw Exception('El ID de la orden no puede estar vacío.');
      }

      final Map<String, dynamic> datosLimpios = {};
      datos.forEach((key, value) {
        if (value is String && value.trim().isEmpty) {
          datosLimpios[key] = null;
        } else {
          datosLimpios[key] = value;
        }
      });

      await _client.from('ordenes_trabajo').update(datosLimpios).eq('id', cleanId);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al actualizar la orden de trabajo: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al actualizar la orden de trabajo: $e',
      );
    }
  }

  /// Actualiza únicamente el estado de una orden de trabajo específica.
  Future<void> actualizarEstadoOrden(
    dynamic idOrden,
    String nuevoEstado,
  ) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final String cleanId = idOrden?.toString().trim() ?? '';
      if (cleanId.isEmpty) {
        throw Exception('El ID de la orden es inválido.');
      }

      await _client
          .from('ordenes_trabajo')
          .update({'estado': nuevoEstado})
          .eq('id', cleanId);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al actualizar el estado de la orden: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al actualizar el estado: $e',
      );
    }
  }

  /// Elimina una orden de trabajo existente de Supabase.
  Future<void> eliminarOrden(String ordenId) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final String cleanId = ordenId.trim();
      if (cleanId.isEmpty) {
        throw Exception('El ID de la orden no puede estar vacío.');
      }

      await _client.from('ordenes_trabajo').delete().eq('id', cleanId);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al eliminar la orden de trabajo: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al eliminar la orden de trabajo: $e',
      );
    }
  }

  /// Actualiza los datos de pago de una orden de trabajo (estado_pago, metodo_pago, monto_pagado, saldo_restante).
  Future<void> actualizarPagoOrden(
    dynamic idOrden, {
    required String estadoPago,
    String? metodoPago,
    double? montoPagado,
    double? saldoRestante,
  }) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final String cleanId = idOrden?.toString().trim() ?? '';
      // ignore: avoid_print
      print('ID de orden recibido: $cleanId');
      if (cleanId.isEmpty) {
        throw Exception('El ID de la orden es inválido.');
      }

      final String? cleanMetodoPago = (metodoPago != null && metodoPago.trim().isNotEmpty)
          ? metodoPago.trim()
          : null;

      final Map<String, dynamic> updateData = {
        'estado_pago': estadoPago,
        'metodo_pago': cleanMetodoPago,
      };
      if (montoPagado != null) {
        updateData['monto_pagado'] = montoPagado;
      }
      if (saldoRestante != null) {
        updateData['saldo_restante'] = saldoRestante;
      }

      await _client
          .from('ordenes_trabajo')
          .update(updateData)
          .eq('id', cleanId);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al registrar el cobro: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al registrar el cobro: $e',
      );
    }
  }

  /// Obtiene todas las órdenes de trabajo con datos de su vehículo y cliente para el módulo financiero.
  Future<List<Map<String, dynamic>>> obtenerHistorialFinanciero() async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final List<dynamic> data = await _client
          .from('ordenes_trabajo')
          .select('*, vehiculos(*, usuarios(nombre, email, telefono))')
          .order('fecha_ingreso', ascending: false);

      return List<Map<String, dynamic>>.from(data);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al obtener los datos financieros: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al consultar los datos financieros: $e',
      );
    }
  }

  /// Completa la revisión de una orden, actualizando su estado a 'Terminado',
  /// estableciendo el monto total calculado, el saldo restante, y
  /// actualizando las observaciones.
  Future<void> completarRevisionOrden(
    dynamic idOrden, {
    required double montoTotal,
    required String observaciones,
  }) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final String cleanId = idOrden?.toString().trim() ?? '';
      if (cleanId.isEmpty) {
        throw Exception('El ID de la orden es inválido.');
      }

      final Map<String, dynamic> currentOrder = await _client
          .from('ordenes_trabajo')
          .select('monto_pagado')
          .eq('id', cleanId)
          .single();
      final double montoPagado = (currentOrder['monto_pagado'] as num?)?.toDouble() ?? 0.0;
      final double nuevoSaldo = montoTotal - montoPagado < 0 ? 0.0 : montoTotal - montoPagado;
      String nuevoEstadoPago = 'Pendiente';
      if (nuevoSaldo <= 0) {
        nuevoEstadoPago = 'Pagado';
      } else if (montoPagado > 0) {
        nuevoEstadoPago = 'Abonado';
      }

      await _client.from('ordenes_trabajo').update({
        'estado': 'Terminado',
        'monto_total': montoTotal,
        'saldo_restante': nuevoSaldo,
        'estado_pago': nuevoEstadoPago,
        'observaciones': observaciones,
      }).eq('id', cleanId);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al completar la revisión de la orden: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al completar la revisión: $e',
      );
    }
  }

  /// Asigna un mecánico a la orden de trabajo escribiendo su ID y Nombre en observations.
  Future<void> asignarMecanicoAOrden(String ordenId, String mecanicoId, String mecanicoNombre) async {
    try {
      // 1. Obtener orden actual para leer observaciones
      final Map<String, dynamic> orden = await _client
          .from('ordenes_trabajo')
          .select('observaciones')
          .eq('id', ordenId)
          .single();
      
      String obs = orden['observaciones']?.toString() ?? '';
      
      // Quitar asignación previa si existe
      obs = obs.replaceAll(RegExp(r'\[Mecanico:[^\]]+\]\n?'), '');
      
      // Agregar nueva asignación
      final String nuevaAsignacion = '[Mecanico: $mecanicoId | $mecanicoNombre]';
      obs = '$nuevaAsignacion\n$obs'.trim();
      
      await _client
          .from('ordenes_trabajo')
          .update({'observaciones': obs})
          .eq('id', ordenId);
    } on PostgrestException catch (e) {
      throw Exception('Error al asignar mecánico: ${e.message}');
    }
  }

  /// Agrega una tarea (servicio o repuesto) a las observaciones de la orden.
  /// Formato: Tareas: tarea1, tarea2
  Future<void> agregarTareaAOrden(String ordenId, String tareaNombre) async {
    try {
      final Map<String, dynamic> orden = await _client
          .from('ordenes_trabajo')
          .select('observaciones')
          .eq('id', ordenId)
          .single();
      
      String obs = orden['observaciones']?.toString() ?? '';
      
      // Parsear las tareas actuales
      List<String> tareas = [];
      if (obs.contains('Tareas:')) {
        final parts = obs.split('Tareas:');
        if (parts.length >= 2) {
          final tasksLine = parts[1].split('\n').first;
          tareas = tasksLine
              .split(',')
              .map((t) => t.trim())
              .where((t) => t.isNotEmpty)
              .toList();
        }
      }
      
      // Añadir la nueva tarea con prefijo pendiente si no lo tiene
      final String taskWithPrefix = tareaNombre.trim().startsWith('[') 
          ? tareaNombre.trim() 
          : "[ ] ${tareaNombre.trim()}";
      tareas.add(taskWithPrefix);
      
      // Reconstruir observaciones sin la línea Tareas: previa
      String limpio = obs;
      if (obs.contains('Tareas:')) {
        final lines = obs.split('\n');
        final linesSinTareas = lines.where((l) => !l.startsWith('Tareas:'));
        limpio = linesSinTareas.join('\n');
      }
      
      final String nuevaLineaTareas = "Tareas: ${tareas.join(', ')}";
      obs = '$limpio\n$nuevaLineaTareas'.trim();
      
      await _client
          .from('ordenes_trabajo')
          .update({'observaciones': obs})
          .eq('id', ordenId);
    } on PostgrestException catch (e) {
      throw Exception('Error al agregar servicio: ${e.message}');
    }
  }
}
