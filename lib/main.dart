// ==========================================
// APARTADO: Entrada Principal (Main)
// DESCRIPCIÓN: Inicializa la aplicación Flutter, configura la base de datos Supabase, define la localización en español y establece las rutas de pantallas.
// ==========================================

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'conexion/configuracion_supabase.dart';
import 'pantallas/administrador/pantalla_clientes_administrador.dart';
import 'pantallas/administrador/pantalla_panel_administrador.dart';
import 'pantallas/administrador/pantalla_finanzas_administrador.dart';
import 'pantallas/administrador/pantalla_formulario_orden.dart';
import 'pantallas/autenticacion/pantalla_inicio_sesion.dart';
import 'pantallas/autenticacion/pantalla_registro.dart';
import 'pantallas/cliente/pantalla_panel_cliente.dart';
import 'pantallas/cliente/pantalla_notificaciones_cliente.dart';
import 'pantallas/cliente/pantalla_inicio_cliente.dart';
import 'pantallas/cliente/pantalla_historial_vehiculo.dart';
import 'pantallas/cliente/pantalla_formulario_vehiculo.dart';
import 'pantallas/cliente/pantalla_lista_verificacion_servicio.dart';
import 'pantallas/cliente/pantalla_cliente_simple.dart';
import 'pantallas/mecanico/pantalla_inicio_mecanico.dart';

Future<void> main() async {
  // Garantiza que los bindings de Flutter estén inicializados
  // antes de ejecutar cualquier código asíncrono.
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializa Supabase usando la clase de configuración centralizada.
  await SupabaseConfig.initialize();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mecánica Automotriz',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
        useMaterial3: true,
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es', ''),
      ],
      locale: const Locale('es', ''),
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/admin_home': (context) => const AdminDashboardScreen(),
        '/admin_clientes': (context) => const AdminClientsScreen(),
        '/admin_finanzas': (context) => const AdminFinanceScreen(),
        '/cliente_home': (context) => const ClientDashboardScreen(),
        '/cliente_garaje': (context) => const ClienteHomeScreen(),
        '/cliente_simple_home': (context) => const PantallaClienteSimple(),
        '/cliente_historial': (context) => const VehicleHistoryScreen(),
        '/cliente_notificaciones': (context) => const ClientNotificationsScreen(),
        '/agregar_vehiculo': (context) => const VehiculoFormScreen(),
        '/crear_orden': (context) => const OrdenFormScreen(),
        '/mecanico_home': (context) => const PantallaInicioMecanico(),
        '/servicio_checklist': (context) => ServicioChecklistScreen(
              serviceType: ModalRoute.of(context)!.settings.arguments as String,
            ),
      },
    );
  }
}
