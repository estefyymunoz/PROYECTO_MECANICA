// ==========================================
// APARTADO: Ayudante del Historial de Pagos
// DESCRIPCIÓN: Métodos de utilidad para calcular saldos, formatear monedas y registrar el historial de abonos de los clientes.
// ==========================================

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class PaymentHistoryHelper {
  static const String _key = 'taller_payment_history';

  /// Registra un pago finalizado en el historial local persistente.
  static Future<void> registrarPago({
    required String ordenId,
    required String vehiculoId,
    required String marca,
    required String modelo,
    required String placa,
    required String clienteNombre,
    required double montoTotal,
    required double montoPagado,
    required String metodoPago,
    required String fecha,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> logs = prefs.getStringList(_key) ?? [];
    
    final Map<String, dynamic> entry = {
      'id': ordenId,
      'vehiculo_id': vehiculoId,
      'monto_total': montoTotal,
      'monto_pagado': montoPagado,
      'saldo_restante': 0.0,
      'estado_pago': 'Pagado',
      'metodo_pago': metodoPago,
      'fecha_ingreso': fecha,
      'vehiculos': {
        'id': vehiculoId,
        'placa': placa,
        'marca': marca,
        'modelo': modelo,
        'usuarios': {
          'nombre': clienteNombre,
        }
      }
    };
    
    logs.add(jsonEncode(entry));
    await prefs.setStringList(_key, logs);
  }

  /// Obtiene todos los pagos archivados.
  static Future<List<Map<String, dynamic>>> obtenerPagosArchivados() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> logs = prefs.getStringList(_key) ?? [];
    return logs.map((l) => jsonDecode(l) as Map<String, dynamic>).toList();
  }
}
