// ==========================================
// APARTADO: Repositorio de Autenticación
// DESCRIPCIÓN: Gestiona el inicio de sesión, registro, cierre de sesión y estado de sesión de los usuarios con Supabase Auth.
// ==========================================

import 'package:supabase_flutter/supabase_flutter.dart';
import '../entidades/usuario.dart';

/// Repositorio encargado de toda la lógica de autenticación.
///
/// Interactúa con Supabase Auth y con la tabla [usuarios] para
/// obtener el perfil completo del usuario autenticado.
class AuthRepository {
  final SupabaseClient _client = Supabase.instance.client;

  /// Retorna el usuario de la sesión activa desde Supabase Auth.
  User? get currentUser => _client.auth.currentUser;

  // ─────────────────────────────────────────────────────────────────────────
  // Login
  // ─────────────────────────────────────────────────────────────────────────

  /// Inicia sesión con [email] y [password].
  ///
  /// 1. Autentica al usuario mediante Supabase Auth.
  /// 2. Consulta la tabla `usuarios` para obtener el perfil completo.
  /// 3. Retorna un [Usuario] listo para usarse en la app.
  ///
  /// Lanza una [Exception] con un mensaje claro si:
  /// - Las credenciales son incorrectas.
  /// - El usuario autenticado no tiene registro en la tabla `usuarios`.
  /// - Ocurre cualquier otro error de red o de base de datos.
  Future<Usuario> login(String email, String password) async {
    try {
      // 1️⃣  Autenticación con Supabase Auth
      final AuthResponse response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw Exception('No se pudo autenticar al usuario. '
            'Verifica tus credenciales.');
      }

      final String userId = user.id;

      // 2️⃣  Consulta del perfil en la tabla `usuarios`
      final Map<String, dynamic> data = await _client
          .from('usuarios')
          .select()
          .eq('id', userId)
          .single();

      // 3️⃣  Conversión a entidad y retorno
      return Usuario.fromJson(data);
    } on AuthException catch (e) {
      if (e.message.toLowerCase().contains('invalid login credentials') ||
          e.message.toLowerCase().contains('invalid_credentials')) {
        throw Exception('El correo electrónico no está registrado o la contraseña es incorrecta.');
      }
      throw Exception('Error de autenticación: ${e.message}');
    } on PostgrestException catch (e) {
      // Error proveniente de la consulta a la base de datos
      throw Exception('Error al obtener el perfil del usuario: ${e.message}');
    } catch (e) {
      // Cualquier otro error inesperado
      throw Exception('Error inesperado durante el inicio de sesión: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Registro de Cliente
  // ─────────────────────────────────────────────────────────────────────────

  /// Registra un nuevo usuario cliente en Supabase Auth y crea su perfil en la tabla `usuarios`.
  Future<Usuario> registrarCliente({
    required String email,
    required String password,
    required String nombre,
    required String telefono,
    String rol = 'CLIENTE',
  }) async {
    try {
      // 1. Registro en Supabase Auth
      final AuthResponse response = await _client.auth.signUp(
        email: email,
        password: password,
        data: {'nombre': nombre},
      );

      final user = response.user;
      if (user == null) {
        throw Exception('No se pudo registrar el usuario en la autenticación.');
      }

      final String userId = user.id;

      // 2. Inserción en la tabla de usuarios personalizada
      final usuarioData = {
        'id': userId,
        'email': email,
        'nombre': nombre,
        'telefono': telefono,
        'rol': rol,
      };

      await _client.from('usuarios').insert(usuarioData);

      return Usuario.fromJson(usuarioData);
    } on AuthException catch (e) {
      if (e.message.toLowerCase().contains('already registered') ||
          e.message.toLowerCase().contains('user already exists') ||
          e.message.toLowerCase().contains('already exists')) {
        throw Exception('Este correo electrónico ya está registrado. Intenta iniciar sesión.');
      }
      throw Exception('Error al crear la cuenta: ${e.message}');
    } on PostgrestException catch (e) {
      throw Exception('Error al guardar datos del usuario: ${e.message}');
    } catch (e) {
      throw Exception('Error inesperado durante el registro: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Logout
  // ─────────────────────────────────────────────────────────────────────────

  /// Cierra la sesión del usuario actual.
  Future<void> logout() async {
    try {
      await _client.auth.signOut();
    } on AuthException catch (e) {
      throw Exception('Error al cerrar sesión: ${e.message}');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Sesión activa
  // ─────────────────────────────────────────────────────────────────────────

  /// Retorna el [Usuario] de la sesión activa, o `null` si no hay sesión.
  ///
  /// Útil para verificar si el usuario ya está logueado al abrir la app.
  Future<Usuario?> getUsuarioActual() async {
    try {
      final session = _client.auth.currentSession;
      if (session == null) return null;

      final String userId = session.user.id;

      final Map<String, dynamic> data = await _client
          .from('usuarios')
          .select()
          .eq('id', userId)
          .single();

      return Usuario.fromJson(data);
    } on PostgrestException {
      // El usuario tiene sesión Auth pero no tiene perfil en la tabla
      return null;
    } catch (_) {
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Recuperación de Contraseña
  // ─────────────────────────────────────────────────────────────────────────

  /// Envía un correo electrónico para restablecer la contraseña del usuario.
  Future<void> recuperarContrasena(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } on AuthException catch (e) {
      throw Exception('Error al enviar correo de recuperación: ${e.message}');
    } catch (e) {
      throw Exception('Error inesperado: $e');
    }
  }
}
