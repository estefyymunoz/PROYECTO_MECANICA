// ==========================================
// APARTADO: Entidad Orden de Trabajo
// DESCRIPCIÓN: Modelo de datos que encapsula la información de una orden de trabajo, incluyendo estado, presupuesto, abonos e historial.
// ==========================================

class OrdenTrabajo {
  final String? id;
  final String vehiculoId;
  final DateTime? fechaIngreso;
  final String estado;
  final bool presupuestoAprobado;
  final String? observaciones;
  final double montoTotal;
  final String estadoPago;
  final String? metodoPago;
  final double montoPagado;
  final double saldoRestante;

  const OrdenTrabajo({
    this.id,
    required this.vehiculoId,
    this.fechaIngreso,
    required this.estado,
    required this.presupuestoAprobado,
    this.observaciones,
    required this.montoTotal,
    this.estadoPago = 'Pendiente',
    this.metodoPago,
    this.montoPagado = 0.0,
    this.saldoRestante = 0.0,
  });

  /// Crea una [OrdenTrabajo] a partir de un mapa JSON (respuesta de Supabase).
  factory OrdenTrabajo.fromJson(Map<String, dynamic> json) {
    final double total = (json['monto_total'] as num?)?.toDouble() ?? 0.0;
    final double pagado = (json['monto_pagado'] as num?)?.toDouble() ?? 0.0;
    final double saldoCalc = json['saldo_restante'] != null
        ? (json['saldo_restante'] as num).toDouble()
        : (total - pagado < 0 ? 0.0 : total - pagado);

    return OrdenTrabajo(
      id: json['id'] as String?,
      vehiculoId: json['vehiculo_id'] as String,
      fechaIngreso: json['fecha_ingreso'] != null
          ? DateTime.parse(json['fecha_ingreso'] as String)
          : null,
      estado: json['estado'] as String,
      presupuestoAprobado: json['presupuesto_aprobado'] as bool? ?? false,
      observaciones: json['observaciones'] as String?,
      montoTotal: total,
      estadoPago: json['estado_pago'] as String? ?? 'Pendiente',
      metodoPago: json['metodo_pago'] as String?,
      montoPagado: pagado,
      saldoRestante: saldoCalc,
    );
  }

  /// Convierte la [OrdenTrabajo] a un mapa JSON para enviar a Supabase.
  Map<String, dynamic> toJson() {
    return {
      if (id != null && id!.trim().isNotEmpty) 'id': id,
      'vehiculo_id': vehiculoId.trim().isNotEmpty ? vehiculoId : null,
      'fecha_ingreso': fechaIngreso?.toIso8601String(),
      'estado': estado,
      'presupuesto_aprobado': presupuestoAprobado,
      'observaciones': (observaciones != null && observaciones!.trim().isNotEmpty)
          ? observaciones
          : null,
      'monto_total': montoTotal,
      'estado_pago': estadoPago,
      'metodo_pago': (metodoPago != null && metodoPago!.trim().isNotEmpty)
          ? metodoPago
          : null,
      'monto_pagado': montoPagado,
      'saldo_restante': saldoRestante,
    };
  }

  @override
  String toString() =>
      'OrdenTrabajo(id: $id, vehiculoId: $vehiculoId, '
      'fechaIngreso: $fechaIngreso, estado: $estado, '
      'presupuestoAprobado: $presupuestoAprobado, '
      'observaciones: $observaciones, montoTotal: $montoTotal, '
      'estadoPago: $estadoPago, metodoPago: $metodoPago, '
      'montoPagado: $montoPagado, saldoRestante: $saldoRestante)';
}
