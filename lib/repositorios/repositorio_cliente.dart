// ==========================================
// APARTADO: Repositorio de Clientes
// DESCRIPCIÓN: Capa de datos para consultar el perfil de los clientes registrados en la base de datos.
// ==========================================

import 'package:supabase_flutter/supabase_flutter.dart';
import '../conexion/configuracion_supabase.dart';

/// Repositorio encargado de gestionar la información de los clientes
/// y sus vehículos vinculados para la vista administrativa.
class ClienteRepository {
  final SupabaseClient _client = Supabase.instance.client;

  // ─────────────────────────────────────────────────────────────────────────
  // Consultas de Clientes
  // ─────────────────────────────────────────────────────────────────────────

  /// Obtiene la lista de todos los usuarios registrados con rol 'CLIENTE'.
  Future<List<Map<String, dynamic>>> obtenerTodosLosClientes() async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) {
        throw Exception(
          'No hay una sesión de usuario activa. Por favor, inicia sesión.',
        );
      }

      final List<dynamic> data = await _client
          .from('usuarios')
          .select('*')
          .eq('rol', 'CLIENTE')
          .order('nombre', ascending: true);

      return List<Map<String, dynamic>>.from(data);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al obtener los clientes: ${e.message}',
      );
    } catch (e) {
      if (e.toString().contains('No hay una sesión de usuario activa')) {
        rethrow;
      }
      throw Exception(
        'Error inesperado al consultar los clientes: $e',
      );
    }
  }

  /// Obtiene todos los vehículos pertenecientes a un cliente específico,
  /// incluyendo sus órdenes de trabajo anidadas.
  Future<List<Map<String, dynamic>>> obtenerVehiculosYOrdenesDelCliente(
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
          .select('*, ordenes_trabajo(*)')
          .eq('usuario_id', clienteId);

      return List<Map<String, dynamic>>.from(data);
    } on PostgrestException catch (e) {
      throw Exception(
        'Error al consultar el garaje del cliente: ${e.message}',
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

  Future<void> crearCliente({
    required String email,
    required String password,
    required String nombre,
    required String telefono,
    String rol = 'CLIENTE',
  }) async {
    try {
      // Para evitar cerrar la sesión del admin actual, creamos un cliente de Supabase temporal
      // que no guarde estado de autenticación en local (sin local storage).
      final tempClient = SupabaseClient(
        SupabaseConfig.supabaseUrl,
        SupabaseConfig.supabaseAnonKey,
        authOptions: const AuthClientOptions(
          authFlowType: AuthFlowType.implicit,
        ),
      );

      final AuthResponse response = await tempClient.auth.signUp(
        email: email,
        password: password,
      );

      final String? userId = response.user?.id;
      if (userId == null) {
        throw Exception('No se pudo crear el usuario en la autenticación.');
      }

      final Map<String, dynamic> usuarioData = {
        'id': userId,
        'email': email,
        'nombre': nombre,
        'telefono': telefono,
        'rol': rol,
      };

      await _client.from('usuarios').insert(usuarioData);
    } on AuthException catch (e) {
      throw Exception('Error de autenticación al registrar el usuario: ${e.message}');
    } on PostgrestException catch (e) {
      throw Exception('Error al insertar el perfil en la base de datos: ${e.message}');
    } catch (e) {
      throw Exception('Error inesperado al crear el cliente: $e');
    }
  }

  /// Actualiza los datos de perfil de un cliente.
  Future<void> actualizarCliente(
    String clienteId, {
    required String nombre,
    required String email,
    required String telefono,
  }) async {
    try {
      await _client.from('usuarios').update({
        'nombre': nombre,
        'email': email,
        'telefono': telefono,
      }).eq('id', clienteId);
    } on PostgrestException catch (e) {
      throw Exception('Error al actualizar el cliente en base de datos: ${e.message}');
    } catch (e) {
      throw Exception('Error inesperado al actualizar el cliente: $e');
    }
  }

  /// Elimina un cliente y todos sus registros vinculados (vehículos y órdenes).
  Future<void> eliminarCliente(String clienteId) async {
    try {
      // 1. Obtener vehículos del cliente
      final List<dynamic> vehiculos = await _client
          .from('vehiculos')
          .select('id')
          .eq('usuario_id', clienteId);

      for (final v in vehiculos) {
        final String vehiculoId = v['id']?.toString() ?? '';
        if (vehiculoId.isNotEmpty) {
          // Eliminar órdenes asociadas a este vehículo
          await _client.from('ordenes_trabajo').delete().eq('vehiculo_id', vehiculoId);
          // Eliminar vehículo
          await _client.from('vehiculos').delete().eq('id', vehiculoId);
        }
      }

      // 2. Eliminar el perfil del cliente
      await _client.from('usuarios').delete().eq('id', clienteId);
    } on PostgrestException catch (e) {
      throw Exception('Error al eliminar el cliente: ${e.message}');
    } catch (e) {
      throw Exception('Error inesperado al eliminar el cliente: $e');
    }
  }
}
