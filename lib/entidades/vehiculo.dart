// ==========================================
// APARTADO: Entidad Vehículo
// DESCRIPCIÓN: Modelo de datos que almacena la información de un vehículo registrado en el taller (marca, modelo, placa, fotos).
// ==========================================

class Vehiculo {
  final String? id;
  final String usuarioId;
  final String placa;
  final String marca;
  final String modelo;
  final int anio;

  const Vehiculo({
    this.id,
    required this.usuarioId,
    required this.placa,
    required this.marca,
    required this.modelo,
    required this.anio,
  });

  /// Crea un [Vehiculo] a partir de un mapa JSON (respuesta de Supabase).
  factory Vehiculo.fromJson(Map<String, dynamic> json) {
    return Vehiculo(
      id: json['id'] as String?,
      usuarioId: json['usuario_id'] as String,
      placa: json['placa'] as String,
      marca: json['marca'] as String,
      modelo: json['modelo'] as String,
      anio: json['anio'] as int,
    );
  }

  /// Convierte el [Vehiculo] a un mapa JSON para enviar a Supabase.
  Map<String, dynamic> toJson() {
    return {
      if (id != null && id!.trim().isNotEmpty) 'id': id,
      'usuario_id': usuarioId.trim().isNotEmpty ? usuarioId : null,
      'placa': placa,
      'marca': marca,
      'modelo': modelo,
      'anio': anio,
    };
  }

  @override
  String toString() =>
      'Vehiculo(id: $id, usuarioId: $usuarioId, placa: $placa, '
      'marca: $marca, modelo: $modelo, anio: $anio)';
}
