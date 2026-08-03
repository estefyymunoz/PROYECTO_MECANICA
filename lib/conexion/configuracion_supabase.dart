// ==========================================
// APARTADO: Configuración de Supabase
// DESCRIPCIÓN: Inicialización y configuración centralizada de la base de datos y servicios de Supabase.
// ==========================================

import 'package:supabase_flutter/supabase_flutter.dart';

/// Configuración central de la conexión a Supabase.
///
/// Rellena [supabaseUrl] y [supabaseAnonKey] con las credenciales
/// de tu proyecto en https://supabase.com/dashboard → Project Settings → API.
class SupabaseConfig {
  // ─── Credenciales ────────────────────────────────────────────────────────
  static const String supabaseUrl =
      'https://ggxdtkteqfrznhrgigil.supabase.co'; // <-- pega tu Project URL aquí
  static const String supabaseAnonKey =
      'sb_publishable_5JlCTjiknCiPrv2H3Uzz8A_yxWs1kOU'; // <-- pega tu anon/public key aquí
  // ─────────────────────────────────────────────────────────────────────────

  /// Inicializa el cliente de Supabase.
  /// Debe llamarse una sola vez, antes de [runApp].
  static Future<void> initialize() async {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
    );
  }

  /// Acceso rápido al cliente de Supabase ya inicializado.
  static SupabaseClient get client => Supabase.instance.client;
}
