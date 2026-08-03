// ==========================================
// APARTADO: Repositorio de Vehículos
// DESCRIPCIÓN: Administra el registro, consulta y eliminación de vehículos en la base de datos de Supabase.
// ==========================================

import 'package:supabase_flutter/supabase_flutter.dart';
import '../entidades/vehiculo.dart';

/// Repositorio encargado de gestionar la información de los vehículos
/// y sus órdenes de trabajo asociadas para la vista del cliente.
class VehiculoRepository {
  final SupabaseClient _client = Supabase.instance.client;

  // ─────────────────────────────────────────────────────────────────────────
  // Consultas
  // ─────────────────────────────────────────────────────────────────────────

  /// Obtiene todos los vehículos pertenecientes al usuario autenticado actual,
  /// incluyendo sus órdenes de trabajo asociadas (estado, monto_total, observaciones).
  ///
  /// Lanza una [Exception] si no hay una sesión activa o si la consulta falla.
  Future<List<Map<String, dynamic>>> obtenerMisVehiculosConEstado() async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final String userId = session.user.id;

      final List<dynamic> data = await _client
          .from('vehiculos')
          .select('*, ordenes_trabajo(*)')
          .eq('usuario_id', userId);

      final list = List<Map<String, dynamic>>.from(data);
      
      final List<Map<String, dynamic>> filteredList = [];

      for (final v in list) {
        final originalOrders = List<Map<String, dynamic>>.from(v['ordenes_trabajo'] ?? []);
        
        final activeOrders = originalOrders.where((o) {
          final String estado = (o['estado']?.toString() ?? '').toLowerCase();
          final String estadoPago = (o['estado_pago']?.toString() ?? '').toLowerCase();
          final double saldoRestante = (o['saldo_restante'] as num?)?.toDouble() ?? 0.0;
          
          final bool isFinished = estado == 'terminado' || estado == 'entregado';
          final bool isPaid = estadoPago == 'pagado' || saldoRestante <= 0;
          
          return !isFinished || !isPaid;
        }).toList();

        v['ordenes_trabajo'] = activeOrders;

        if (originalOrders.isEmpty || activeOrders.isNotEmpty) {
          filteredList.add(v);
        }
      }

      return filteredList;
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al consultar tus vehículos: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al obtener tus vehículos: $e',
      );
    }
  }

  /// Obtiene el historial completo de todas las órdenes de trabajo de los vehículos del cliente autenticado.
  Future<List<Map<String, dynamic>>>
      obtenerHistorialMantenimientoCliente() async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final String userId = session.user.id;

      final List<dynamic> data = await _client
          .from('ordenes_trabajo')
          .select('*, vehiculos!inner(id, placa, marca, modelo, usuario_id)')
          .eq('vehiculos.usuario_id', userId)
          .order('fecha_ingreso', ascending: false);

      return List<Map<String, dynamic>>.from(data);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al obtener tu historial de mantenimiento: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al consultar tu historial de mantenimiento: $e',
      );
    }
  }

  /// Registra un abono o pago completo realizado directamente por el cliente desde su app.
  Future<void> registrarPagoCliente(
    dynamic ordenId, {
    required double montoAbono,
    required String metodoPago,
    required double montoTotalActual,
    required double montoPagadoActual,
  }) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final String cleanOrdenId = ordenId?.toString().trim() ?? '';
      // ignore: avoid_print
      print('ID de orden recibido: $cleanOrdenId');
      if (cleanOrdenId.isEmpty) {
        throw Exception('El ID de la orden es inválido.');
      }

      final String? cleanMetodoPago =
          metodoPago.trim().isNotEmpty ? metodoPago.trim() : null;

      final double nuevoMontoPagado = montoPagadoActual + montoAbono;
      final double nuevoSaldoRestante =
          montoTotalActual - nuevoMontoPagado < 0
              ? 0.0
              : montoTotalActual - nuevoMontoPagado;

      String nuevoEstadoPago = 'Pagado';
      if (nuevoMontoPagado <= 0) {
        nuevoEstadoPago = 'Pendiente';
      } else if (nuevoMontoPagado < montoTotalActual) {
        nuevoEstadoPago = 'Abonado';
      } else {
        nuevoEstadoPago = 'Pagado';
      }

      await _client.from('ordenes_trabajo').update({
        'monto_pagado': nuevoMontoPagado,
        'saldo_restante': nuevoSaldoRestante,
        'estado_pago': nuevoEstadoPago,
        'metodo_pago': cleanMetodoPago,
      }).eq('id', cleanOrdenId);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al procesar el pago: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al procesar el pago: $e',
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Inserciones
  // ─────────────────────────────────────────────────────────────────────────

  /// Inserta un nuevo vehículo en la base de datos.
  ///
  /// Obtiene el ID del usuario actualmente autenticado y lo asigna obligatoriamente
  /// a la propiedad `usuario_id` del vehículo antes de guardarlo.
  ///
  /// Lanza una [Exception] si no hay sesión activa o si la inserción falla.
  Future<String> insertarVehiculo(Vehiculo vehiculo) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final String userId = session.user.id;

      // Asigna obligatoriamente el usuario_id del usuario actual
      final Map<String, dynamic> vehiculoData = vehiculo.toJson();
      vehiculoData['usuario_id'] = userId;

      final String placaLimpia = (vehiculoData['placa']?.toString() ?? '').trim().toUpperCase();
      if (placaLimpia.isNotEmpty) {
        final List<dynamic> existentes = await _client
            .from('vehiculos')
            .select('id')
            .eq('placa', placaLimpia);
        if (existentes.isNotEmpty) {
          throw Exception('La placa $placaLimpia ya está registrada en el taller.');
        }
      }

      final List<dynamic> data = await _client
          .from('vehiculos')
          .insert(vehiculoData)
          .select('id');
      if (data.isEmpty) throw Exception('No se generó el ID del vehículo.');
      return data.first['id'] as String;
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al registrar el vehículo: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al registrar el vehículo: $e',
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Actualizaciones y Eliminaciones
  // ─────────────────────────────────────────────────────────────────────────

  /// Actualiza los datos de un vehículo existente en Supabase.
  ///
  /// [vehiculoId] ID del vehículo a actualizar.
  /// [datosActualizados] mapa con los campos a modificar (ej. placa, marca, modelo, anio).
  Future<void> actualizarVehiculo(
    String vehiculoId,
    Map<String, dynamic> datosActualizados,
  ) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final String placaLimpia = (datosActualizados['placa']?.toString() ?? '').trim().toUpperCase();
      if (placaLimpia.isNotEmpty) {
        final List<dynamic> existentes = await _client
            .from('vehiculos')
            .select('id')
            .eq('placa', placaLimpia)
            .neq('id', vehiculoId);
        if (existentes.isNotEmpty) {
          throw Exception('La placa $placaLimpia ya está registrada en el taller.');
        }
      }

      await _client
          .from('vehiculos')
          .update(datosActualizados)
          .eq('id', vehiculoId);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al actualizar el vehículo: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al actualizar el vehículo: $e',
      );
    }
  }

  /// Elimina un vehículo existente de Supabase.
  ///
  /// [vehiculoId] ID del vehículo a eliminar.
  Future<void> eliminarVehiculo(String vehiculoId) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      await _client.from('vehiculos').delete().eq('id', vehiculoId);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al eliminar el vehículo: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al eliminar el vehículo: $e',
      );
    }
  }

  /// Elimina todos los vehículos con la misma placa de Supabase.
  Future<void> eliminarVehiculosPorPlaca(String placa) async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      await _client.from('vehiculos').delete().eq('placa', placa);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al eliminar los vehículos por placa: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al eliminar los vehículos por placa: $e',
      );
    }
  }
}
