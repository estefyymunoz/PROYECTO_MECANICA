// ==========================================
// APARTADO: Entidad Detalle de Servicio
// DESCRIPCIÓN: Modelo de datos que representa los detalles individuales (nombre, costo) de un servicio mecánico.
// ==========================================

class DetalleServicio {
  final String? id;
  final String ordenId;
  final String tipoItem;
  final String descripcion;
  final double precioUnitario;
  final int cantidad;
  final double subtotal;

  const DetalleServicio({
    this.id,
    required this.ordenId,
    required this.tipoItem,
    required this.descripcion,
    required this.precioUnitario,
    required this.cantidad,
    required this.subtotal,
  });

  /// Crea un [DetalleServicio] a partir de un mapa JSON (respuesta de Supabase).
  factory DetalleServicio.fromJson(Map<String, dynamic> json) {
    return DetalleServicio(
      id: json['id'] as String?,
      ordenId: json['orden_id'] as String,
      tipoItem: json['tipo_item'] as String,
      descripcion: json['descripcion'] as String,
      precioUnitario: (json['precio_unitario'] as num).toDouble(),
      cantidad: json['cantidad'] as int,
      subtotal: (json['subtotal'] as num).toDouble(),
    );
  }

  /// Convierte el [DetalleServicio] a un mapa JSON para enviar a Supabase.
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'orden_id': ordenId,
      'tipo_item': tipoItem,
      'descripcion': descripcion,
      'precio_unitario': precioUnitario,
      'cantidad': cantidad,
      'subtotal': subtotal,
    };
  }

  @override
  String toString() =>
      'DetalleServicio(id: $id, ordenId: $ordenId, tipoItem: $tipoItem, '
      'descripcion: $descripcion, precioUnitario: $precioUnitario, '
      'cantidad: $cantidad, subtotal: $subtotal)';
}
