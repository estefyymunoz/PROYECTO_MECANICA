import 'package:supabase_flutter/supabase_flutter.dart';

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
}
