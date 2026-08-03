// ==========================================
// APARTADO: Entidad Usuario
// DESCRIPCIÓN: Modelo de datos para gestionar la información de los usuarios (id, email, rol, nombre).
// ==========================================

class Usuario {
  final String? id;
  final String rol;
  final String nombre;
  final String? telefono;
  final String? email;

  const Usuario({
    this.id,
    required this.rol,
    required this.nombre,
    this.telefono,
    this.email,
  });

  /// Crea un [Usuario] a partir de un mapa JSON (respuesta de Supabase).
  factory Usuario.fromJson(Map<String, dynamic> json) {
    return Usuario(
      id: json['id'] as String?,
      rol: json['rol'] as String,
      nombre: json['nombre'] as String,
      telefono: json['telefono'] as String?,
      email: json['email'] as String?,
    );
  }

  /// Convierte el [Usuario] a un mapa JSON para enviar a Supabase.
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'rol': rol,
      'nombre': nombre,
      'telefono': telefono,
      'email': email,
    };
  }

  @override
  String toString() =>
      'Usuario(id: $id, rol: $rol, nombre: $nombre, '
      'telefono: $telefono, email: $email)';
}
